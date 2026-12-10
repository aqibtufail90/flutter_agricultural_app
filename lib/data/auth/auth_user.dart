/// The signed-in account, as the rest of the app sees it.
///
/// A plain snapshot of the Firebase user, so screens and state never depend
/// on Firebase types directly. Contains no secrets or tokens.
class AuthUser {
  const AuthUser({
    required this.uid,
    this.email,
    this.displayName,
    this.photoUrl,
    this.emailVerified = false,
    this.providerIds = const {},
  });

  final String uid;
  final String? email;
  final String? displayName;
  final String? photoUrl;
  final bool emailVerified;

  /// Sign-in methods linked to the account, e.g. `password`, `google.com`.
  final Set<String> providerIds;

  bool get hasPasswordSignIn => providerIds.contains('password');

  /// Email/password accounts must confirm their address before using the
  /// app. Google accounts arrive already verified.
  bool get needsEmailVerification => hasPasswordSignIn && !emailVerified;

  /// Name to greet the user with: their profile name, else the part of the
  /// email before the @.
  String get preferredName {
    final name = displayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final local = email?.split('@').first.trim();
    if (local != null && local.isNotEmpty) return local;
    return 'Farmer';
  }
}
