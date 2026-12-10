// Weather: the Open-Meteo client, parsing, caching, and the dashboard and
// weather screens in every state (no location, loading, failure, data).
import 'dart:convert';

import 'package:flutter/widgets.dart' show Scrollable;

import 'package:flutter_agricultural_app/core/router/routes.dart';
import 'package:flutter_agricultural_app/core/widgets/cards/weather_card.dart';
import 'package:flutter_agricultural_app/data/firestore/profile_repository.dart';
import 'package:flutter_agricultural_app/data/models/models.dart';
import 'package:flutter_agricultural_app/data/weather/open_meteo_client.dart';
import 'package:flutter_agricultural_app/features/weather/weather_screens.dart';
import 'package:flutter_agricultural_app/state/location_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'auth_test.dart' show settle, tapText;
import 'support/test_app.dart';

const sahiwal = WeatherPlace(
  lat: 30.6682,
  lng: 73.1114,
  label: 'Sahiwal, Punjab',
  source: WeatherPlaceSource.device,
);

void main() {
  setUpAll(loadAppFonts);

  group('Open-Meteo parsing', () {
    test('reads current conditions, 24 hours and 7 days', () {
      final json = forecastFixture();
      final r = OpenMeteoClient.parseForecast(
        json,
        sahiwal,
        fetchedAt: DateTime(2026, 12, 8, 9),
      );
      final c = json['current'] as Map;
      expect(r.current.temperature, c['temperature_2m']);
      expect(r.current.feelsLike, c['apparent_temperature']);
      expect(r.current.humidity, c['relative_humidity_2m']);
      expect(r.current.windKmh, c['wind_speed_10m']);
      expect(r.current.isDay, c['is_day'] == 1);
      expect(r.hourly, hasLength(24));
      expect(r.daily, hasLength(7));
      final d = json['daily'] as Map;
      expect(r.daily.first.high, (d['temperature_2m_max'] as List).first);
      expect(r.daily.first.sunrise, DateTime.parse(d['sunrise'][0]));
      expect(r.timezone, json['timezone']);
    });

    test('a response without forecast days is refused', () {
      final json = forecastFixture()..['daily'] = {'time': []};
      expect(
        () => OpenMeteoClient.parseForecast(
          json,
          sahiwal,
          fetchedAt: DateTime.now(),
        ),
        throwsA(same(WeatherFailure.badResponse)),
      );
    });

    test('archive rain is added up by month; this month is marked partial', () {
      final months = OpenMeteoClient.parseRainfall(
        archiveFixture(),
        today: DateTime(2026, 12, 8),
      );
      expect(months.first.month, DateTime(2026, 7));
      expect(months.last.month, DateTime(2026, 12));
      expect(months.last.complete, isFalse);
      expect(months.first.complete, isTrue);
      final daily = archiveFixture()['daily'] as Map;
      final julySum = [
        for (var i = 0; i < (daily['time'] as List).length; i++)
          if ((daily['time'][i] as String).startsWith('2026-07'))
            (daily['precipitation_sum'][i] as num?) ?? 0,
      ].fold<num>(0, (a, b) => a + b);
      expect(months.first.mm, closeTo(julySum, 0.001));
    });

    test('WMO codes have words and icons for day and night', () {
      expect(describeWeatherCode(0).label, 'Clear sky');
      expect(describeWeatherCode(0, isDay: false).label, 'Clear night');
      expect(describeWeatherCode(63).label, 'Rain');
      expect(describeWeatherCode(95).label, 'Thunderstorm');
      expect(describeWeatherCode(1234).label, 'Unknown');
    });

    test('advice follows from the numbers', () {
      DailyForecast day({
        double high = 22,
        double low = 10,
        int? rain = 0,
        double mm = 0,
        double wind = 8,
      }) => DailyForecast(
        date: DateTime(2026, 12, 8),
        high: high,
        low: low,
        code: 0,
        rainChance: rain,
        rainMm: mm,
        windKmh: wind,
        humidity: 50,
        uv: 3,
        sunrise: null,
        sunset: null,
      );
      expect(day(rain: 80, mm: 6).advisory, startsWith('Rain likely (6.0 mm)'));
      expect(day(low: 1).advisory, startsWith('Frost risk'));
      expect(day(high: 43).advisory, startsWith('Very hot'));
      expect(day(wind: 30).advisory, startsWith('Strong wind'));
      expect(day().advisory, startsWith('Calm and dry'));
      expect(day().sprayWindow, isTrue);
      expect(day(wind: 18).advisory, 'No weather risks for field work.');
    });
  });

  group('Open-Meteo client', () {
    test('asks for the place\'s coordinates, without any key', () async {
      late Uri asked;
      final client = OpenMeteoClient(
        client: MockClient((req) async {
          asked = req.url;
          return http.Response.bytes(
            utf8.encode(jsonEncode(forecastFixture())),
            200,
          );
        }),
      );
      final r = await client.forecast(sahiwal);
      expect(asked.host, 'api.open-meteo.com');
      expect(asked.queryParameters['latitude'], '30.67');
      expect(asked.queryParameters['longitude'], '73.11');
      expect(asked.queryParameters['timezone'], 'auto');
      expect(asked.queryParameters.keys, isNot(contains('apikey')));
      expect(r.place, sahiwal);
    });

    test('the archive is never asked for days it doesn\'t have yet', () async {
      late Uri asked;
      final client = OpenMeteoClient(
        client: MockClient((req) async {
          asked = req.url;
          return http.Response(jsonEncode(archiveFixture()), 200);
        }),
      );
      await client.monthlyRainfall(sahiwal, from: DateTime(2026, 7));
      final end = DateTime.parse(asked.queryParameters['end_date']!);
      expect(
        end.isBefore(DateTime.now().subtract(const Duration(days: 1))),
        isTrue,
      );
      expect(asked.queryParameters['start_date'], '2026-07-01');
    });

    for (final (status, expected) in [
      (429, WeatherFailure.rateLimited),
      (500, WeatherFailure.server),
      (503, WeatherFailure.server),
      (400, WeatherFailure.badResponse),
    ]) {
      test('HTTP $status is reported as ${expected.kind.name}', () async {
        final client = OpenMeteoClient(
          client: MockClient((_) async => http.Response('{}', status)),
        );
        await expectLater(client.forecast(sahiwal), throwsA(same(expected)));
      });
    }

    test('no connection and garbage are explained', () async {
      final offline = OpenMeteoClient(
        client: MockClient((_) async => throw http.ClientException('down')),
      );
      await expectLater(
        offline.forecast(sahiwal),
        throwsA(same(WeatherFailure.offline)),
      );
      final garbage = OpenMeteoClient(
        client: MockClient((_) async => http.Response('<html>', 200)),
      );
      await expectLater(
        garbage.forecast(sahiwal),
        throwsA(same(WeatherFailure.badResponse)),
      );
    });
  });

  group('Dashboard weather', () {
    testWidgets('detected location → live forecast, downloaded once', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final api = FakeWeatherApi();
      await pumpApp(tester, Routes.home, weather: api);
      await settle(tester);

      final card = tester.widget<WeatherCard>(find.byType(WeatherCard));
      expect(card.placeLabel, 'Sahiwal, Punjab');
      final temp = (forecastFixture()['current'] as Map)['temperature_2m'];
      expect(find.text('${(temp as num).round()}°'), findsWidgets);
      expect(find.textContaining('Updated'), findsWidgets);
      expect(api.forecastCalls, 1);
      expect(api.places.single.source, WeatherPlaceSource.device);

      // Opening the weather screen reuses the same download.
      await tester.tap(find.byType(WeatherCard));
      await settle(tester);
      expect(find.byType(WeatherScreen), findsOneWidget);
      expect(find.text('7-day forecast'), findsOneWidget);
      expect(find.text('Next 24 hours'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(OpenMeteoClient.attribution),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(OpenMeteoClient.attribution), findsOneWidget);
      expect(api.forecastCalls, 1);
      expect(api.rainfallCalls, 1);
    });

    testWidgets('no location yet: asks for it, then shows the weather', (
      tester,
    ) async {
      setPhone(tester, compactPhone);
      final location = FakeLocationService(
        access: LocationAccess.denied,
        afterRequest: LocationAccess.granted,
      );
      final api = FakeWeatherApi();
      await pumpApp(
        tester,
        Routes.home,
        locationService: location,
        weather: api,
      );
      await settle(tester);

      expect(find.text('See your local weather'), findsOneWidget);
      expect(api.forecastCalls, 0, reason: 'no place, no request');
      expect(location.prompts, 0, reason: 'reopening never prompts by itself');
      await tapText(tester, 'Allow location');
      await settle(tester);
      expect(location.prompts, 1);
      expect(find.byType(WeatherCard), findsOneWidget);
      expect(api.forecastCalls, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('blocked location offers the settings', (tester) async {
      setPhone(tester, phones[1]);
      final location = FakeLocationService(
        access: LocationAccess.deniedForever,
      );
      await pumpApp(tester, Routes.home, locationService: location);
      await settle(tester);
      expect(find.text('Location is blocked'), findsOneWidget);
      await tapText(tester, 'Open settings');
      await settle(tester);
      expect(location.settingsOpened, 1);
    });

    testWidgets('a saved location is reused without asking', (tester) async {
      setPhone(tester, phones[1]);
      final db = FakeFirebaseFirestore();
      await seedAccount(db, testFarmer);
      await db.doc('users/${testFarmer.uid}').update({
        'lastLocation': ProfileRepository.encodeLocation(
          SavedLocation(
            lat: 31.5204,
            lng: 74.3587,
            label: 'Lahore, Punjab',
            updatedAt: DateTime(2026, 12, 7),
          ),
        ),
      });
      final location = FakeLocationService(access: LocationAccess.denied);
      final api = FakeWeatherApi();
      await pumpApp(
        tester,
        Routes.home,
        firestore: db,
        locationService: location,
        weather: api,
      );
      await settle(tester);
      final card = tester.widget<WeatherCard>(find.byType(WeatherCard));
      expect(card.placeLabel, 'Lahore, Punjab');
      expect(api.places.single.source, WeatherPlaceSource.saved);
      expect(location.prompts, 0);
    });

    testWidgets('a failed download says so, and Try again recovers', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      final api = FakeWeatherApi(failure: WeatherFailure.offline);
      await pumpApp(tester, Routes.home, weather: api);
      await settle(tester);
      expect(find.text('Weather unavailable'), findsOneWidget);
      expect(find.text(WeatherFailure.offline.message), findsOneWidget);
      expect(find.byType(WeatherCard), findsNothing);

      api.failure = null;
      await tapText(tester, 'Try again');
      await settle(tester);
      expect(find.byType(WeatherCard), findsOneWidget);
      expect(api.forecastCalls, 2);
    });

    testWidgets('the forecast day pages page through real days', (
      tester,
    ) async {
      setPhone(tester, phones[1]);
      await pumpApp(tester, Routes.weatherDay(1));
      await settle(tester);
      final day = OpenMeteoClient.parseForecast(
        forecastFixture(),
        sahiwal,
        fetchedAt: DateTime.now(),
      ).daily[1];
      expect(find.text(day.condition), findsWidgets);
      expect(find.text('${day.high.round()}°'), findsOneWidget);
      expect(find.text(day.advisory), findsOneWidget);
    });
  });
}
