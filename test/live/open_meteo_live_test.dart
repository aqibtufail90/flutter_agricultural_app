// Calls the real Open-Meteo service through the app's client. Skipped
// unless LIVE_WEATHER=1, so normal test runs never need the network:
//   LIVE_WEATHER=1 flutter test test/live/open_meteo_live_test.dart
import 'dart:io';

import 'package:flutter_agricultural_app/data/models/weather_models.dart';
import 'package:flutter_agricultural_app/data/weather/open_meteo_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final skip = Platform.environment['LIVE_WEATHER'] != '1'
      ? 'Set LIVE_WEATHER=1 to call the real weather service'
      : null;
  const place = WeatherPlace(
    lat: 30.6682,
    lng: 73.1114,
    label: 'Sahiwal',
    source: WeatherPlaceSource.device,
  );

  test('forecast at real coordinates', () async {
    final r = await OpenMeteoClient().forecast(place);
    expect(r.daily, hasLength(7));
    expect(r.hourly, isNotEmpty);
    expect(r.current.temperature, inInclusiveRange(-60, 60));
    expect(r.today!.sunrise, isNotNull);
    // ignore: avoid_print
    print(
      'Now ${r.current.temperature}° (feels ${r.current.feelsLike}°), '
      '${r.current.condition}, humidity ${r.current.humidity}%, wind '
      '${r.current.windKmh} km/h, sunrise ${r.today!.sunrise}, '
      'sunset ${r.today!.sunset}, tz ${r.timezone}',
    );
  }, skip: skip);

  test('monthly rainfall from the archive', () async {
    final now = DateTime.now();
    final months = await OpenMeteoClient().monthlyRainfall(
      place,
      from: DateTime(now.year, now.month - 5),
    );
    expect(months, hasLength(6));
    // ignore: avoid_print
    print([
      for (final m in months) '${m.month.month}: ${m.mm.toStringAsFixed(1)}',
    ]);
  }, skip: skip);
}
