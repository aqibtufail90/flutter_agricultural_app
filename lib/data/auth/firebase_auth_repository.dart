import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../firebase_options.dart';
import 'auth_failure.dart';
import 'auth_repository.dart';
import 'auth_user.dart';

/// [AuthRepository] backed by Firebase Authentication and the official
/// Google Sign-In plugin. The only place in the app that calls either SDK.
///
/// Firebase keeps the session on the device (Keychain on iOS, encrypted
/// storage on Android, IndexedDB on web), so users stay signed in across
/// restarts until they sign out. No passwords or tokens are stored by the app.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({FirebaseAuth? auth, GoogleSignIn? googleSignIn})
    : _auth = auth ?? FirebaseAuth.instance,
      _google = googleSignIn ?? GoogleSignIn.instance;

  final FirebaseAuth _auth;
  final GoogleSignIn _google;
  Future<void>? _googleReady;

  /// Initialises Firebase and waits until the saved session (if any) has
  /// been restored, so the first screen shown already knows who is signed in.
  /// Call once from `main()` before `runApp`.
  static Future<void> bootstrap() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    // Instant on Android/iOS; on web the session is read asynchronously.
    await FirebaseAuth.instance.authStateChanges().first.timeout(
      const Duration(seconds: 5),
      onTimeout: () => null,
    );
  }

  static AuthUser? _toAuthUser(User? user) {
    if (user == null) return null;
    return AuthUser(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      photoUrl: user.photoURL,
      emailVerified: user.emailVerified,
      providerIds: {for (final p in user.providerData) p.providerId},
    );
  }

  @override
  AuthUser? get currentUser => _toAuthUser(_auth.currentUser);

  @override
  Stream<AuthUser?> userChanges() => _auth.userChanges().map(_toAuthUser);

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) => _guard(
    () => _auth.signInWithEmailAndPassword(email: email, password: password),
  );

  @override
  Future<void> signUpWithEmail({
    required String fullName,
    required String email,
    required String password,
  }) => _guard(() async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user;
    if (user == null) throw AuthFailure.unknownError;
    await user.updateDisplayName(fullName);
    // Pull the saved profile back so currentUser carries the new name.
    await user.reload();
  });

  /// Google Sign-In works on Android, iOS and macOS through the plugin, and on
  /// web through Firebase's own pop-up flow.
  bool get _googleSupported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  /// The plugin must be initialised exactly once before use.
  ///
  /// * Android reads the web (server) client ID from `default_web_client_id`,
  ///   which the google-services Gradle plugin generates from
  ///   google-services.json.
  /// * iOS/macOS need the iOS OAuth client ID, which FlutterFire stores in
  ///   the Firebase options.
  Future<void> _ensureGoogleReady() {
    final isApple =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    return _googleReady ??= _google
        .initialize(clientId: isApple ? _auth.app.options.iosClientId : null)
        .catchError((Object e) {
          _googleReady = null; // allow a retry after a failed start
          throw e;
        });
  }

  @override
  Future<bool> signInWithGoogle() => _guard(() async {
    if (!_googleSupported) {
      throw const AuthFailure(
        AuthErrorKind.configuration,
        'Google sign-in isn\'t available on this device. Use your email '
        'and password instead.',
      );
    }

    final UserCredential credential;
    if (kIsWeb) {
      final provider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      credential = await _auth.signInWithPopup(provider);
    } else {
      await _ensureGoogleReady();
      if (!_google.supportsAuthenticate()) {
        throw const AuthFailure(
          AuthErrorKind.configuration,
          'Google sign-in isn\'t available on this device.',
        );
      }
      final account = await _google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AuthFailure(
          AuthErrorKind.configuration,
          'Google didn\'t return an identity token. Please try again.',
        );
      }
      credential = await _auth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
    }
    return credential.additionalUserInfo?.isNewUser ?? false;
  });

  @override
  Future<void> sendEmailVerification() => _guard(() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw AuthFailure.fromFirebaseCode('user-token-expired');
    }
    await user.sendEmailVerification();
  });

  @override
  Future<AuthUser?> reloadUser() => _guard(() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    await user.reload();
    final fresh = _auth.currentUser;
    // Refresh the ID token so its email_verified claim matches the account.
    if (fresh != null && fresh.emailVerified) await fresh.getIdToken(true);
    return _toAuthUser(fresh);
  });

  @override
  Future<void> sendPasswordResetEmail(String email) =>
      _guard(() => _auth.sendPasswordResetEmail(email: email));

  @override
  Future<void> changePassword({
    required String current,
    required String next,
  }) => _guard(() async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw AuthFailure.fromFirebaseCode('user-token-expired');
    }
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: current),
    );
    await user.updatePassword(next);
  });

  @override
  Future<void> reauthenticate({String? password}) => _guard(() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw AuthFailure.fromFirebaseCode('user-token-expired');
    }
    final email = user.email;
    final hasPassword = user.providerData.any(
      (p) => p.providerId == 'password',
    );
    if (password != null && hasPassword && email != null) {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      );
      return;
    }
    if (!_googleSupported) {
      throw const AuthFailure(
        AuthErrorKind.configuration,
        'Google sign-in isn\'t available on this device.',
      );
    }
    try {
      if (kIsWeb) {
        await user.reauthenticateWithPopup(GoogleAuthProvider());
        return;
      }
      await _ensureGoogleReady();
      final account = await _google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AuthFailure(
          AuthErrorKind.configuration,
          'Google didn\'t return an identity token. Please try again.',
        );
      }
      await user.reauthenticateWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-mismatch') {
        throw const AuthFailure(
          AuthErrorKind.invalidCredentials,
          'That Google account isn\'t the one you signed in with. Choose the same account.',
        );
      }
      rethrow;
    }
  });

  @override
  Future<void> deleteUser() => _guard(() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await user.delete();
    // Also revoke GrowLedger's access to the Google account, so nothing is
    // left connected. The Firebase account is already gone either way.
    if (_googleSupported && !kIsWeb) {
      try {
        await _ensureGoogleReady();
        await _google.disconnect().timeout(const Duration(seconds: 5));
      } catch (_) {}
    }
  });

  @override
  Future<void> signOut() => _guard(() async {
    // Forget the Google account too, so the next Google sign-in shows the
    // account picker instead of silently reusing the last account. A failure
    // here must never keep the user signed in to Firebase.
    if (_googleSupported && !kIsWeb) {
      try {
        await _ensureGoogleReady();
        await _google.signOut().timeout(const Duration(seconds: 5));
      } catch (_) {}
    }
    await _auth.signOut();
  });

  /// Runs a Firebase/Google call and converts every error into [AuthFailure].
  /// Messages never include the email, password or tokens.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromFirebaseCode(e.code);
    } on FirebaseException catch (e) {
      throw AuthFailure.fromFirebaseCode(e.code);
    } on GoogleSignInException catch (e) {
      throw _fromGoogle(e.code);
    } on TimeoutException {
      throw AuthFailure.fromFirebaseCode('network-request-failed');
    } on PlatformException catch (e) {
      throw AuthFailure.fromFirebaseCode(e.code);
    } catch (_) {
      throw AuthFailure.unknownError;
    }
  }

  static AuthFailure _fromGoogle(GoogleSignInExceptionCode code) {
    return switch (code) {
      GoogleSignInExceptionCode.canceled => AuthFailure.cancelled,
      GoogleSignInExceptionCode.interrupted => const AuthFailure(
        AuthErrorKind.unknown,
        'Google sign-in was interrupted. Please try again.',
      ),
      GoogleSignInExceptionCode.clientConfigurationError ||
      GoogleSignInExceptionCode.providerConfigurationError => const AuthFailure(
        AuthErrorKind.configuration,
        'Google sign-in isn\'t set up correctly for this build of the app. '
        'Use your email and password, or contact support.',
      ),
      GoogleSignInExceptionCode.uiUnavailable => const AuthFailure(
        AuthErrorKind.unknown,
        'Couldn\'t open the Google account picker. Please try again.',
      ),
      GoogleSignInExceptionCode.userMismatch ||
      GoogleSignInExceptionCode.unknownError => const AuthFailure(
        AuthErrorKind.unknown,
        'Google sign-in failed. Please try again.',
      ),
    };
  }
}
