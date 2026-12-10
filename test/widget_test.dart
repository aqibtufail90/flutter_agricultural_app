// Behaviour tests for navigation, onboarding and key workflows.
// Layout across every route and device class lives in test/layout.
import 'package:flutter/material.dart';
import 'package:flutter_agricultural_app/core/router/app_router.dart';
import 'package:flutter_agricultural_app/core/widgets/app_bottom_nav.dart';
import 'package:flutter_agricultural_app/core/widgets/brand.dart';
import 'package:flutter_agricultural_app/core/widgets/cards/activity_card.dart';
import 'package:flutter_agricultural_app/data/catalog/catalog.dart';
import 'package:flutter_agricultural_app/data/firestore/codecs.dart';
import 'package:flutter_agricultural_app/data/models/models.dart';
import 'package:flutter_agricultural_app/features/activities/activities_screen.dart';
import 'package:flutter_agricultural_app/features/crops/crop_screens.dart';
import 'package:flutter_agricultural_app/features/farms/farm_forms.dart';
import 'package:flutter_agricultural_app/features/farms/my_farms_screen.dart';
import 'package:flutter_agricultural_app/features/inventory/inventory_screens.dart';
import 'package:flutter_agricultural_app/features/onboarding/onboarding_screen.dart';
import 'package:flutter_agricultural_app/features/profile/profile_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

Future<void> settle(WidgetTester tester, [int seconds = 1]) async {
  await tester.pump();
  await tester.pump(Duration(seconds: seconds));
  await tester.pump(const Duration(milliseconds: 400));
}

/// The page's main (vertical) scroll view.
Finder mainScroll() => find
    .byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    )
    .first;

/// The bottom-bar item for a tab (labels also appear inside pages).
Finder navItem(String label) => find.descendant(
  of: find.byType(PremiumBottomNavigation),
  matching: find.bySemanticsLabel(label),
);

void main() {
  setUpAll(loadAppFonts);

  testWidgets('Splash plays its intro and hands off to onboarding', (
    tester,
  ) async {
    setPhone(tester, phones[1]);
    await pumpApp(tester, Routes.splash);
    expect(find.byType(GrowLedgerMark), findsWidgets);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(OnboardingScreen), findsOneWidget);
  });

  testWidgets('Onboarding: four pages, Continue → Get Started → Welcome', (
    tester,
  ) async {
    setPhone(tester, phones[1]);
    await pumpApp(tester, Routes.onboarding);
    expect(find.text('One Place.', findRichText: true), findsNothing);
    for (var i = 0; i < 3; i++) {
      expect(find.bySemanticsLabel('Continue'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Continue'));
      await settle(tester);
    }
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.bySemanticsLabel('Page 4 of 4'), findsOneWidget);
    await tester.tap(find.text('Get Started'));
    await settle(tester, 2);
    expect(find.text('Create Account'), findsOneWidget);
  });

  testWidgets('Onboarding: Skip goes straight to Welcome', (tester) async {
    setPhone(tester, phones[1]);
    await pumpApp(tester, Routes.onboarding);
    await tester.tap(find.bySemanticsLabel('Skip introduction'));
    await settle(tester, 2);
    expect(find.text('Create Account'), findsOneWidget);
  });

  testWidgets('Onboarding: "Sign in" on the last page opens Sign In', (
    tester,
  ) async {
    setPhone(tester, phones[1]);
    await pumpApp(tester, Routes.onboarding);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.bySemanticsLabel('Continue'));
      await settle(tester);
    }
    await tester.tap(
      find.bySemanticsLabel('I already have an account. Sign in'),
    );
    await settle(tester, 2);
    expect(find.text('Welcome back', skipOffstage: false), findsWidgets);
  });

  testWidgets('Sign up shows validation errors for an empty form', (
    tester,
  ) async {
    setPhone(tester, phones[1]);
    await pumpApp(tester, Routes.signUp);
    await tester.ensureVisible(find.text('Create Account'));
    await tester.pump();
    await tester.tap(find.text('Create Account'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(
      find.text('Please enter your full name'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Please enter your full name'), findsOneWidget);
  });

  testWidgets('Bottom navigation switches tabs and keeps each tab alive', (
    tester,
  ) async {
    setPhone(tester, phones[1]);
    await pumpApp(tester, Routes.home);
    await tester.tap(navItem('Activities'));
    await settle(tester);
    expect(find.byType(ActivitiesScreen), findsOneWidget);
    await tester.tap(navItem('Profile'));
    await settle(tester);
    expect(find.byType(ProfileScreen), findsOneWidget);
    // Activities is still mounted in the background (state preserved).
    expect(find.byType(ActivitiesScreen, skipOffstage: false), findsOneWidget);
  });

  testWidgets('Module pages keep the bar; forms hide it', (tester) async {
    setPhone(tester, phones[1]);
    await pumpApp(tester, Routes.home);
    // Open Inventory from the Home module grid.
    final inventory = find.text('Inventory');
    await tester.scrollUntilVisible(inventory, 300, scrollable: mainScroll());
    await tester.ensureVisible(inventory);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(inventory);
    await settle(tester);
    expect(find.byType(InventoryDashboardScreen), findsOneWidget);
    expect(find.byType(PremiumBottomNavigation), findsOneWidget);
    // A full-screen form covers the bar.
    await tester.tap(find.byTooltip('Add item'));
    await settle(tester);
    expect(find.byType(InventoryFormScreen), findsOneWidget);
    expect(
      find.byType(PremiumBottomNavigation, skipOffstage: true).hitTestable(),
      findsNothing,
    );
  });

  testWidgets('Opening a crop from Home selects the Farms tab', (tester) async {
    setPhone(tester, phones[1]);
    final db = FakeFirebaseFirestore();
    await seedAccount(db, testFarmer);
    await seedRecord(
      db,
      testFarmer,
      Codecs.crops,
      ActiveCrop(
        id: 'crop-1',
        crop: Catalog.wheat,
        variety: 'Akbar-2019',
        field: 'North Block',
        farmId: 'green-valley',
        acres: 12,
        sownOn: Clock.today.subtract(const Duration(days: 30)),
        harvestOn: Clock.today.add(const Duration(days: 120)),
      ),
    );
    await pumpApp(tester, Routes.home, firestore: db);
    final wheat = find.text('Wheat');
    await tester.scrollUntilVisible(wheat, 300, scrollable: mainScroll());
    await tester.ensureVisible(wheat.first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(wheat.first);
    await settle(tester);
    expect(find.byType(CropDetailsScreen), findsOneWidget);
    final bar = tester.widget<PremiumBottomNavigation>(
      find.byType(PremiumBottomNavigation),
    );
    expect(bar.index, 1, reason: 'Farms tab should be selected');
  });

  testWidgets('Navigation bar hides while the keyboard is open', (
    tester,
  ) async {
    setPhone(tester, phones[1]);
    await pumpApp(tester, Routes.home);
    IgnorePointer barGate() => tester.widget<IgnorePointer>(
      find
          .ancestor(
            of: find.byType(PremiumBottomNavigation),
            matching: find.byType(IgnorePointer),
          )
          .first,
    );
    expect(barGate().ignoring, isFalse);
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    await settle(tester);
    expect(barGate().ignoring, isTrue);
  });

  testWidgets('Wide tablets use the navigation rail', (tester) async {
    setPhone(tester, wideTablet);
    await pumpApp(tester, Routes.home);
    expect(find.byType(PremiumNavigationRail), findsOneWidget);
    expect(find.byType(PremiumBottomNavigation), findsNothing);
  });

  testWidgets('Add farm validates, then saves to My Farms', (tester) async {
    setPhone(tester, phones[1]);
    await pumpApp(tester, Routes.farms);
    await tester.tap(find.byTooltip('Add farm'));
    await settle(tester);
    expect(find.byType(FarmFormScreen), findsOneWidget);
    await tester.tap(find.text('Add farm').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Enter a farm name (3+ characters)'), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Sunrise Orchards');
    await tester.enterText(fields.at(1), 'Pakpattan, Punjab');
    await tester.enterText(fields.at(2), '25');
    await tester.pump();
    await tester.tap(find.text('Add farm').last);
    await settle(tester, 2);
    expect(find.byType(MyFarmsScreen), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Sunrise Orchards'),
      300,
      scrollable: mainScroll(),
    );
    expect(find.text('Sunrise Orchards'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5)); // let the snackbar finish
  });

  testWidgets('Recording an activity adds it to the schedule', (tester) async {
    setPhone(tester, phones[1]);
    await pumpApp(tester, Routes.activities);
    await tester.tap(find.text('Add Activity'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'Check canal gate');
    // Let the field's show-on-screen scroll finish; a scrolling view ignores taps.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('Add to schedule'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Add to schedule'));
    await settle(tester);
    // The sheet closed and the new task is now a card in today's timeline.
    expect(find.byType(TextField), findsNothing);
    expect(
      find.descendant(
        of: find.byType(ActivityCard),
        matching: find.text('Check canal gate'),
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5)); // let the snackbar finish
  });
}
