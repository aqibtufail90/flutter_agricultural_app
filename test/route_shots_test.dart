// Renders any set of routes to PNG for visual review.
//
//   (On Git Bash for Windows, prefix MSYS_NO_PATHCONV=1 so /paths survive.)
//   SCREENSHOT_DIR=<folder> SHOT_ROUTES="farms=/farms,farm=/farms/green-valley" \
//   SHOT_DEVICES=standard,compact flutter test test/route_shots_test.dart
//
// SHOT_PAGES sets how many scroll positions to capture per route (default 2).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

void main() {
  final env = Platform.environment;
  final dir = env['SCREENSHOT_DIR'];
  final routes = <String, String>{
    for (final pair in (env['SHOT_ROUTES'] ?? '').split(','))
      if (pair.contains('=')) pair.split('=').first: pair.split('=').last,
  };
  final wanted = (env['SHOT_DEVICES'] ?? 'standard').split(',');
  final pages = int.tryParse(env['SHOT_PAGES'] ?? '') ?? 2;
  final devices = allDevices.where((d) => wanted.contains(d.name));
  if (dir == null || routes.isEmpty) {
    test(
      'route screenshots',
      () {},
      skip: 'Set SCREENSHOT_DIR and SHOT_ROUTES to render screenshots',
    );
    return;
  }
  setUpAll(loadAppFonts);

  for (final device in devices) {
    for (final MapEntry(key: name, value: route) in routes.entries) {
      testWidgets('shot $name ${device.name}', (tester) async {
        setPhone(tester, device);
        if (env.containsKey("SHOT_DEBUG")) printFrameworkErrors();
        debugDisableShadows = false;
        try {
          await precacheAllImages(tester);
          await pumpApp(tester, route);
          await tester.pump(const Duration(seconds: 2));
          await settleImages(tester);
          final scrollable = find.byType(Scrollable);
          for (var page = 0; page < pages; page++) {
            File(
              '$dir/${name}_${device.name}_$page.png',
            ).writeAsBytesSync(await captureScreen(tester, pixelRatio: 1));
            final vertical =
                scrollable
                    .evaluate()
                    .map((e) => (e as StatefulElement).state as ScrollableState)
                    .where(
                      (s) =>
                          s.position.axis == Axis.vertical &&
                          s.position.hasContentDimensions,
                    )
                    .toList()
                  ..sort(
                    (a, b) => b.position.maxScrollExtent.compareTo(
                      a.position.maxScrollExtent,
                    ),
                  );
            if (vertical.isEmpty) break;
            final st = vertical.first;
            if (st.position.pixels >= st.position.maxScrollExtent) break;
            st.position.jumpTo(
              (st.position.pixels + device.size.height * 0.75).clamp(
                0,
                st.position.maxScrollExtent,
              ),
            );
            await tester.pump(const Duration(milliseconds: 600));
            await settleImages(tester, rounds: 2);
          }
          expect(tester.takeException(), isNull);
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}
