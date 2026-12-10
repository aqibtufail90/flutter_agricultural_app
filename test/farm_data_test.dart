// Module 1 with Firestore: farm setup, farms and fields, profile edits,
// empty / loading / error states. Runs against an in-memory Firestore.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_agricultural_app/core/router/app_router.dart';
import 'package:flutter_agricultural_app/data/catalog/catalog.dart';
import 'package:flutter_agricultural_app/data/location/location_service.dart';
import 'package:flutter_agricultural_app/data/models/models.dart';
import 'package:flutter_agricultural_app/features/dashboard/dashboard_screen.dart';
import 'package:flutter_agricultural_app/features/farms/my_farms_screen.dart';
import 'package:flutter_agricultural_app/features/setup/farm_setup_screen.dart';
import 'package:flutter_agricultural_app/features/setup/profile_setup_screen.dart';
import 'package:flutter_agricultural_app/features/setup/setup_complete_screen.dart';
import 'package:flutter_agricultural_app/state/account_state.dart';
import 'package:flutter_agricultural_app/state/app_state.dart';
import 'package:flutter_agricultural_app/state/auth_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

Future<void> settle(WidgetTester tester, [int seconds = 1]) async {
  await tester.pump();
  await tester.pump(Duration(seconds: seconds));
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> tapText(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  // Mid-screen, clear of sticky headers and bottom bars.
  await tester.runAsync(() async {});
  Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(target);
}

const googleFarmer = AuthUser(
  uid: 'uid-zainab',
  email: 'zainab.farms@example.com',
  displayName: 'Zainab Ali',
  emailVerified: true,
  providerIds: {'google.com'},
);

/// A farm with room for more fields (fixture).
const roomyFarm = Farm(
  id: 'f1',
  name: 'Canal View',
  location: 'Okara, Punjab',
  acres: 30,
  coverImage: 'assets/images/farm_cover.jpg',
  fields: [
    FieldPlot(id: 'p1', name: 'North', acres: 10, status: FieldStatus.growing),
  ],
  irrigation: 'Canal',
  soil: 'Loam',
);

Future<Map<String, dynamic>> farmDoc(
  FirebaseFirestore db,
  String uid,
  String id,
) async => (await db.doc('workspaces/$uid/farms/$id').get()).data()!;

void main() {
  setUpAll(loadAppFonts);

  testWidgets('a new account is taken through setup, and setup is saved', (
    tester,
  ) async {
    setPhone(tester, phones[1]);
    final db = FakeFirebaseFirestore();
    await pumpApp(
      tester,
      Routes.home,
      auth: FakeAuthRepository(signedInAs: googleFarmer),
      firestore: db,
    );
    await settle(tester);

    // No profile yet: the dashboard is not reachable.
    expect(find.byType(ProfileSetupScreen), findsOneWidget);
    // Only the account's own name is filled in; nothing invented.
    expect(find.text('Zainab Ali'), findsWidgets);
    expect(find.text('Aqib Hussain'), findsNothing);

    await tapText(tester, 'Continue');
    await settle(tester);
    await tapText(tester, 'Continue'); // farm size
    await settle(tester);
    expect(find.byType(FarmSetupScreen), findsOneWidget);
    expect(find.text('Green Valley Farm'), findsNothing);

    final inputs = find.byType(TextField);
    await tester.enterText(inputs.at(0), 'Zainab Fields');
    await tapText(tester, 'Use my location');
    await settle(tester);
    expect(find.text('Sahiwal, Punjab'), findsWidgets);
    expect(find.textContaining('GPS position saved'), findsOneWidget);
    await tapText(tester, 'Continue');
    await settle(tester);

    // Crops: nothing is pre-selected.
    expect(find.text('Select at least one crop'), findsOneWidget);
    await tapText(tester, 'Wheat');
    await tester.pump();
    await tapText(tester, 'Continue with 1 crop');
    await settle(tester);
    await tapText(tester, 'Finish Setup');
    await settle(tester, 2);

    expect(find.byType(SetupCompleteScreen), findsOneWidget);
    expect(find.text('Zainab Fields'), findsOneWidget);

    final profile = (await db.doc('users/uid-zainab').get()).data()!;
    expect(profile['setupComplete'], isTrue);
    expect(profile['fullName'], 'Zainab Ali');
    expect(profile['crops'], ['wheat']);
    expect(profile['workspaceId'], 'uid-zainab');
    final ws = (await db.doc('workspaces/uid-zainab').get()).data()!;
    expect(ws['ownerId'], 'uid-zainab');
    final farms = await db.collection('workspaces/uid-zainab/farms').get();
    final farm = farms.docs.single.data();
    expect(farm['name'], 'Zainab Fields');
    expect(farm['location'], 'Sahiwal, Punjab');
    expect(farm['acres'], 15);
    expect(farm['lat'], closeTo(30.6682, 1e-6));
    expect(farm['createdBy'], 'uid-zainab');

    await tapText(tester, 'Continue to Dashboard');
    await settle(tester, 2);
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.text('Zainab Fields'), findsWidgets);
  });

  testWidgets('location problems are explained, nothing is filled in', (
    tester,
  ) async {
    setPhone(tester, phones[1]);
    final db = FakeFirebaseFirestore();
    await pumpApp(
      tester,
      Routes.setupFarm,
      auth: FakeAuthRepository(signedInAs: googleFarmer),
      firestore: db,
      locationService: FakeLocationService(
        failure: LocationFailure(
          LocationProblem.denied,
          'Location permission wasn\'t given. You can type the location instead.',
        ),
      ),
    );
    await settle(tester);
    await tapText(tester, 'Use my location');
    await settle(tester);
    expect(
      find.text(
        'Location permission wasn\'t given. You can type the location instead.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('GPS position saved'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  Future<FakeFirebaseFirestore> noFarms() async {
    final db = FakeFirebaseFirestore();
    await seedAccount(db, testFarmer, farms: const []);
    return db;
  }

  testWidgets('no farms: My Farms shows an empty state, not demo data', (
    tester,
  ) async {
    setPhone(tester, phones[1]);
    await pumpApp(tester, Routes.farms, firestore: await noFarms());
    await settle(tester);
    expect(find.byType(MyFarmsScreen), findsOneWidget);
    expect(find.text('No farms yet'), findsOneWidget);
    expect(find.text('Green Valley Farm'), findsNothing);
  });

  testWidgets('no farms: the dashboard invites adding one', (tester) async {
    setPhone(tester, phones[1]);
    await pumpApp(tester, Routes.home, firestore: await noFarms());
    await settle(tester);
    expect(find.text('No farm yet'), findsOneWidget);
    expect(find.text('Green Valley Farm'), findsNothing);
  });

  testWidgets('no farms: recording work explains what to add first', (
    tester,
  ) async {
    setPhone(tester, phones[1]);
    await pumpApp(tester, Routes.activities, firestore: await noFarms());
    await settle(tester);
    await tester.tap(find.text('Add Activity'));
    await settle(tester);
    expect(find.text('Add a farm first, then map its fields.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('adding a farm checks for duplicates, then writes it', (
    tester,
  ) async {
    setPhone(tester, phones[1]);
    final db = FakeFirebaseFirestore();
    await seedAccount(db, testFarmer, farms: const [roomyFarm]);
    await pumpApp(tester, Routes.newFarm, firestore: db);
    await settle(tester);
    final inputs = find.byType(TextField);
    await tester.enterText(inputs.at(0), '  canal   VIEW ');
    await tester.enterText(inputs.at(1), 'Kasur, Punjab');
    await tester.enterText(inputs.at(2), '12');
    await tapText(tester, 'Add farm');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('You already have a farm with this name'), findsOneWidget);

    await tester.enterText(inputs.at(0), 'Kasur Plot');
    await tapText(tester, 'Add farm');
    await settle(tester, 2);
    final docs = await db.collection('workspaces/uid-farmer/farms').get();
    expect(
      docs.docs.map((d) => d.data()['name']),
      containsAll(['Canal View', 'Kasur Plot']),
    );
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('fields are added and edited in the farm document', (
    tester,
  ) async {
    setPhone(tester, phones[1]);
    final db = FakeFirebaseFirestore();
    await seedAccount(db, testFarmer, farms: const [roomyFarm]);

    await pumpApp(tester, Routes.newField('f1'), firestore: db);
    await settle(tester);
    final inputs = find.byType(TextField);
    await tester.enterText(inputs.at(0), 'north'); // same name, any case
    await tester.enterText(inputs.at(1), '25');
    await tapText(tester, 'Add field');
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.text('Canal View already has a field with this name'),
      findsOneWidget,
    );
    expect(
      find.text('Only 20 acres left unmapped on this farm'),
      findsOneWidget,
    );

    await tester.enterText(inputs.at(0), 'South Strip');
    await tester.enterText(inputs.at(1), '8');
    await tapText(tester, 'Wheat');
    await tapText(tester, 'Add field');
    await settle(tester, 2);
    final fields = (await farmDoc(db, 'uid-farmer', 'f1'))['fields'] as List;
    expect(fields.map((f) => f['name']), ['North', 'South Strip']);
    expect(fields.last['cropId'], Catalog.wheat.id);
    expect(fields.last['status'], 'growing');

    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('editing a field saves it in place', (tester) async {
    setPhone(tester, phones[1]);
    final db = FakeFirebaseFirestore();
    await seedAccount(db, testFarmer, farms: const [roomyFarm]);
    await pumpApp(tester, Routes.editField('f1', 'p1'), firestore: db);
    await settle(tester);
    await tester.enterText(find.byType(TextField).at(0), 'North Block');
    await tapText(tester, 'Save field');
    await settle(tester, 2);
    final fields = (await farmDoc(db, 'uid-farmer', 'f1'))['fields'] as List;
    expect(fields.single['name'], 'North Block');
    expect(fields.single['id'], 'p1');
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a farm removed elsewhere shows a clear message', (tester) async {
    setPhone(tester, phones[1]);
    await pumpApp(tester, Routes.farm('no-such-farm'));
    await settle(tester);
    expect(find.text('This farm isn\'t here any more'), findsOneWidget);
    expect(find.text('Back to my farms'), findsOneWidget);
  });

  testWidgets('farms that fail to load offer Try again', (tester) async {
    setPhone(tester, phones[1]);
    var attempts = 0;
    await pumpApp(
      tester,
      Routes.farms,
      overrides: [
        farmsStreamProvider.overrideWith((ref) {
          attempts++;
          return Stream<List<Farm>>.error(
            FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
          );
        }),
      ],
    );
    await settle(tester);
    expect(find.text('Your farms didn\'t load'), findsOneWidget);
    expect(find.textContaining('You\'re offline'), findsOneWidget);
    final before = attempts;
    await tapText(tester, 'Try again');
    await settle(tester);
    expect(attempts, greaterThan(before));
  });

  testWidgets('profile edits are saved to the account', (tester) async {
    setPhone(tester, phones[1]);
    final db = FakeFirebaseFirestore();
    await seedAccount(db, testFarmer);
    await pumpApp(tester, Routes.editProfile, firestore: db);
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'Aqib H. Khan');
    await tester.enterText(find.byType(TextField).at(2), '3011234567');
    await tapText(tester, 'Save changes');
    await settle(tester, 2);
    final p = (await db.doc('users/uid-farmer').get()).data()!;
    expect(p['fullName'], 'Aqib H. Khan');
    expect(p['phone'], '+92 301 1234567');
    expect(p['email'], testFarmer.email, reason: 'sign-in email is read-only');
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('settings changes are saved to the account', (tester) async {
    setPhone(tester, phones[1]);
    final db = FakeFirebaseFirestore();
    await seedAccount(db, testFarmer);
    await pumpApp(tester, Routes.language, firestore: db);
    await settle(tester);
    await tapText(tester, 'Urdu');
    await settle(tester);
    expect(
      (await db.doc('users/uid-farmer').get()).data()!['language'],
      'Urdu',
    );
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a slow first load offers Try again and Sign out', (
    tester,
  ) async {
    setPhone(tester, phones[1]);
    final never = StreamController<UserProfile?>();
    addTearDown(never.close);
    await pumpApp(
      tester,
      Routes.accountLoading,
      overrides: [profileProvider.overrideWith((ref) => never.stream)],
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Loading your farm…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 13));
    expect(find.text('This is taking longer than usual'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
  });
}
