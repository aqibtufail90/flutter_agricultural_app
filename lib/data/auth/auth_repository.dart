import 'auth_failure.dart';
import 'auth_user.dart';

/// Everything the app needs from its authentication backend.
///
/// The app talks to Firebase through [FirebaseAuthRepository]; tests swap in
/// an in-memory implementation. Every method throws [AuthFailure] on error,
/// never a Firebase or platform exception.
abstract interface class AuthRepository {
  /// The signed-in user, restored from the device on launch.
  AuthUser? get currentUser;

  /// Emits on sign-in, sign-out and profile changes.
  Stream<AuthUser?> userChanges();

  Future<void> signInWithEmail({
    required String email,
    required String password,
  });

  /// Creates an email/password account and saves [fullName] as its display
  /// name. The new user is signed in afterwards.
  Future<void> signUpWithEmail({
    required String fullName,
    required String email,
    required String password,
  });

  /// Opens the Google account picker and signs in with the chosen account.
  /// Resolves to `true` when the Google account is new to GrowLedger.
  Future<bool> signInWithGoogle();

  Future<void> sendEmailVerification();

  /// Fetches the latest account state from the server, e.g. after the user
  /// opened the verification link.
  Future<AuthUser?> reloadUser();

  Future<void> sendPasswordResetEmail(String email);

  /// Changes the password of an email/password account after confirming
  /// [current] (Firebase requires a recent sign-in for this).
  Future<void> changePassword({required String current, required String next});

  /// Confirms the account holder is the one using the device, before a
  /// sensitive change: with [password] for email/password accounts, or
  /// through the Google account picker when [password] is null.
  Future<void> reauthenticate({String? password});

  /// Permanently deletes the signed-in account. Firebase requires a recent
  /// sign-in, so call [reauthenticate] first.
  Future<void> deleteUser();

  Future<void> signOut();
}
