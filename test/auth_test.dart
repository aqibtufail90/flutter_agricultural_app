// Authentication: navigation guard, error mapping, session state and every
// auth screen flow, run against an in-memory Firebase stand-in.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_agricultural_app/core/router/app_router.dart';
import 'package:flutter_agricultural_app/core/icons/phosphor_icons.dart';
import 'package:flutter_agricultural_app/core/router/auth_guard.dart';
import 'package:flutter_agricultural_app/core/widgets/app_text_field.dart';
import 'package:flutter_agricultural_app/features/auth/auth_widgets.dart';
import 'package:flutter_agricultural_app/features/auth/forgot_password_screen.dart';
import 'package:flutter_agricultural_app/features/auth/sign_in_screen.dart';
import 'package:flutter_agricultural_app/features/auth/verify_email_screen.dart';
import 'package:flutter_agricultural_app/features/auth/welcome_screen.dart';
import 'package:flutter_agricultural_app/features/dashboard/dashboard_screen.dart';
import 'package:flutter_agricultural_app/features/onboarding/onboarding_screen.dart';
import 'package:flutter_agricultural_app/features/profile/profile_screen.dart';
import 'package:flutter_agricultural_app/features/setup/profile_setup_screen.dart';
import 'package:flutter_agricultural_app/state/auth_state.dart';
import 'package:flutter_agricultural_app/state/setup_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

Future<void> settle(WidgetTester tester, [int seconds = 1]) async {
  await tester.pump();
  await tester.pump(Duration(seconds: seconds));
  await tester.pump(const Duration(milliseconds: 400));
}

/// The text input of the form field labelled [label].
Finder field(String label) => find.descendant(
  of: find.ancestor(
    of: find.text(label),
    matching: find.byType(CustomTextField),
  ),
  matching: find.byType(TextField),
);

Future<void> tapText(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(target);
}

Future<void> fillSignIn(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  await tester.enterText(field('Email address'), email);
  await tester.enterText(field('Password'), password);
  await tester.pump();
}

const newFarmer = AuthUser(
  uid: 'uid-google',
  email: 'zainab.farms@example.com',
  displayName: 'Zainab Ali',
  emailVerified: true,
  providerIds: {'google.com'},
);

void main() {
  setUpAll(loadAppFonts);

  group('Navigation guard', () {
    const out = AuthSession.signedOut();
    const pending = AuthSession(unverifiedFarmer);
    const member = AuthSession(testFarmer);

    test('signed-out users only reach public screens', () {
      for (final route in publicRoutes) {
        expect(authRedirect(out, route), isNull, reason: route);
      }
      expect(authRedirect(out, Routes.home), Routes.welcome);
      expect(authRedirect(out, Routes.profile), Routes.welcome);
      expect(authRedirect(out, Routes.setupProfile), Routes.welcome);
      expect(authRedirect(out, Routes.verifyEmail), Routes.welcome);
      expect(authRedirect(out, '/farms/f1'), Routes.welcome);
    });

    test('unverified users are held on the verify screen', () {
      expect(authRedirect(pending, Routes.verifyEmail), isNull);
      expect(authRedirect(pending, Routes.home), Routes.verifyEmail);
      expect(authRedirect(pending, Routes.signIn), Routes.verifyEmail);
      expect(authRedirect(pending, Routes.setupProfile), Routes.verifyEmail);
    });

    test('signed-in users never return to the auth screens', () {
      for (final route in [...publicRoutes, Routes.verifyEmail]) {
        expect(authRedirect(member, route), Routes.home, reason: route);
        expect(
          authRedirect(member, route, account: AccountStatus.needsSetup),
          Routes.setupProfile,
          reason: 'accounts without a finished setup set up their farm first',
        );
      }
      expect(authRedirect(member, Routes.home), isNull);
      expect(authRedirect(member, '/home/finance/transactions/t1'), isNull);
    });

    test('setup is required until it is saved, and not repeatable after', () {
      const needs = AccountStatus.needsSetup;
      expect(
        authRedirect(member, Routes.home, account: needs),
        Routes.setupProfile,
      );
      expect(
        authRedirect(member, '/farms/f1', account: needs),
        Routes.setupProfile,
      );
      for (final step in [
        Routes.setupProfile,
        Routes.setupFarmSize,
        Routes.setupFarm,
        Routes.setupCrops,
        Routes.setupPreferences,
        Routes.setupComplete,
      ]) {
        expect(
          authRedirect(member, step, account: needs),
          isNull,
          reason: step,
        );
      }
      // Once saved, the steps lead to the celebration screen, which stays.
      expect(authRedirect(member, Routes.setupFarm), Routes.setupComplete);
      expect(
        authRedirect(member, Routes.setupPreferences),
        Routes.setupComplete,
      );
      expect(authRedirect(member, Routes.setupComplete), isNull);
    });

    test('while the profile loads, arrivals wait on the loading screen', () {
      for (final status in [AccountStatus.loading, AccountStatus.unavailable]) {
        expect(
          authRedirect(member, Routes.signIn, account: status),
          Routes.accountLoading,
        );
        expect(
          authRedirect(member, Routes.accountLoading, account: status),
          isNull,
        );
        // Screens already open keep their own loading states.
        expect(authRedirect(member, Routes.home, account: status), isNull);
      }
      expect(authRedirect(member, Routes.accountLoading), Routes.home);
      expect(
        authRedirect(
          member,
          Routes.accountLoading,
          account: AccountStatus.needsSetup,
        ),
        Routes.setupProfile,
      );
    });

    test('splash is never redirected; it routes itself', () {
      for (final s in [out, pending, member]) {
        expect(authRedirect(s, Routes.splash), isNull);
      }
    });

    test('Google accounts arrive verified, password accounts do not', () {
      expect(newFarmer.needsEmailVerification, isFalse);
      expect(unverifiedFarmer.needsEmailVerification, isTrue);
      expect(const AuthSession(newFarmer).status, AuthStatus.signedIn);
      expect(pending.status, AuthStatus.unverified);
    });
  });

  group('Firebase error mapping', () {
    AuthErrorKind kindOf(String code) =>
        AuthFailure.fromFirebaseCode(code).kind;

    test('maps every documented code to a clear message', () {
      expect(kindOf('invalid-email'), AuthErrorKind.invalidEmail);
      expect(kindOf('weak-password'), AuthErrorKind.weakPassword);
      expect(kindOf('email-already-in-use'), AuthErrorKind.emailAlreadyInUse);
      expect(kindOf('user-disabled'), AuthErrorKind.userDisabled);
      expect(kindOf('network-request-failed'), AuthErrorKind.network);
      expect(kindOf('too-many-requests'), AuthErrorKind.tooManyRequests);
      expect(kindOf('operation-not-allowed'), AuthErrorKind.configuration);
      expect(kindOf('invalid-api-key'), AuthErrorKind.configuration);
      expect(kindOf('popup-closed-by-user'), AuthErrorKind.cancelled);
      expect(kindOf('user-token-expired'), AuthErrorKind.sessionExpired);
      expect(kindOf('something-new'), AuthErrorKind.unknown);
    });

    test('wrong password and unknown email read the same', () {
      // Firebase merges these under email-enumeration protection; the app
      // must never reveal whether an account exists.
      for (final code in [
        'wrong-password',
        'user-not-found',
        'invalid-credential',
        'INVALID_LOGIN_CREDENTIALS',
      ]) {
        expect(kindOf(code), AuthErrorKind.invalidCredentials, reason: code);
        expect(
          AuthFailure.fromFirebaseCode(code).message,
          'Incorrect email or password. Check both and try again.',
        );
      }
    });
  });

  group('Validators', () {
    test('new passwords need 8+ characters with letters and numbers', () {
      expect(Validators.newPassword(''), isNotNull);
      expect(Validators.newPassword('abc123'), 'Use at least 8 characters');
      expect(
        Validators.newPassword('abcdefgh'),
        'Include at least one letter and one number',
      );
      expect(Validators.newPassword('12345678'), isNotNull);
      expect(Validators.newPassword('Harvest2026'), isNull);
    });

    test('confirmation must match', () {
      expect(Validators.confirmPassword('Harvest2026', ''), isNotNull);
      expect(
        Validators.confirmPassword('Harvest2026', 'Harvest2025'),
        'Passwords don\'t match',
      );
      expect(Validators.confirmPassword('Harvest2026', 'Harvest2026'), isNull);
    });

    test('emails', () {
      expect(Validators.email('name@example.com'), isNull);
      expect(Validators.email('  name@example.com  '), isNull);
      expect(Validators.email('name@'), isNotNull);
      expect(Validators.email('name.example.com'), isNotNull);
    });
  });

  group('Session state', () {
    ProviderContainer containerWith(FakeAuthRepository repo) {
      final c = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('starts from the restored session', () {
      final c = containerWith(FakeAuthRepository(signedInAs: testFarmer));
      expect(c.read(authProvider).user?.uid, testFarmer.uid);
      expect(c.read(authProvider).status, AuthStatus.signedIn);
    });

    test(
      'sign-up publishes one complete session, then sends the email',
      () async {
        final repo = FakeAuthRepository();
        final c = containerWith(repo);
        final seen = <AuthSession>[];
        c.listen(authProvider, (_, next) => seen.add(next));

        final sent = await c
            .read(authProvider.notifier)
            .signUpWithEmail(
              fullName: '  Zainab Ali ',
              email: ' zainab@example.com ',
              password: 'Harvest2026',
            );

        expect(sent, isTrue);
        // The half-made account (no name yet) was never published.
        expect(seen, hasLength(1));
        expect(seen.single.user?.displayName, 'Zainab Ali');
        expect(seen.single.status, AuthStatus.unverified);
        expect(seen.single.isNewUser, isTrue);
        expect(repo.accounts.keys, ['zainab@example.com']);
        expect(repo.verificationEmailsTo, ['zainab@example.com']);
        expect(
          c.read(authProvider.notifier).verificationEmailSentAt,
          isNotNull,
        );
      },
    );

    test(
      'a second request while one runs is refused, not duplicated',
      () async {
        final repo = FakeAuthRepository(signedInAs: null)
          ..addAccount(testFarmer, password: 'Harvest2026')
          ..gate = Completer<void>();
        final notifier = containerWith(repo).read(authProvider.notifier);

        final first = notifier.signInWithEmail(
          email: testFarmer.email!,
          password: 'Harvest2026',
        );
        await expectLater(
          notifier.signInWithGoogle(),
          throwsA(
            isA<AuthFailure>().having(
              (f) => f.kind,
              'kind',
              AuthErrorKind.busy,
            ),
          ),
        );
        repo.gate!.complete();
        await first;
        expect(repo.calls, ['signInWithEmail']);
      },
    );

    test('the profile shows the signed-in user', () {
      final c = containerWith(FakeAuthRepository(signedInAs: newFarmer));
      expect(c.read(setupProvider).fullName, 'Zainab Ali');
      expect(c.read(setupProvider).email, 'zainab.farms@example.com');
    });

    test('sign-out clears the session', () async {
      final repo = FakeAuthRepository(signedInAs: testFarmer);
      final c = containerWith(repo);
      await c.read(authProvider.notifier).signOut();
      expect(c.read(authProvider).status, AuthStatus.signedOut);
      expect(repo.currentUser, isNull);
    });
  });

  group('Launch & guards', () {
    testWidgets('a restored session skips onboarding and opens the app', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      // As after closing and reopening the app: Firebase restored the user.
      await pumpApp(
        tester,
        Routes.splash,
        auth: FakeAuthRepository(signedInAs: testFarmer),
      );
      await tester.pump(const Duration(seconds: 4));
      await settle(tester);
      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(find.byType(OnboardingScreen), findsNothing);
    });

    testWidgets('an unverified session reopens on the verify screen', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      await pumpApp(
        tester,
        Routes.splash,
        auth: FakeAuthRepository(signedInAs: unverifiedFarmer),
      );
      await tester.pump(const Duration(seconds: 4));
      await settle(tester);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
      expect(
        find.textContaining('aqib.hussain@example.com', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('signed-out users opening the app are sent to Welcome', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      await pumpApp(tester, Routes.home, auth: FakeAuthRepository());
      await settle(tester);
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.byType(DashboardScreen), findsNothing);
    });

    testWidgets('signed-in users opening Sign In land on the dashboard', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      await pumpApp(
        tester,
        Routes.signIn,
        auth: FakeAuthRepository(signedInAs: testFarmer),
      );
      await settle(tester);
      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(find.byType(SignInScreen), findsNothing);
    });
  });

  group('Sign up', () {
    Future<void> fillSignUp(
      WidgetTester tester, {
      required String email,
    }) async {
      await tester.enterText(field('Full name'), 'Zainab Ali');
      await tester.enterText(field('Email address'), email);
      await tester.enterText(field('Password'), 'Harvest2026');
      await tester.enterText(field('Confirm password'), 'Harvest2026');
      await tester.pump();
      final terms = find.byType(Checkbox);
      await tester.ensureVisible(terms);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(terms);
      await tester.pump();
    }

    testWidgets('creates the account, saves the name and asks to verify', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final repo = FakeAuthRepository();
      await pumpApp(tester, Routes.signUp, auth: repo);
      await fillSignUp(tester, email: 'zainab@example.com');
      await tapText(tester, 'Create Account');
      await settle(tester);

      final account = repo.accounts['zainab@example.com']!;
      expect(account.user.displayName, 'Zainab Ali');
      expect(account.password, 'Harvest2026');
      expect(repo.verificationEmailsTo, ['zainab@example.com']);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
      expect(
        find.textContaining('zainab@example.com', findRichText: true),
        findsOneWidget,
      );
      // The email just went out, so resending waits.
      expect(find.textContaining('Resend in'), findsOneWidget);
    });

    testWidgets('checks passwords match before contacting Firebase', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final repo = FakeAuthRepository();
      await pumpApp(tester, Routes.signUp, auth: repo);
      await fillSignUp(tester, email: 'zainab@example.com');
      await tester.enterText(field('Confirm password'), 'Harvest2025');
      await tapText(tester, 'Create Account');
      await settle(tester);
      expect(find.text('Passwords don\'t match'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('an existing email offers to sign in instead', (tester) async {
      setPhone(tester, phones[1]);
      final repo = FakeAuthRepository()
        ..addAccount(testFarmer, password: 'Harvest2026');
      await pumpApp(tester, Routes.signUp, auth: repo);
      await fillSignUp(tester, email: testFarmer.email!);
      await tapText(tester, 'Create Account');
      await settle(tester);

      expect(find.text('This email is already registered'), findsOneWidget);
      expect(
        find.text('Looks like you already have a GrowLedger account.'),
        findsOneWidget,
      );
      await tapText(tester, 'Sign in instead');
      await settle(tester);
      expect(find.byType(SignInScreen), findsOneWidget);
      final email = tester.widget<TextField>(field('Email address'));
      expect(email.controller!.text, testFarmer.email);
    });

    testWidgets('Google sign-up takes a new user into farm setup', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final repo = FakeAuthRepository()..googleAccount = newFarmer;
      await pumpApp(tester, Routes.signUp, auth: repo);
      await tapText(tester, 'Sign up with Google');
      await settle(tester);
      expect(find.byType(ProfileSetupScreen), findsOneWidget);
    });
  });

  group('Sign in', () {
    FakeAuthRepository repoWithFarmer() =>
        FakeAuthRepository()..addAccount(testFarmer, password: 'Harvest2026');

    testWidgets('valid credentials open the dashboard', (tester) async {
      setPhone(tester, phones[1]);
      final repo = repoWithFarmer();
      await pumpApp(tester, Routes.signIn, auth: repo);
      await fillSignIn(
        tester,
        email: testFarmer.email!,
        password: 'Harvest2026',
      );
      await tapText(tester, 'Sign In');
      await settle(tester);
      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets('a wrong password shows a clear error and stays put', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final repo = repoWithFarmer();
      await pumpApp(tester, Routes.signIn, auth: repo);
      await fillSignIn(tester, email: testFarmer.email!, password: 'nope-1234');
      await tapText(tester, 'Sign In');
      await settle(tester);
      expect(
        find.text('Incorrect email or password. Check both and try again.'),
        findsOneWidget,
      );
      expect(find.text('Reset your password'), findsOneWidget);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(repo.currentUser, isNull);
    });

    testWidgets('an unknown email gets the same error', (tester) async {
      setPhone(tester, phones[1]);
      await pumpApp(tester, Routes.signIn, auth: repoWithFarmer());
      await fillSignIn(
        tester,
        email: 'nobody@example.com',
        password: 'Harvest2026',
      );
      await tapText(tester, 'Sign In');
      await settle(tester);
      expect(
        find.text('Incorrect email or password. Check both and try again.'),
        findsOneWidget,
      );
    });

    for (final (code, message) in [
      (
        'user-disabled',
        'This account has been disabled. Contact GrowLedger support for help.',
      ),
      (
        'network-request-failed',
        'No internet connection. Check your network and try again.',
      ),
      (
        'too-many-requests',
        'Too many attempts. Please wait a few minutes and try again.',
      ),
    ]) {
      testWidgets('shows "$code" to the user', (tester) async {
        setPhone(tester, phones[1]);
        final repo = repoWithFarmer()
          ..nextFailure = AuthFailure.fromFirebaseCode(code);
        await pumpApp(tester, Routes.signIn, auth: repo);
        await fillSignIn(
          tester,
          email: testFarmer.email!,
          password: 'Harvest2026',
        );
        await tapText(tester, 'Sign In');
        await settle(tester);
        expect(find.text(message), findsOneWidget);
        expect(find.byType(SignInScreen), findsOneWidget);
      });
    }

    testWidgets('validates before sending anything', (tester) async {
      setPhone(tester, phones[1]);
      final repo = repoWithFarmer();
      await pumpApp(tester, Routes.signIn, auth: repo);
      await tapText(tester, 'Sign In');
      await settle(tester);
      expect(find.text('Please enter your email address'), findsOneWidget);
      expect(find.text('Please enter your password'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('shows progress and ignores repeated taps', (tester) async {
      setPhone(tester, phones[1]);
      final repo = repoWithFarmer()..gate = Completer<void>();
      await pumpApp(tester, Routes.signIn, auth: repo);
      await fillSignIn(
        tester,
        email: testFarmer.email!,
        password: 'Harvest2026',
      );
      await tapText(tester, 'Sign In');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Sign In'), findsNothing); // label swapped for spinner
      // Hammer the button and the keyboard's done key.
      final button = find.bySemanticsLabel('Sign In');
      await tester.tap(button, warnIfMissed: false);
      await tester.tap(button, warnIfMissed: false);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      repo.gate!.complete();
      await settle(tester);
      expect(repo.calls, ['signInWithEmail']);
      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets('an unverified account is sent to verify, then on in', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final repo = FakeAuthRepository()
        ..addAccount(unverifiedFarmer, password: 'Harvest2026');
      await pumpApp(tester, Routes.signIn, auth: repo);
      await fillSignIn(
        tester,
        email: unverifiedFarmer.email!,
        password: 'Harvest2026',
      );
      await tapText(tester, 'Sign In');
      await settle(tester);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);

      // Not verified yet: say so.
      await tapText(tester, 'I\'ve verified my email');
      await settle(tester);
      expect(find.textContaining('isn\'t verified yet'), findsOneWidget);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);

      // The user opens the link; the next check lets them in.
      repo.verifiedOnServer = true;
      await tapText(tester, 'I\'ve verified my email');
      await settle(tester);
      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets('Google sign-in: cancel is quiet, success opens the app', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final repo = FakeAuthRepository()
        ..addAccount(newFarmer, password: ''); // returning Google user
      final db = FakeFirebaseFirestore();
      await seedAccount(db, newFarmer); // finished setup on an earlier visit
      await pumpApp(tester, Routes.signIn, auth: repo, firestore: db);

      // The user closes the account picker.
      await tapText(tester, 'Continue with Google');
      await settle(tester);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.byType(AuthMessageBanner), findsOneWidget);
      expect(find.byIcon(PhosphorIconsFill.warningCircle), findsNothing);

      // A failure is explained.
      repo.nextFailure = AuthFailure.fromFirebaseCode('network-request-failed');
      await tapText(tester, 'Continue with Google');
      await settle(tester);
      expect(
        find.text('No internet connection. Check your network and try again.'),
        findsOneWidget,
      );

      // Then it works; a returning user goes straight to the dashboard.
      repo.googleAccount = newFarmer;
      await tapText(tester, 'Continue with Google');
      await settle(tester);
      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(repo.calls.where((c) => c == 'signInWithGoogle'), hasLength(3));
    });
  });

  group('Verify email', () {
    testWidgets('moves on by itself once the link is opened', (tester) async {
      setPhone(tester, phones[1]);
      final repo = FakeAuthRepository(signedInAs: unverifiedFarmer);
      await pumpApp(tester, Routes.verifyEmail, auth: repo);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);

      repo.verifiedOnServer = true;
      await tester.pump(VerifyEmailScreen.pollInterval);
      await settle(tester);
      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets('resends the email, then waits before allowing another', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final repo = FakeAuthRepository(signedInAs: unverifiedFarmer);
      await pumpApp(tester, Routes.verifyEmail, auth: repo);
      await tapText(tester, 'Resend email');
      await settle(tester);
      expect(repo.verificationEmailsTo, [unverifiedFarmer.email]);
      expect(find.textContaining('Resend in'), findsOneWidget);
      await tester.pump(const Duration(seconds: 61));
      await tester.pump(const Duration(seconds: 4)); // let the toast finish
      expect(find.text('Resend email'), findsOneWidget);
    });

    testWidgets('"Use a different account" signs out', (tester) async {
      setPhone(tester, phones[1]);
      final repo = FakeAuthRepository(signedInAs: unverifiedFarmer);
      await pumpApp(tester, Routes.verifyEmail, auth: repo);
      await tapText(tester, 'Use a different account');
      await settle(tester, 2);
      expect(repo.currentUser, isNull);
      expect(find.byType(WelcomeScreen), findsOneWidget);
    });
  });

  group('Forgot password', () {
    testWidgets('sends the reset link and returns to sign in', (tester) async {
      setPhone(tester, phones[1]);
      final repo = FakeAuthRepository();
      await pumpApp(tester, Routes.signIn, auth: repo);
      await tester.enterText(
        field('Email address'),
        'aqib.hussain@example.com',
      );
      await tapText(tester, 'Forgot password?');
      await settle(tester);
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      // The email carried over from the sign-in form.
      final email = tester.widget<TextField>(field('Email address'));
      expect(email.controller!.text, 'aqib.hussain@example.com');

      await tapText(tester, 'Send reset link');
      await settle(tester);
      expect(repo.resetEmailsTo, ['aqib.hussain@example.com']);
      expect(find.text('Check your email'), findsOneWidget);
      expect(
        find.textContaining('aqib.hussain@example.com', findRichText: true),
        findsOneWidget,
      );

      await tapText(tester, 'Back to sign in');
      await settle(tester);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('validates the email and explains failures', (tester) async {
      setPhone(tester, phones[1]);
      final repo = FakeAuthRepository();
      await pumpApp(tester, Routes.forgotPassword, auth: repo);
      await tester.enterText(field('Email address'), 'aqib@');
      await tapText(tester, 'Send reset link');
      await settle(tester);
      expect(
        find.text('Enter a valid email, e.g. name@example.com'),
        findsOneWidget,
      );
      expect(repo.calls, isEmpty);

      await tester.enterText(field('Email address'), 'aqib@example.com');
      repo.nextFailure = AuthFailure.fromFirebaseCode('too-many-requests');
      await tapText(tester, 'Send reset link');
      await settle(tester);
      expect(
        find.text(
          'Too many attempts. Please wait a few minutes and try again.',
        ),
        findsOneWidget,
      );
      expect(find.text('Check your email'), findsNothing);
    });

    testWidgets('opened directly, "Back to sign in" still works', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      await pumpApp(tester, Routes.forgotPassword);
      await tapText(tester, 'Back to sign in');
      await settle(tester);
      expect(find.byType(SignInScreen), findsOneWidget);
    });
  });

  group('Keyboard', () {
    for (final route in [
      Routes.signIn,
      Routes.signUp,
      Routes.forgotPassword,
      Routes.verifyEmail,
    ]) {
      testWidgets('$route stays usable with the keyboard open at 320 px', (
        tester,
      ) async {
        setPhone(tester, compactPhone);
        await pumpApp(tester, route);
        // A typical on-screen keyboard leaves ~270 px of a 568 px screen.
        tester.view.viewInsets = const FakeViewPadding(bottom: 600);
        addTearDown(tester.view.resetViewInsets);
        await settle(tester);
        expect(tester.takeException(), isNull);
        // Every field and button can still be scrolled into view.
        final scroll = find.byType(Scrollable).first;
        await tester.drag(scroll, const Offset(0, -2000));
        await settle(tester);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Sign out', () {
    testWidgets('from Profile returns to Welcome and locks the app', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final repo = FakeAuthRepository(signedInAs: testFarmer);
      await pumpApp(tester, Routes.profile, auth: repo);
      expect(find.byType(ProfileScreen), findsOneWidget);
      // The profile shows the signed-in account.
      expect(find.text('Aqib Hussain'), findsWidgets);

      final signOut = find.text('Sign out');
      await tester.scrollUntilVisible(
        signOut,
        300,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      await tester.ensureVisible(signOut);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(signOut);
      await settle(tester);
      await tester.tap(find.text('Sign out').last); // confirm in the dialog
      await settle(tester, 2);

      expect(repo.currentUser, isNull);
      expect(repo.calls, contains('signOut'));
      expect(find.byType(WelcomeScreen), findsOneWidget);
    });
  });
}
