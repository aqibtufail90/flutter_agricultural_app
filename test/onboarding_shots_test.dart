// Renders every onboarding page to PNG for visual review.
// Run: SCREENSHOT_DIR=<folder> flutter test test/onboarding_shots_test.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_agricultural_app/core/router/app_router.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

void main() {
  final dir = Platform.environment['SCREENSHOT_DIR'];
  setUpAll(loadAppFonts);

  for (final phone in [...phones, compactPhone, tablet]) {
    testWidgets('onboarding pages ${phone.name}', skip: dir == null, (
      tester,
    ) async {
      setPhone(tester, phone);
      debugDisableShadows = false;
      try {
        await precacheAllImages(tester);
        await pumpApp(tester, Routes.onboarding);
        for (var page = 0; page < 4; page++) {
          await tester.pump(const Duration(seconds: 2));
          await settleImages(tester);
          File(
            '$dir/onb_${phone.name}_$page.png',
          ).writeAsBytesSync(await captureScreen(tester, pixelRatio: 1));
          if (page < 3) {
            await tester.drag(
              find.byType(PageView),
              Offset(-phone.size.width * 0.8, 0),
            );
            await tester.pump(const Duration(seconds: 1));
          }
        }
        expect(tester.takeException(), isNull);
      } finally {
        debugDisableShadows = true;
      }
    });
  }
}
