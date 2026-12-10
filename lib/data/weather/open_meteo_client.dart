import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/weather_models.dart';

enum WeatherErrorKind { offline, rateLimited, server, badResponse }

/// Why weather couldn't be loaded, in words the UI can show.
class WeatherFailure implements Exception {
  const WeatherFailure(this.kind, this.message);

  final WeatherErrorKind kind;
  final String message;

  static const offline = WeatherFailure(
    WeatherErrorKind.offline,
    'Couldn\'t reach the weather service. Check your connection and try again.',
  );
  static const rateLimited = WeatherFailure(
    WeatherErrorKind.rateLimited,
    'The weather service is busy. Please try again in a few minutes.',
  );
  static const server = WeatherFailure(
    WeatherErrorKind.server,
    'The weather service isn\'t answering right now. Please try again later.',
  );
  static const badResponse = WeatherFailure(
    WeatherErrorKind.badResponse,
    'The weather service sent something unexpected. Please try again later.',
  );

  @override
  String toString() => 'WeatherFailure($kind): $message';
}

/// Where weather comes from. Overridden in tests.
abstract interface class WeatherApi {
  /// Current conditions, the next 24 hours and 7 days at [place].
  Future<WeatherReport> forecast(WeatherPlace place);

  /// Rain per calendar month at [place], from [from] up to today.
  Future<List<MonthlyRainfall>> monthlyRainfall(
    WeatherPlace place, {
    required DateTime from,
  });
}

/// The Open-Meteo API (https://open-meteo.com): free for non-commercial use
/// without a key, fewer than 10,000 calls a day; data under CC BY 4.0, so
/// the app credits it wherever weather is shown.
class OpenMeteoClient implements WeatherApi {
  OpenMeteoClient({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;

  static const attribution = 'Weather data by Open-Meteo.com (CC BY 4.0)';
  static const _timeout = Duration(seconds: 15);

  @override
  Future<WeatherReport> forecast(WeatherPlace place) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': _coord(place.lat),
      'longitude': _coord(place.lng),
      'current': const [
        'temperature_2m',
        'apparent_temperature',
        'relative_humidity_2m',
        'weather_code',
        'wind_speed_10m',
        'precipitation',
        'is_day',
      ].join(','),
      'hourly': const [
        'temperature_2m',
        'weather_code',
        'precipitation_probability',
        'is_day',
      ].join(','),
      'daily': const [
        'weather_code',
        'temperature_2m_max',
        'temperature_2m_min',
        'precipitation_sum',
        'precipitation_probability_max',
        'wind_speed_10m_max',
        'relative_humidity_2m_mean',
        'uv_index_max',
        'sunrise',
        'sunset',
      ].join(','),
      'timezone': 'auto',
      'forecast_days': '7',
      'forecast_hours': '24',
      'wind_speed_unit': 'kmh',
    });
    return parseForecast(await _get(uri), place, fetchedAt: DateTime.now());
  }

  @override
  Future<List<MonthlyRainfall>> monthlyRainfall(
    WeatherPlace place, {
    required DateTime from,
  }) async {
    final today = DateTime.now();
    String day(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';
    final uri = Uri.https('archive-api.open-meteo.com', '/v1/archive', {
      'latitude': _coord(place.lat),
      'longitude': _coord(place.lng),
      'start_date': day(DateTime(from.year, from.month)),
      // The archive ends yesterday (UTC); two days back is always accepted.
      'end_date': day(today.subtract(const Duration(days: 2))),
      'daily': 'precipitation_sum',
      'timezone': 'auto',
    });
    return parseRainfall(await _get(uri), today: today);
  }

  Future<Map<String, dynamic>> _get(Uri uri) async {
    final http.Response res;
    try {
      res = await _http.get(uri).timeout(_timeout);
    } on TimeoutException {
      throw WeatherFailure.offline;
    } catch (_) {
      throw WeatherFailure.offline;
    }
    if (res.statusCode == 429) throw WeatherFailure.rateLimited;
    if (res.statusCode >= 500) throw WeatherFailure.server;
    if (res.statusCode != 200) throw WeatherFailure.badResponse;
    try {
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      if (body is! Map<String, dynamic> || body['error'] == true) {
        throw WeatherFailure.badResponse;
      }
      return body;
    } on FormatException {
      throw WeatherFailure.badResponse;
    }
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// Coordinates are sent to Open-Meteo rounded to about 1 km: as precise
  /// as its forecast grid, without revealing exactly where someone lives
  /// or farms.
  static String _coord(double v) => v.toStringAsFixed(2);

  // -------------------------------------------------------------- parsing

  /// Turns an Open-Meteo forecast response into a [WeatherReport].
  /// Throws [WeatherFailure.badResponse] if required parts are missing.
  static WeatherReport parseForecast(
    Map<String, dynamic> j,
    WeatherPlace place, {
    required DateTime fetchedAt,
  }) {
    try {
      final c = j['current'] as Map<String, dynamic>;
      final current = CurrentWeather(
        time: DateTime.parse(c['time'] as String),
        temperature: _num(c['temperature_2m'])!,
        feelsLike:
            _num(c['apparent_temperature']) ?? _num(c['temperature_2m'])!,
        code: (_num(c['weather_code']) ?? 0).round(),
        isDay: c['is_day'] != 0,
        humidity: (_num(c['relative_humidity_2m']) ?? 0).round(),
        windKmh: _num(c['wind_speed_10m']) ?? 0,
        precipitationMm: _num(c['precipitation']) ?? 0,
      );

      final h = j['hourly'] as Map<String, dynamic>;
      final hTimes = h['time'] as List;
      final hourly = <HourlyForecast>[
        for (var i = 0; i < hTimes.length; i++)
          if (_at(h['temperature_2m'], i) != null)
            HourlyForecast(
              time: DateTime.parse(hTimes[i] as String),
              temperature: _at(h['temperature_2m'], i)!,
              code: (_at(h['weather_code'], i) ?? 0).round(),
              isDay: _at(h['is_day'], i) != 0,
              rainChance: _at(h['precipitation_probability'], i)?.round(),
            ),
      ];

      final d = j['daily'] as Map<String, dynamic>;
      final dTimes = d['time'] as List;
      final daily = <DailyForecast>[
        for (var i = 0; i < dTimes.length; i++)
          if (_at(d['temperature_2m_max'], i) != null &&
              _at(d['temperature_2m_min'], i) != null)
            DailyForecast(
              date: DateTime.parse(dTimes[i] as String),
              high: _at(d['temperature_2m_max'], i)!,
              low: _at(d['temperature_2m_min'], i)!,
              code: (_at(d['weather_code'], i) ?? 0).round(),
              rainChance: _at(d['precipitation_probability_max'], i)?.round(),
              rainMm: _at(d['precipitation_sum'], i) ?? 0,
              windKmh: _at(d['wind_speed_10m_max'], i) ?? 0,
              humidity: _at(d['relative_humidity_2m_mean'], i)?.round(),
              uv: _at(d['uv_index_max'], i),
              sunrise: _time(d['sunrise'], i),
              sunset: _time(d['sunset'], i),
            ),
      ];
      if (daily.isEmpty) throw WeatherFailure.badResponse;
      return WeatherReport(
        place: place,
        current: current,
        hourly: hourly,
        daily: daily,
        fetchedAt: fetchedAt,
        timezone: j['timezone'] as String?,
      );
    } on WeatherFailure {
      rethrow;
    } catch (_) {
      throw WeatherFailure.badResponse;
    }
  }

  /// Adds up daily archive rainfall by calendar month. Days the archive
  /// hasn't filled in yet (the last few) are left out.
  static List<MonthlyRainfall> parseRainfall(
    Map<String, dynamic> j, {
    required DateTime today,
  }) {
    try {
      final d = j['daily'] as Map<String, dynamic>;
      final times = d['time'] as List;
      final totals = <DateTime, double>{};
      for (var i = 0; i < times.length; i++) {
        final date = DateTime.parse(times[i] as String);
        final month = DateTime(date.year, date.month);
        final mm = _at(d['precipitation_sum'], i);
        totals.update(month, (v) => v + (mm ?? 0), ifAbsent: () => mm ?? 0);
      }
      final months = totals.keys.toList()..sort();
      return [
        for (final m in months)
          MonthlyRainfall(
            m,
            totals[m]!,
            complete: !(m.year == today.year && m.month == today.month),
          ),
      ];
    } catch (_) {
      throw WeatherFailure.badResponse;
    }
  }

  static double? _num(Object? v) => v is num ? v.toDouble() : null;

  static double? _at(Object? list, int i) =>
      list is List && i < list.length ? _num(list[i]) : null;

  static DateTime? _time(Object? list, int i) {
    if (list is! List || i >= list.length || list[i] is! String) return null;
    return DateTime.tryParse(list[i] as String);
  }
}
