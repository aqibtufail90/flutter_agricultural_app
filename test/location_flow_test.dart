// The location step after signing in: permission states, the location
// screen, saving the position and never prompting on a plain relaunch.
import 'package:flutter_agricultural_app/core/router/auth_guard.dart';
import 'package:flutter_agricultural_app/core/router/routes.dart';
import 'package:flutter_agricultural_app/features/dashboard/dashboard_screen.dart';
import 'package:flutter_agricultural_app/features/location/location_access_screen.dart';
import 'package:flutter_agricultural_app/state/auth_state.dart';
import 'package:flutter_agricultural_app/state/location_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_test.dart' show fillSignIn, settle, tapText, newFarmer;
import 'support/test_app.dart';

Future<void> signInWithEmail(WidgetTester tester) async {
  await fillSignIn(tester, email: testFarmer.email!, password: 'Harvest2026');
  await tapText(tester, 'Sign In');
  await settle(tester);
}

void main() {
  setUpAll(loadAppFonts);

  group('Navigation guard', () {
    const member = AuthSession(testFarmer);

    test('an open location step comes before everything else', () {
      for (final route in [Routes.signIn, Routes.home, Routes.accountLoading]) {
        expect(
          authRedirect(member, route, locationGate: true),
          Routes.locationAccess,
          reason: route,
        );
      }
      expect(
        authRedirect(member, Routes.locationAccess, locationGate: true),
        isNull,
      );
    });

    test('once closed, the location screen moves on', () {
      expect(authRedirect(member, Routes.locationAccess), Routes.home);
      expect(
        authRedirect(
          member,
          Routes.locationAccess,
          account: AccountStatus.needsSetup,
        ),
        Routes.setupProfile,
      );
    });

    test('signed-out and unverified sessions never see it', () {
      expect(
        authRedirect(
          const AuthSession.signedOut(),
          Routes.home,
          locationGate: true,
        ),
        Routes.welcome,
      );
      expect(
        authRedirect(
          const AuthSession(unverifiedFarmer),
          Routes.home,
          locationGate: true,
        ),
        Routes.verifyEmail,
      );
    });
  });

  group('After signing in', () {
    FakeAuthRepository repoWithFarmer() =>
        FakeAuthRepository()..addAccount(testFarmer, password: 'Harvest2026');

    testWidgets('asks straight away; allowing saves the place and opens the '
        'dashboard', (tester) async {
      setPhone(tester, phones[1]);
      final db = FakeFirebaseFirestore();
      await seedAccount(db, testFarmer);
      final location = FakeLocationService(
        access: LocationAccess.denied,
        afterRequest: LocationAccess.granted,
      );
      await pumpApp(
        tester,
        Routes.signIn,
        auth: repoWithFarmer(),
        firestore: db,
        locationService: location,
      );
      await signInWithEmail(tester);
      await settle(tester);

      expect(location.prompts, 1);
      expect(location.positionReads, 1);
      expect(find.byType(DashboardScreen), findsOneWidget);
      final saved =
          (await db.doc('users/${testFarmer.uid}').get())
                  .data()!['lastLocation']
              as Map;
      expect(saved['lat'], FakeLocationService.sahiwal.lat);
      expect(saved['lng'], FakeLocationService.sahiwal.lng);
      expect(saved['label'], 'Sahiwal, Punjab');
    });

    testWidgets('Google sign-in with location already allowed: no screen, '
        'the position is read in the background', (tester) async {
      setPhone(tester, phones[1]);
      final repo = FakeAuthRepository()..addAccount(newFarmer, password: '');
      repo.googleAccount = newFarmer;
      final db = FakeFirebaseFirestore();
      await seedAccount(db, newFarmer);
      final location = FakeLocationService();
      await pumpApp(
        tester,
        Routes.signIn,
        auth: repo,
        firestore: db,
        locationService: location,
      );
      await tapText(tester, 'Continue with Google');
      await settle(tester);
      await settle(tester);

      expect(find.byType(LocationAccessScreen), findsNothing);
      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(location.prompts, 0);
      expect(location.positionReads, 1);
      final doc = await db.doc('users/${newFarmer.uid}').get();
      expect(doc.data()!['lastLocation'], isNotNull);
    });

    testWidgets('denying explains, and the app can be used without it', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final location = FakeLocationService(access: LocationAccess.denied);
      await pumpApp(
        tester,
        Routes.signIn,
        auth: repoWithFarmer(),
        locationService: location,
      );
      await signInWithEmail(tester);

      expect(location.prompts, 1);
      expect(find.text('Location not allowed'), findsOneWidget);
      await tapText(tester, 'Continue without location');
      await settle(tester);
      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(location.positionReads, 0);
    });

    testWidgets('blocked for good: explains and offers the settings', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final location = FakeLocationService(
        access: LocationAccess.deniedForever,
      );
      await pumpApp(
        tester,
        Routes.signIn,
        auth: repoWithFarmer(),
        locationService: location,
      );
      await signInWithEmail(tester);

      expect(find.text('Location is blocked'), findsOneWidget);
      expect(location.prompts, 0, reason: 'the system can\'t ask any more');
      await tapText(tester, 'Open settings');
      await settle(tester);
      expect(location.settingsOpened, 1);
      await tapText(tester, 'Continue without location');
      await settle(tester);
      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets('location switched off on the device', (tester) async {
      setPhone(tester, compactPhone);
      final location = FakeLocationService(access: LocationAccess.serviceOff);
      await pumpApp(
        tester,
        Routes.signIn,
        auth: repoWithFarmer(),
        locationService: location,
      );
      await signInWithEmail(tester);

      expect(find.text('Location is turned off'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tapText(tester, 'Turn on location');
      await settle(tester);
      expect(location.settingsOpened, 1);
    });

    testWidgets('no GPS fix in time never blocks the dashboard', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final location = FakeLocationService(
        failure: const LocationFailure(LocationProblem.timeout, 'No fix'),
      );
      await pumpApp(
        tester,
        Routes.signIn,
        auth: repoWithFarmer(),
        locationService: location,
      );
      await signInWithEmail(tester);
      expect(find.byType(DashboardScreen), findsOneWidget);
    });
  });

  group('Reopening the app', () {
    testWidgets('a saved session never prompts again', (tester) async {
      setPhone(tester, phones[1]);
      final location = FakeLocationService(access: LocationAccess.denied);
      await pumpApp(tester, Routes.home, locationService: location);
      await settle(tester);
      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(find.byType(LocationAccessScreen), findsNothing);
      expect(location.prompts, 0);
    });

    testWidgets('with permission, the position is refreshed quietly', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final location = FakeLocationService();
      await pumpApp(tester, Routes.home, locationService: location);
      await settle(tester);
      expect(location.prompts, 0);
      expect(location.positionReads, 1);
    });
  });
}
