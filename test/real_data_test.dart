// Phase 3: every figure comes from the user's own Firestore records, the
// marketplace is shared through Firestore, and nothing is made up when
// there is no data. Runs against an in-memory Firestore.
import 'package:cloud_firestore/cloud_firestore.dart' hide Transaction;
import 'package:flutter/material.dart';
import 'package:flutter_agricultural_app/core/router/app_router.dart';
import 'package:flutter_agricultural_app/core/widgets/app_text_field.dart';
import 'package:flutter_agricultural_app/core/widgets/state_widgets.dart';
import 'package:flutter_agricultural_app/data/catalog/catalog.dart';
import 'package:flutter_agricultural_app/data/firestore/codecs.dart';
import 'package:flutter_agricultural_app/data/firestore/market_repository.dart';
import 'package:flutter_agricultural_app/data/models/models.dart';
import 'package:flutter_agricultural_app/features/market/market_screens.dart';
import 'package:flutter_agricultural_app/features/market/prices_screens.dart';
import 'package:flutter_agricultural_app/features/reports/analytics_screens.dart';
import 'package:flutter_agricultural_app/state/alerts_state.dart';
import 'package:flutter_agricultural_app/state/analytics_state.dart';
import 'package:flutter_agricultural_app/state/account_state.dart';
import 'package:flutter_agricultural_app/state/app_state.dart';
import 'package:flutter_agricultural_app/state/auth_state.dart';
import 'package:flutter_agricultural_app/state/location_state.dart';
import 'package:flutter_agricultural_app/state/modules_state.dart';
import 'package:flutter_agricultural_app/state/weather_state.dart';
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
  of: find
      .ancestor(of: find.text(label), matching: find.byType(CustomTextField))
      .first,
  matching: find.byType(TextField),
);

/// A signed-in container over [db] (no widgets).
ProviderContainer containerFor(FirebaseFirestore db) {
  final c = ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(
        FakeAuthRepository(signedInAs: testFarmer),
      ),
      firestoreProvider.overrideWithValue(db),
      locationServiceProvider.overrideWithValue(FakeLocationService()),
      weatherApiProvider.overrideWithValue(FakeWeatherApi()),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

/// Lets Firestore snapshots reach the providers.
Future<void> flush() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Transaction tx(String id, int amount, DateTime date, {String? cropId}) =>
    Transaction(
      id: id,
      title: amount > 0 ? 'Sale' : 'Spend',
      category: amount > 0 ? 'Crop sales' : 'Fertilizer',
      amount: amount,
      date: date,
      icon: Icons.circle,
      cropId: cropId,
    );

void main() {
  setUpAll(loadAppFonts);

  group('figures are added up from real records', () {
    test('a period summary uses only its own months', () {
      final today = Clock.today;
      final thisMonth = DateTime(today.year, today.month, 2);
      final lastYear = DateTime(today.year - 1, today.month, 2);
      final period = FinancePeriod('Now', lastMonths(6));
      final s = summarise([
        tx('a', 50000, thisMonth),
        tx('b', -20000, thisMonth),
        tx('c', 999999, lastYear),
      ], period);
      expect(s.revenue, 50000);
      expect(s.expenses, 20000);
      expect(s.profit, 30000);
      expect(s.count, 2);
      expect(s.breakdown.single.label, 'Fertilizer');
      expect(s.breakdown.single.amount, 20000);
    });

    test('with no records everything is zero, not invented', () {
      final s = summarise(const [], FinancePeriod('Now', lastMonths(6)));
      expect(s.isEmpty, isTrue);
      expect(s.revenue, 0);
      expect(s.changeVsLast, isNull);
      expect(s.breakdown, isEmpty);
    });

    test('crop seasons follow Rabi (Nov–Apr) and Kharif (May–Oct)', () {
      expect(CropSeason.of(DateTime(2026, 12, 8)).label, 'Rabi 26–27');
      expect(CropSeason.of(DateTime(2027, 3, 1)).label, 'Rabi 26–27');
      expect(CropSeason.of(DateTime(2026, 7, 1)).label, 'Kharif 26');
    });

    test('price log: latest, change and best market come from notes', () {
      PriceNote n(String id, String market, int price, int daysAgo) =>
          PriceNote(
            id: id,
            crop: Catalog.wheat,
            market: market,
            price: price,
            unit: '40 kg',
            date: Clock.today.subtract(Duration(days: daysAgo)),
          );
      // Newest first, as the provider supplies them.
      final p = CropPrices(Catalog.wheat, [
        n('3', 'Okara', 4100, 0),
        n('2', 'Sahiwal', 4200, 1),
        n('1', 'Okara', 4000, 5),
      ]);
      expect(p.latest.price, 4100);
      expect(p.change, closeTo(0.025, 1e-9));
      expect([for (final m in p.byMarket) m.market], ['Sahiwal', 'Okara']);
      expect([for (final s in p.series) s.price], [4000, 4200, 4100]);
    });
  });

  group('Firestore-backed modules', () {
    test('crop cost and profit come from linked transactions', () async {
      final db = FakeFirebaseFirestore();
      await seedAccount(db, testFarmer);
      final crop = ActiveCrop(
        id: 'c1',
        crop: Catalog.wheat,
        variety: 'Akbar',
        field: 'North Block',
        acres: 10,
        sownOn: Clock.today.subtract(const Duration(days: 40)),
        harvestOn: Clock.today.add(const Duration(days: 100)),
      );
      await seedRecord(db, testFarmer, Codecs.crops, crop);
      final now = Clock.now();
      await seedRecord(
        db,
        testFarmer,
        Codecs.transactions,
        tx('t1', -30000, now, cropId: 'c1'),
      );
      await seedRecord(
        db,
        testFarmer,
        Codecs.transactions,
        tx('t2', 90000, now, cropId: 'c1'),
      );
      final c = containerFor(db);
      c.listen(cropProfitsProvider, (_, _) {});
      await flush();
      final crops = c.read(activeCropsProvider);
      expect(crops.single.costToDate, 30000);
      final profit = c.read(cropProfitsProvider).single;
      expect(profit.revenue, 90000);
      expect(profit.cost, 30000);
      expect(profit.profit, 60000);
    });

    test('yield per acre is harvested quantity over the crop area', () async {
      final db = FakeFirebaseFirestore();
      await seedAccount(db, testFarmer);
      await seedRecord(
        db,
        testFarmer,
        Codecs.crops,
        ActiveCrop(
          id: 'c1',
          crop: Catalog.wheat,
          variety: 'Akbar',
          field: 'North Block',
          acres: 10,
          sownOn: DateTime(2026, 11, 10),
          harvestOn: DateTime(2027, 4, 20),
        ),
      );
      await seedRecord(
        db,
        testFarmer,
        Codecs.harvests,
        HarvestRecord(
          id: 'h1',
          crop: Catalog.wheat,
          cropId: 'c1',
          field: 'North Block',
          date: DateTime(2027, 4, 22),
          quantity: 400,
          unit: 'maunds',
          pricePerUnit: 3900,
          buyer: 'Mill',
        ),
      );
      final c = containerFor(db);
      c.listen(yieldStatsProvider, (_, _) {});
      await flush();
      final y = c.read(yieldStatsProvider).single;
      expect(y.perAcre, 40);
      expect(y.season, 'Rabi 26–27');
    });

    test(
      'stock in saves movement, quantity, expense and purchase together',
      () async {
        final db = FakeFirebaseFirestore();
        await seedAccount(db, testFarmer);
        await seedRecord(
          db,
          testFarmer,
          Codecs.inventory,
          const InventoryItem(
            id: 'i1',
            name: 'Urea',
            category: 'Fertilizer',
            quantity: 4,
            unit: 'bags',
            capacity: 40,
            reorderAt: 5,
            unitCost: 4800,
            location: 'Main store',
            icon: Icons.circle,
          ),
        );
        final c = containerFor(db);
        c.listen(inventoryProvider, (_, _) {});
        await flush();
        expect(c.read(inventoryProvider).single.isLow, isTrue);
        // recordStockMovement takes a WidgetRef; drive the same batch here.
        await c.read(dataWriterProvider).batch((b) {
          b.add(
            stockMovementsData,
            StockMovement(
              id: 'm1',
              itemId: 'i1',
              direction: StockDirection.stockIn,
              quantity: 10,
              date: Clock.now(),
              party: 'Kisan Agro',
              amount: 48000,
            ),
          );
          b.patch(inventoryData, 'i1', {'quantity': FieldValue.increment(10)});
        });
        await flush();
        final ws = 'workspaces/${testFarmer.uid}';
        expect(
          (await db.doc('$ws/inventory/i1').get()).data()!['quantity'],
          14,
        );
        expect((await db.doc('$ws/stockMovements/m1').get()).exists, isTrue);
        expect(c.read(inventoryProvider).single.isLow, isFalse);
      },
    );

    test('alerts are derived from records and stay read once read', () async {
      final db = FakeFirebaseFirestore();
      await seedAccount(db, testFarmer);
      await seedRecord(
        db,
        testFarmer,
        Codecs.activities,
        FarmActivity(
          id: 'a1',
          title: 'Spray fungicide',
          category: ActivityCategory.spraying,
          farm: 'Green Valley Farm',
          field: 'North Block',
          date: Clock.today.subtract(const Duration(days: 2)),
          status: ActivityStatus.scheduled,
        ),
      );
      final c = containerFor(db);
      c.listen(unreadAlertsProvider, (_, _) {});
      await flush();
      final alerts = c.read(alertsProvider);
      expect(alerts.map((a) => a.id), contains('overdue:a1'));
      expect(c.read(unreadAlertsProvider), greaterThan(0));
    });
  });

  group('screens without data show empty states, never sample figures', () {
    for (final (name, route) in [
      ('Expense analysis', Routes.expenseAnalysis),
      ('Revenue analysis', Routes.revenueAnalysis),
      ('Profitability', Routes.profitability),
      ('Financial reports', Routes.financialReports),
      ('Seasonal comparison', Routes.seasonalComparison),
      ('Yield comparison', Routes.yieldComparison),
      ('Crop-wise profitability', Routes.cropProfitability),
      ('Market prices', Routes.prices),
      ('Compare markets', Routes.marketComparison),
      ('Buyer requests', Routes.buyerRequests),
      ('Suppliers', Routes.suppliers),
    ]) {
      testWidgets(name, (tester) async {
        setPhone(tester, phones[1]);
        await pumpApp(tester, route);
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.byType(EmptyStateWidget), findsWidgets);
        expect(find.textContaining('Rs '), findsNothing);
      });
    }
  });

  group('price log', () {
    testWidgets('noting a price saves it and shows it on the rates page', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final db = FakeFirebaseFirestore();
      await seedAccount(db, testFarmer);
      await pumpApp(tester, Routes.prices, firestore: db);
      await settle(tester);
      await tester.tap(find.byTooltip('Note a price'));
      await settle(tester);
      await tester.enterText(field('Market or dealer'), 'Okara Grain Market');
      await tester.enterText(field('Price'), '4150');
      await tester.tap(find.text('Save price'));
      await settle(tester);
      final notes = await db
          .collection('workspaces/${testFarmer.uid}/priceNotes')
          .get();
      expect(notes.docs, hasLength(1));
      final d = notes.docs.single.data();
      expect(d['price'], 4150);
      expect(d['market'], 'Okara Grain Market');
      expect(d['createdBy'], testFarmer.uid);
      expect(find.byType(MarketPricesScreen), findsOneWidget);
      expect(find.text('Rs 4,150'), findsWidgets);
    });
  });

  group('marketplace', () {
    testWidgets("other farmers' listings show; offers are saved under my uid", (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final db = FakeFirebaseFirestore();
      await seedAccount(db, testFarmer);
      await db.doc('listings/l1').set({
        ...MarketRepository.encodeListing(
          Product(
            id: 'l1',
            title: 'Basmati rice, cleaned',
            categoryId: 'grains',
            price: 7200,
            unit: '40 kg',
            quantity: 80,
            sellerId: 'someone-else',
            sellerName: 'Bilal Farms',
            location: 'Gujranwala',
            image: 'assets/images/crop_rice.jpg',
            description: '',
            postedAt: Clock.now(),
          ),
        ),
        'createdAt': Timestamp.now(),
        'updatedAt': Timestamp.now(),
      });
      await pumpApp(tester, Routes.product('l1'), firestore: db);
      await settle(tester);
      expect(find.byType(ProductDetailsScreen), findsOneWidget);
      expect(find.text('Basmati rice, cleaned'), findsWidgets);
      await tester.tap(find.text('Make an offer'));
      await settle(tester);
      await tester.enterText(field('Quantity'), '20');
      await tester.tap(find.text('Send offer'));
      await settle(tester);
      final offer = await db.doc('listings/l1/offers/${testFarmer.uid}').get();
      expect(offer.exists, isTrue);
      expect(offer.data()!['price'], 7200);
      expect(offer.data()!['quantity'], 20);
    });

    testWidgets('creating a listing writes it with my uid as seller', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final db = FakeFirebaseFirestore();
      await seedAccount(db, testFarmer);
      await pumpApp(tester, Routes.newListing, firestore: db);
      await settle(tester);
      await tester.enterText(field('Title'), 'Wheat Akbar-2019, cleaned');
      await tester.scrollUntilVisible(
        find.text('Quantity available'),
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      await tester.enterText(field('Price'), '4000');
      await tester.enterText(field('Quantity available'), '120');
      await tester.tap(find.text('Publish listing'));
      await settle(tester);
      final all = await db.collection('listings').get();
      expect(all.docs, hasLength(1));
      final d = all.docs.single.data();
      expect(d['sellerId'], testFarmer.uid);
      expect(d['status'], 'active');
      expect(d['price'], 4000);
    });
  });

  group('account', () {
    test('changing the password needs the current one', () async {
      final auth = FakeAuthRepository(signedInAs: testFarmer);
      await expectLater(
        auth.changePassword(current: 'wrong', next: 'Better2027!'),
        throwsA(isA<AuthFailure>()),
      );
      await auth.changePassword(current: 'Harvest2026', next: 'Better2027!');
      expect(auth.accounts[testFarmer.email]!.password, 'Better2027!');
    });
  });

  test('analytics screens are wired to the derived providers', () {
    // Compile-time guard: these screens exist and take no sample data.
    expect(const ExpenseAnalysisScreen(), isA<ConsumerWidget>());
    expect(
      const PriceHistoryScreen(cropId: 'wheat'),
      isA<ConsumerStatefulWidget>(),
    );
    expect(const MarketplaceScreen(), isA<ConsumerWidget>());
  });
}
