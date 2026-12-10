// Regression tests for the production-readiness audit (Dec 2026): controls
// that did nothing, and charts that broke on sparse data.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_agricultural_app/core/icons/phosphor_icons.dart';
import 'package:flutter_agricultural_app/core/router/routes.dart';
import 'package:flutter_agricultural_app/data/firestore/codecs.dart';
import 'package:flutter_agricultural_app/data/models/models.dart';
import 'package:flutter_agricultural_app/features/reports/reports_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(milliseconds: 400));
}

/// Collects what the app puts on the clipboard.
List<String> _captureClipboard() {
  final copied = <String>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      copied.add((call.arguments as Map)['text'] as String);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return copied;
}

Future<FakeFirebaseFirestore> _withExpenseOnly() async {
  final db = FakeFirebaseFirestore();
  await seedAccount(db, testFarmer);
  await seedRecord(
    db,
    testFarmer,
    Codecs.transactions,
    Transaction(
      id: 't1',
      title: 'Urea, 10 bags',
      category: 'Fertilizer',
      amount: -48000,
      date: Clock.today,
      icon: PhosphorIconsRegular.flask,
    ),
  );
  return db;
}

void main() {
  testWidgets('a season with costs but no sales shows no revenue bar', (
    tester,
  ) async {
    await pumpApp(tester, Routes.reports, firestore: await _withExpenseOnly());
    await _settle(tester);
    expect(find.byType(ReportsScreen), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Seasonal comparison'),
      300,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await _settle(tester);
    expect(tester.takeException(), isNull);
    // Bars are revenue, expenses, profit per season. With no sales the
    // revenue bar used to be 0/0 (NaN), which clamps to a full-height bar.
    final fractions = [
      for (final w in tester.widgetList(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == '_VBar'),
      ))
        (w as dynamic).fraction as double,
    ];
    expect(fractions, hasLength(3));
    expect(fractions.every((f) => f.isFinite), isTrue);
    expect(fractions[0], 0); // no revenue
    expect(fractions[1], 1); // the largest bar: expenses
  });

  testWidgets('report export copies the period\'s transactions as CSV', (
    tester,
  ) async {
    final copied = _captureClipboard();
    await pumpApp(tester, Routes.reports, firestore: await _withExpenseOnly());
    await _settle(tester);
    await tester.tap(find.byTooltip('Export report').first);
    await _settle(tester);
    expect(find.textContaining('will be available'), findsNothing);
    await tester.tap(find.text('Transactions (CSV)'));
    await _settle(tester);
    expect(copied, hasLength(1));
    expect(copied.single, startsWith('Date,Type,Category'));
    expect(copied.single, contains('Urea'));
  });

  testWidgets('"Export all farm records" copies real records', (tester) async {
    final copied = _captureClipboard();
    await pumpApp(
      tester,
      Routes.accountSettings,
      firestore: await _withExpenseOnly(),
    );
    await _settle(tester);
    final tile = find.text('Export all farm records');
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.drag(tile, const Offset(0, -200));
    await _settle(tester);
    await tester.tap(tile);
    await _settle(tester);
    // The old control only claimed an email would follow.
    expect(find.textContaining('email you a link'), findsNothing);
    expect(find.text('Export your records'), findsOneWidget);

    await tester.tap(find.text('Income & expenses'));
    await _settle(tester);
    expect(copied.single, contains('Urea, 10 bags'));

    await tester.tap(find.text('Farms & fields'));
    await _settle(tester);
    expect(copied.last, contains(testFarms.first.name));
  });

  testWidgets('settings no longer offer choices that change nothing', (
    tester,
  ) async {
    await pumpApp(tester, Routes.units);
    await _settle(tester);
    for (final option in ['Hectares', 'USD (\$)', 'Fahrenheit (°F)']) {
      expect(find.text(option), findsNothing);
    }
    expect(find.text('Acres (1 acre = 8 kanal)'), findsOneWidget);

    await pumpApp(tester, Routes.notificationSettings);
    await _settle(tester);
    expect(find.text('Daily reminder'), findsNothing);
  });

  testWidgets('farm setup doesn\'t offer SMS or WhatsApp delivery', (
    tester,
  ) async {
    await pumpApp(
      tester,
      Routes.setupPreferences,
      auth: FakeAuthRepository(signedInAs: testFarmer),
      firestore: FakeFirebaseFirestore(),
    );
    await _settle(tester);
    expect(find.text('Notify me via'), findsNothing);
    expect(find.text('WhatsApp'), findsNothing);
    expect(find.text('Daily reminder time'), findsNothing);
  });

  testWidgets('an unknown screen offers a way home', (tester) async {
    await pumpApp(tester, '/no-such-screen');
    await _settle(tester);
    expect(find.text('Page not found'), findsOneWidget);
    await tester.tap(find.text('Go to home'));
    await _settle(tester);
    expect(find.text('Page not found'), findsNothing);
  });
}
