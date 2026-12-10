import '../../state/account_state.dart' show AccountStatus;
import '../../state/auth_state.dart';
import 'routes.dart';

export '../../state/account_state.dart' show AccountStatus;

/// Screens anyone can open without an account.
const publicRoutes = {
  Routes.onboarding,
  Routes.welcome,
  Routes.signIn,
  Routes.signUp,
  Routes.forgotPassword,
};

/// Where a signed-in session lands: farm setup for accounts that never
/// finished it, the dashboard otherwise, and a loading screen while the
/// account's profile is still being fetched.
String homeFor(AccountStatus account) => switch (account) {
  AccountStatus.needsSetup => Routes.setupProfile,
  AccountStatus.ready || AccountStatus.none => Routes.home,
  AccountStatus.loading || AccountStatus.unavailable => Routes.accountLoading,
};

/// Navigation guard, run by the router on every navigation and whenever the
/// session or account changes. Returns where to go instead, or null to allow
/// [location].
///
/// * Signed out: only the public screens; anything else goes to Welcome.
/// * Signed in, email not verified: only the verification screen.
/// * Signed in: never back to the auth screens. Accounts that haven't
///   finished farm setup are kept in setup; finished accounts can't restart
///   it (that would try to create a second workspace).
///
/// * Signed in, location step open ([locationGate], only right after
///   signing in): the location screen first, before anything else.
///
/// The splash screen decides for itself once its intro has played.
String? authRedirect(
  AuthSession session,
  String location, {
  AccountStatus account = AccountStatus.ready,
  bool locationGate = false,
}) {
  if (location == Routes.splash || location == '/') return null;
  final isPublic = publicRoutes.contains(location);
  switch (session.status) {
    case AuthStatus.signedOut:
      return isPublic ? null : Routes.welcome;
    case AuthStatus.unverified:
      return location == Routes.verifyEmail ? null : Routes.verifyEmail;
    case AuthStatus.signedIn:
      break;
  }
  if (locationGate) {
    return location == Routes.locationAccess ? null : Routes.locationAccess;
  }
  final isEntry =
      isPublic ||
      location == Routes.verifyEmail ||
      location == Routes.accountLoading ||
      location == Routes.locationAccess;
  final inSetup = location.startsWith('/setup/');
  return switch (account) {
    // Wait on the loading screen when arriving; screens already open keep
    // showing their own loading states.
    AccountStatus.loading || AccountStatus.unavailable =>
      isEntry && location != Routes.accountLoading
          ? Routes.accountLoading
          : null,
    AccountStatus.needsSetup => inSetup ? null : Routes.setupProfile,
    // Setup is finished: the setup steps lead to the celebration screen
    // (this is also where finishing setup lands as soon as it is saved).
    AccountStatus.ready || AccountStatus.none =>
      isEntry
          ? Routes.home
          : inSetup && location != Routes.setupComplete
          ? Routes.setupComplete
          : null,
  };
}
