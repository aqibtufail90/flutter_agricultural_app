import 'dart:convert';
import 'dart:io';

import 'package:flutter_agricultural_app/data/models/weather_models.dart';
import 'package:flutter_agricultural_app/data/weather/open_meteo_client.dart';

/// Real Open-Meteo responses captured for Sahiwal (test fixtures only; the
/// app itself always downloads live data).
Map<String, dynamic> forecastFixture() =>
    jsonDecode(
          File('test/fixtures/open_meteo_forecast.json').readAsStringSync(),
        )
        as Map<String, dynamic>;

Map<String, dynamic> archiveFixture() =>
    jsonDecode(File('test/fixtures/open_meteo_archive.json').readAsStringSync())
        as Map<String, dynamic>;

/// A weather service that answers from the fixtures, through the same
/// parser as the real client, and counts calls. Set [failure] to make the
/// next calls fail.
class FakeWeatherApi implements WeatherApi {
  FakeWeatherApi({this.failure});

  WeatherFailure? failure;
  int forecastCalls = 0;
  int rainfallCalls = 0;
  final places = <WeatherPlace>[];

  @override
  Future<WeatherReport> forecast(WeatherPlace place) async {
    forecastCalls++;
    places.add(place);
    if (failure != null) throw failure!;
    return OpenMeteoClient.parseForecast(
      forecastFixture(),
      place,
      fetchedAt: DateTime.now(),
    );
  }

  @override
  Future<List<MonthlyRainfall>> monthlyRainfall(
    WeatherPlace place, {
    required DateTime from,
  }) async {
    rainfallCalls++;
    if (failure != null) throw failure!;
    final all = OpenMeteoClient.parseRainfall(
      archiveFixture(),
      today: DateTime.now(),
    );
    return all.length > 6 ? all.sublist(all.length - 6) : all;
  }
}
