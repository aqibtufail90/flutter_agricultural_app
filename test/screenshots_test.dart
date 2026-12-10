// Renders every screen to PNG for visual review.
// Run: SCREENSHOT_DIR=<folder> flutter test test/screenshots_test.dart
// (For any route, see test/route_shots_test.dart.)
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_agricultural_app/core/router/app_router.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

const _routes = {
  'onboarding': Routes.onboarding,
  'welcome': Routes.welcome,
  'signup': Routes.signUp,
  'signin': Routes.signIn,
  'forgot_password': Routes.forgotPassword,
  'verify_email': Routes.verifyEmail,
  'setup_profile': Routes.setupProfile,
  'setup_size': Routes.setupFarmSize,
  'setup_farm': Routes.setupFarm,
  'setup_crops': Routes.setupCrops,
  'setup_prefs': Routes.setupPreferences,
  'setup_done': Routes.setupComplete,
  'home': Routes.home,
  'farms': Routes.farms,
  'activities': Routes.activities,
  'reports': Routes.reports,
  'profile': Routes.profile,
  'edit_profile': Routes.editProfile,
};

void main() {
  final dir = Platform.environment['SCREENSHOT_DIR'];
  final only = Platform.environment['SCREENSHOT_ONLY'];
  setUpAll(loadAppFonts);

  for (final phone in phones) {
    for (final MapEntry(key: name, value: route) in _routes.entries) {
      if (only != null && !only.split(',').contains(name)) continue;
      testWidgets('shot $name ${phone.name}', skip: dir == null, (
        tester,
      ) async {
        setPhone(tester, phone);
        debugDisableShadows = false; // render real soft shadows
        try {
          await precacheAllImages(tester);
          await pumpApp(tester, route);
          await tester.pump(const Duration(seconds: 2));
          await settleImages(tester);
          final scrollable = find.byType(Scrollable);
          for (var page = 0; page < 4; page++) {
            final bytes = await captureScreen(tester, pixelRatio: 1);
            File(
              '$dir/${name}_${phone.name}_$page.png',
            ).writeAsBytesSync(bytes);
            if (scrollable.evaluate().isEmpty) break;
            final st = tester.state<ScrollableState>(scrollable.first);
            if (st.position.axis != Axis.vertical ||
                st.position.pixels >= st.position.maxScrollExtent) {
              break;
            }
            st.position.jumpTo(
              (st.position.pixels + phone.size.height * 0.7).clamp(
                0,
                st.position.maxScrollExtent,
              ),
            );
            await tester.pump(const Duration(milliseconds: 600));
            await settleImages(tester, rounds: 2);
          }
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }

  // Bottom sheets, opened from their real triggers.
  const sheets = {
    'sheet_add_crop': (Routes.home, 'Add Crop'),
    'sheet_add_expense': (Routes.home, 'Add Expense'),
    'sheet_add_income': (Routes.home, 'Add Income'),
    'sheet_add_activity': (Routes.activities, 'Add Activity'),
    'sheet_record_harvest': ('/farms/crops/c-wheat', 'Record harvest'),
    'sheet_irrigation': ('/home/irrigation', 'tooltip:Log irrigation'),
  };
  for (final phone in phones) {
    for (final MapEntry(key: name, value: (route, trigger)) in sheets.entries) {
      if (only != null && !only.split(',').contains(name)) continue;
      testWidgets('shot $name ${phone.name}', skip: dir == null, (
        tester,
      ) async {
        setPhone(tester, phone);
        debugDisableShadows = false;
        try {
          await precacheAllImages(tester);
          await pumpApp(tester, route);
          final target = trigger.startsWith('tooltip:')
              ? find.byTooltip(trigger.substring(8))
              : find.text(trigger);
          if (target.evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              target,
              300,
              scrollable: find.byType(Scrollable).first,
            );
          }
          await tester.ensureVisible(target);
          await tester.pump(const Duration(milliseconds: 400));
          await tester.tap(target);
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          await settleImages(tester, rounds: 2);
          File(
            '$dir/${name}_${phone.name}_0.png',
          ).writeAsBytesSync(await captureScreen(tester, pixelRatio: 1));
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}
