/// What went wrong during an authentication request, in terms the UI can act
/// on. Screens decide where to show it (under a field or in a banner) from
/// [kind]; [message] is always safe to show to the user.
enum AuthErrorKind {
  /// The user backed out (closed the Google account picker). Not an error.
  cancelled,

  /// Another sign-in request is already running.
  busy,

  invalidEmail,

  /// Wrong email/password combination, or no account for the email. Firebase
  /// reports both the same way when email-enumeration protection is on, so
  /// the app never reveals which one it was.
  invalidCredentials,
  emailAlreadyInUse,
  weakPassword,
  userDisabled,

  /// The email belongs to an account that signs in another way.
  accountExistsWithDifferentMethod,
  network,
  tooManyRequests,

  /// Session no longer valid; the user must sign in again.
  sessionExpired,

  /// Firebase or Google Sign-In is not set up correctly for this build.
  configuration,
  unknown,
}

class AuthFailure implements Exception {
  const AuthFailure(this.kind, this.message);

  final AuthErrorKind kind;
  final String message;

  static const cancelled = AuthFailure(
    AuthErrorKind.cancelled,
    'Sign-in was cancelled.',
  );

  static const busy = AuthFailure(
    AuthErrorKind.busy,
    'Please wait, we\'re still working on your last request.',
  );

  static const unknownError = AuthFailure(
    AuthErrorKind.unknown,
    'Something went wrong. Please try again.',
  );

  /// Maps a Firebase Authentication error code to a user-facing failure.
  ///
  /// Covers the codes returned by the Android, iOS and web SDKs, including
  /// `INVALID_LOGIN_CREDENTIALS` sent when email-enumeration protection is on.
  factory AuthFailure.fromFirebaseCode(String code) {
    switch (code) {
      case 'invalid-email':
      case 'missing-email':
        return const AuthFailure(
          AuthErrorKind.invalidEmail,
          'Enter a valid email, e.g. name@example.com',
        );
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
      case 'wrong-password':
      case 'user-not-found':
      case 'missing-password':
        return const AuthFailure(
          AuthErrorKind.invalidCredentials,
          'Incorrect email or password. Check both and try again.',
        );
      case 'email-already-in-use':
      case 'credential-already-in-use':
        return const AuthFailure(
          AuthErrorKind.emailAlreadyInUse,
          'An account already exists for this email. Sign in instead.',
        );
      case 'weak-password':
      case 'password-does-not-meet-requirements':
        return const AuthFailure(
          AuthErrorKind.weakPassword,
          'Choose a stronger password: 8+ characters with letters and numbers.',
        );
      case 'user-disabled':
        return const AuthFailure(
          AuthErrorKind.userDisabled,
          'This account has been disabled. Contact GrowLedger support for help.',
        );
      case 'account-exists-with-different-credential':
        return const AuthFailure(
          AuthErrorKind.accountExistsWithDifferentMethod,
          'This email is registered with a password. Sign in with your email '
          'and password instead.',
        );
      case 'network-request-failed':
      case 'timeout':
      case 'unavailable':
        return const AuthFailure(
          AuthErrorKind.network,
          'No internet connection. Check your network and try again.',
        );
      case 'too-many-requests':
      case 'quota-exceeded':
        return const AuthFailure(
          AuthErrorKind.tooManyRequests,
          'Too many attempts. Please wait a few minutes and try again.',
        );
      case 'user-token-expired':
      case 'invalid-user-token':
      case 'requires-recent-login':
      case 'user-mismatch':
        return const AuthFailure(
          AuthErrorKind.sessionExpired,
          'Your session has expired. Please sign in again.',
        );
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
      case 'web-context-canceled':
        return cancelled;
      case 'popup-blocked':
        return const AuthFailure(
          AuthErrorKind.configuration,
          'Your browser blocked the Google window. Allow pop-ups for this '
          'site and try again.',
        );
      case 'operation-not-allowed':
        return const AuthFailure(
          AuthErrorKind.configuration,
          'This sign-in method isn\'t enabled for GrowLedger yet.',
        );
      case 'invalid-api-key':
      case 'api-key-not-valid':
      case 'app-not-authorized':
      case 'app-not-installed':
      case 'invalid-app-credential':
      case 'unauthorized-domain':
      case 'invalid-continue-uri':
      case 'unauthorized-continue-uri':
      case 'missing-continue-uri':
      case 'no-app':
      case 'not-initialized':
      case 'operation-not-supported-in-this-environment':
        return const AuthFailure(
          AuthErrorKind.configuration,
          'Sign-in isn\'t set up correctly on this device. Please update the '
          'app or contact support.',
        );
      default:
        return unknownError;
    }
  }

  @override
  String toString() => 'AuthFailure(${kind.name})';
}
