import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth/auth_failure.dart';
import '../data/auth/auth_repository.dart';
import '../data/auth/auth_user.dart';
import '../data/auth/firebase_auth_repository.dart';

export '../data/auth/auth_failure.dart';
export '../data/auth/auth_user.dart';

enum AuthStatus {
  signedOut,

  /// Signed in with email/password, but the address isn't confirmed yet.
  unverified,
  signedIn,
}

/// Who is using the app right now. Firebase is the source of truth; this is
/// the app-wide snapshot the router and screens read.
class AuthSession {
  const AuthSession(this.user, {this.isNewUser = false});

  const AuthSession.signedOut() : this(null);

  final AuthUser? user;

  /// True right after creating an account (email or Google) in this run of
  /// the app; such users are taken through farm setup first.
  final bool isNewUser;

  AuthStatus get status {
    final u = user;
    if (u == null) return AuthStatus.signedOut;
    return u.needsEmailVerification
        ? AuthStatus.unverified
        : AuthStatus.signedIn;
  }
}

/// The authentication backend. Overridden in tests.
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => FirebaseAuthRepository(),
);

/// The single listener on Firebase's auth state, and the one entry point for
/// every sign-in, sign-up, verification, reset and sign-out action.
///
/// Actions throw [AuthFailure]; screens show the message and keep their own
/// loading state.
class AuthNotifier extends Notifier<AuthSession> {
  late AuthRepository _repo;
  bool _isNewUser = false;
  bool _busy = false;
  DateTime? _verificationSentAt;

  /// When the last verification email went out (this run of the app), so the
  /// verify screen can wait before offering to resend it.
  DateTime? get verificationEmailSentAt => _verificationSentAt;

  /// While an action runs, intermediate auth events (e.g. "user created" but
  /// name not saved yet) are held back; the final state is published when the
  /// action finishes, so the router only ever sees complete sessions.
  int _holds = 0;

  @override
  AuthSession build() {
    _repo = ref.watch(authRepositoryProvider);
    final sub = _repo.userChanges().listen(
      (user) {
        if (_holds == 0) _publish(user);
      },
      // Stream errors are transient token-refresh failures; the session stays
      // as it is and the next event corrects it.
      onError: (Object _) {},
    );
    ref.onDispose(sub.cancel);
    return AuthSession(_repo.currentUser);
  }

  void _publish(AuthUser? user) {
    if (user == null) _isNewUser = false;
    state = AuthSession(user, isNewUser: _isNewUser);
  }

  /// Runs one action at a time; a second tap while one is running is refused
  /// with [AuthFailure.busy] instead of sending a duplicate request.
  Future<T> _run<T>(Future<T> Function() action) async {
    if (_busy) throw AuthFailure.busy;
    _busy = true;
    _holds++;
    try {
      return await action();
    } finally {
      _busy = false;
      _holds--;
      _publish(_repo.currentUser);
    }
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) => _run(() async {
    await _repo.signInWithEmail(email: email.trim(), password: password);
    _isNewUser = false;
  });

  /// Creates the account, saves the name and sends the verification email.
  ///
  /// Resolves to `false` if the account was created but the verification
  /// email could not be sent (the user can resend it from the next screen).
  Future<bool> signUpWithEmail({
    required String fullName,
    required String email,
    required String password,
  }) => _run(() async {
    await _repo.signUpWithEmail(
      fullName: fullName.trim(),
      email: email.trim(),
      password: password,
    );
    _isNewUser = true;
    try {
      await _repo.sendEmailVerification();
      _verificationSentAt = DateTime.now();
      return true;
    } on AuthFailure {
      return false;
    }
  });

  Future<void> signInWithGoogle() => _run(() async {
    _isNewUser = await _repo.signInWithGoogle();
  });

  Future<void> sendPasswordResetEmail(String email) =>
      _run(() => _repo.sendPasswordResetEmail(email.trim()));

  Future<void> resendVerificationEmail() => _run(() async {
    await _repo.sendEmailVerification();
    _verificationSentAt = DateTime.now();
  });

  /// Asks the server whether the email has been verified. Resolves to `true`
  /// once it has; the router then moves the user on automatically.
  ///
  /// If the account was deleted or disabled meanwhile, the user is signed out.
  Future<bool> checkEmailVerified() async {
    try {
      final user = await _repo.reloadUser();
      if (_holds == 0) _publish(user);
      return user?.emailVerified ?? false;
    } on AuthFailure catch (e) {
      if (e.kind == AuthErrorKind.invalidCredentials ||
          e.kind == AuthErrorKind.userDisabled ||
          e.kind == AuthErrorKind.sessionExpired) {
        await signOut();
      }
      rethrow;
    }
  }

  /// Deletes the account for good. First confirms it's the account holder
  /// ([password] for email accounts, the Google picker otherwise), then runs
  /// [deleteData] to remove their records, then deletes the sign-in itself.
  ///
  /// If [deleteData] fails, the account is kept (and stays signed in) so the
  /// user can try again; nothing is left half-signed-out.
  ///
  /// Throws [AuthFailure] for sign-in problems; errors from [deleteData]
  /// (such as a DataFailure when offline) are passed through unchanged.
  Future<void> deleteAccount({
    String? password,
    required Future<void> Function() deleteData,
  }) => _run(() async {
    await _repo.reauthenticate(password: password);
    await deleteData();
    await _repo.deleteUser();
    _isNewUser = false;
    _verificationSentAt = null;
  });

  /// Always completes the sign-out locally, even mid-request elsewhere.
  Future<void> signOut() async {
    _isNewUser = false;
    _verificationSentAt = null;
    try {
      await _repo.signOut();
    } finally {
      _publish(_repo.currentUser);
    }
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthSession>(
  AuthNotifier.new,
);
