import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_app.dart';

/// Every screen in the app, with real ids so detail pages render content.
const allRoutes = <String>[
  // Entry & setup
  '/onboarding',
  '/welcome',
  '/sign-up',
  '/sign-in',
  '/sign-in?email=aqib.hussain@example.com',
  '/forgot-password',
  '/forgot-password?email=aqib.hussain@example.com',
  '/verify-email',
  '/setup/profile',
  '/setup/farm-size',
  '/setup/farm',
  '/setup/crops',
  '/setup/preferences',
  '/setup/complete',
  // Tabs
  '/home',
  '/farms',
  '/activities',
  '/reports',
  '/profile',
  // Finance
  '/home/finance',
  '/home/finance/expenses',
  '/home/finance/income',
  '/home/finance/transactions',
  '/home/finance/transactions?category=Fertilizer',
  '/home/finance/transactions/t1',
  '/home/finance/transactions/t2',
  '/home/finance/categories',
  // Inventory
  '/home/inventory',
  '/home/inventory/items',
  '/home/inventory/items/inv-urea',
  '/home/inventory/purchases',
  '/home/inventory/suppliers',
  '/home/inventory/suppliers/s-agri',
  '/home/inventory/low-stock',
  // Workforce
  '/home/workforce',
  '/home/workforce/workers',
  '/home/workforce/workers/w1',
  '/home/workforce/attendance',
  '/home/workforce/payments',
  '/home/workforce/tasks',
  // Equipment
  '/home/equipment',
  '/home/equipment/list',
  '/home/equipment/unit/e1',
  '/home/equipment/unit/e3',
  '/home/equipment/maintenance',
  '/home/equipment/schedule',
  // Weather & irrigation
  '/home/weather',
  '/home/weather/day/0',
  '/home/weather/day/3',
  '/home/irrigation',
  '/home/irrigation/schedule',
  '/home/irrigation/history',
  // Marketplace
  '/home/market',
  '/home/market/products',
  '/home/market/products?category=fruits',
  '/home/market/products/pr-1',
  '/home/market/products/pr-7',
  '/home/market/sellers/sl-1',
  '/home/market/requests',
  '/home/market/listings',
  '/home/market/categories',
  // Market prices
  '/home/prices',
  '/home/prices/crop/wheat',
  '/home/prices/crop/potato/history',
  '/home/prices/compare',
  '/home/prices/saved',
  // Farms & fields
  '/farms/green-valley',
  '/farms/riverside',
  '/farms/green-valley/map',
  '/farms/green-valley/fields',
  '/farms/green-valley/fields/f1',
  '/farms/green-valley/fields/f6',
  '/farms/green-valley/fields/f1/history',
  // Crops
  '/farms/crops',
  '/farms/crops/all',
  '/farms/crops/harvests',
  '/farms/crops/c-wheat',
  '/farms/crops/c-kinnow',
  '/farms/crops/c-wheat/timeline',
  '/farms/crops/c-cane/stages',
  '/farms/crops/c-wheat/activities',
  '/farms/crops/c-maize/performance',
  // Activities
  '/activities/all',
  '/activities/upcoming',
  '/activities/completed',
  '/activities/calendar',
  '/activities/a1',
  '/activities/a9',
  // Reports
  '/reports/crops',
  '/reports/expenses',
  '/reports/revenue',
  '/reports/yield',
  '/reports/seasons',
  '/reports/profitability',
  '/reports/profitability/crops',
  '/reports/financial',
  // Profile & settings
  '/profile/account',
  '/profile/members',
  '/profile/plans',
  '/profile/notifications',
  '/profile/language',
  '/profile/units',
  '/profile/security',
  '/profile/help',
  '/profile/about',
  // Full-screen flows
  '/edit-profile',
  '/notifications',
  '/farm/new',
  '/farm/green-valley/edit',
  '/farm/green-valley/field/new',
  '/farm/green-valley/field/f1/edit',
  '/activity/a1/edit',
  '/inventory/new',
  '/inventory/inv-urea/stock/in',
  '/inventory/inv-urea/stock/out',
  '/workers/new',
  '/equipment/new',
  '/listing/new',
  '/members/invite',
];

/// Scrolls every visible scroll view end to end so lazily built content is
/// laid out, then returns any exception the framework reported.
Future<void> scrollThrough(WidgetTester tester) async {
  for (var pass = 0; pass < 2; pass++) {
    final states = find
        .byType(Scrollable)
        .evaluate()
        .map((e) => (e as StatefulElement).state as ScrollableState)
        .toList();
    for (final st in states) {
      if (!st.mounted || !st.position.hasContentDimensions) continue;
      final max = st.position.maxScrollExtent;
      if (max <= 0) continue;
      final step = st.position.axis == Axis.vertical ? 500.0 : 300.0;
      for (var y = step; y < max + step; y += step) {
        st.position.jumpTo(y.clamp(0, max));
        await tester.pump(const Duration(milliseconds: 120));
      }
    }
  }
}

/// Registers one layout test per route for [device].
void layoutTestsFor(Phone device) {
  setUpAll(loadAppFonts);
  for (final route in allRoutes) {
    testWidgets('$route lays out cleanly on ${device.name} '
        '(${device.size.width.toInt()}×${device.size.height.toInt()})', (
      tester,
    ) async {
      setPhone(tester, device);
      await pumpApp(tester, route);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: 'on first frame');
      await scrollThrough(tester);
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull, reason: 'while scrolling');
    });
  }
}
