import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_agricultural_app/app.dart';
import 'package:flutter_agricultural_app/core/constants/app_images.dart';
import 'package:flutter_agricultural_app/state/auth_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_agricultural_app/data/location/location_service.dart';
import 'package:flutter_agricultural_app/state/account_state.dart';
import 'package:flutter_agricultural_app/state/weather_state.dart';

import 'fake_auth_repository.dart';
import 'fake_backend.dart';
import 'fake_weather.dart';

export 'fake_auth_repository.dart';
export 'fake_backend.dart';
export 'fake_weather.dart';

/// Phone sizes (logical pixels) used for layout checks.
class Phone {
  const Phone(this.name, this.size, {this.top = 28, this.bottom = 16});

  final String name;
  final Size size;
  final double top;
  final double bottom;
}

const phones = [
  Phone('small', Size(360, 640), top: 24, bottom: 0),
  Phone('standard', Size(393, 852)),
  Phone('large', Size(430, 932)),
];

/// 320 px wide: the narrowest phones still in use (iPhone SE 1st gen).
const compactPhone = Phone('compact', Size(320, 568), top: 20, bottom: 0);

/// 375 px wide: iPhone SE 2nd/3rd gen, iPhone 8.
const midPhone = Phone('mid', Size(375, 667), top: 20, bottom: 0);

/// Portrait tablet: bottom navigation, wider content.
const tablet = Phone('tablet', Size(820, 1180), top: 24, bottom: 20);

/// Large tablet: navigation rail.
const wideTablet = Phone('wide', Size(1024, 1366), top: 24, bottom: 20);

/// Every device class the layouts are checked against.
final allDevices = [
  compactPhone,
  phones[0],
  midPhone,
  ...phones.skip(1),
  tablet,
  wideTablet,
];

bool _fontsLoaded = false;

/// Loads Manrope and the Phosphor icon fonts so text and icons render for real.
Future<void> loadAppFonts() async {
  if (_fontsLoaded) return;
  final manrope = FontLoader('Manrope');
  for (final w in [400, 500, 600, 700, 800]) {
    manrope.addFont(rootBundle.load('assets/fonts/Manrope-$w.ttf'));
  }
  await manrope.load();
  for (final (family, file) in const [
    ('PhosphorRegular', 'Phosphor.ttf'),
    ('PhosphorBold', 'Phosphor-Bold.ttf'),
    ('PhosphorFill', 'Phosphor-Fill.ttf'),
  ]) {
    final loader = FontLoader(family)
      ..addFont(rootBundle.load('assets/fonts/$file'));
    await loader.load();
  }
  _fontsLoaded = true;
}

void setPhone(WidgetTester tester, Phone phone, {double dpr = 2}) {
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = phone.size * dpr;
  tester.view.padding = FakeViewPadding(
    top: phone.top * dpr,
    bottom: phone.bottom * dpr,
  );
  tester.view.viewPadding = FakeViewPadding(
    top: phone.top * dpr,
    bottom: phone.bottom * dpr,
  );
  addTearDown(tester.view.reset);
}

/// Prints each framework error with the widget that caused it, then
/// forwards it so the test still fails. Use while diagnosing layouts.
void printFrameworkErrors() {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    final info = details.informationCollector?.call().take(4).join('\n');
    debugPrint('FRAMEWORK ERROR: ${details.exceptionAsString()}\n$info');
    previous?.call(details);
  };
  addTearDown(() => FlutterError.onError = previous);
}

final screenshotKey = GlobalKey();

/// Pumps the app at [location]. Authentication runs against [auth], or a
/// [FakeAuthRepository] whose session suits the location (signed out on the
/// public screens, signed in elsewhere).
///
/// Data comes from [firestore], or an in-memory Firestore in which
/// [testFarmer] has finished setup and owns the fixture farms, except on
/// the setup screens, where the account is still new.
Future<void> pumpApp(
  WidgetTester tester,
  String location, {
  FakeAuthRepository? auth,
  FakeFirebaseFirestore? firestore,
  LocationService? locationService,
  WeatherApi? weather,
  List<Override> overrides = const [],
}) async {
  var db = firestore;
  if (db == null) {
    db = FakeFirebaseFirestore();
    if (!Uri.parse(location).path.startsWith('/setup/')) {
      await seedAccount(db, testFarmer);
    }
  }
  await tester.pumpWidget(
    RepaintBoundary(
      key: screenshotKey,
      child: ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            auth ?? FakeAuthRepository.forLocation(location),
          ),
          firestoreProvider.overrideWithValue(db),
          locationServiceProvider.overrideWithValue(
            locationService ?? FakeLocationService(),
          ),
          weatherApiProvider.overrideWithValue(weather ?? FakeWeatherApi()),
          ...overrides,
        ],
        child: GrowLedgerApp(initialLocation: location),
      ),
    ),
  );
  await settleImages(tester);
}

/// Lets real image decoding run, then advances animations.
Future<void> settleImages(WidgetTester tester, {int rounds = 3}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump(const Duration(milliseconds: 500));
  }
}

/// Decodes every photo up front so first frames show real imagery.
Future<void> precacheAllImages(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  final context = tester.element(find.byType(SizedBox));
  await tester.runAsync(() async {
    for (final a in AppImages.all) {
      await precacheImage(AssetImage(a), context);
    }
  });
}

Future<List<int>> captureScreen(
  WidgetTester tester, {
  double pixelRatio = 2,
}) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(screenshotKey),
  );
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  });
  return bytes!;
}
