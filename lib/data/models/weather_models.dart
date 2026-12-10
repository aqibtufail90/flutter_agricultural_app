import 'package:flutter/widgets.dart';

import '../../core/icons/phosphor_icons.dart';

/// A WMO weather interpretation code (as used by Open-Meteo) in words and
/// as an icon. See https://open-meteo.com/en/docs (WMO Weather codes).
({String label, IconData icon}) describeWeatherCode(
  int code, {
  bool isDay = true,
}) {
  return switch (code) {
    0 => (
      label: isDay ? 'Clear sky' : 'Clear night',
      icon: isDay ? PhosphorIconsFill.sun : PhosphorIconsFill.moonStars,
    ),
    1 => (
      label: isDay ? 'Mainly clear' : 'Mainly clear',
      icon: isDay ? PhosphorIconsFill.sunDim : PhosphorIconsFill.moon,
    ),
    2 => (
      label: 'Partly cloudy',
      icon: isDay ? PhosphorIconsFill.cloudSun : PhosphorIconsFill.cloudMoon,
    ),
    3 => (label: 'Overcast', icon: PhosphorIconsFill.cloud),
    45 || 48 => (label: 'Fog', icon: PhosphorIconsFill.cloudFog),
    51 || 53 || 55 => (label: 'Drizzle', icon: PhosphorIconsFill.cloudRain),
    56 || 57 => (label: 'Freezing drizzle', icon: PhosphorIconsFill.cloudSnow),
    61 => (label: 'Light rain', icon: PhosphorIconsFill.cloudRain),
    63 => (label: 'Rain', icon: PhosphorIconsFill.cloudRain),
    65 => (label: 'Heavy rain', icon: PhosphorIconsFill.cloudRain),
    66 || 67 => (label: 'Freezing rain', icon: PhosphorIconsFill.cloudSnow),
    71 => (label: 'Light snow', icon: PhosphorIconsFill.cloudSnow),
    73 => (label: 'Snow', icon: PhosphorIconsFill.cloudSnow),
    75 => (label: 'Heavy snow', icon: PhosphorIconsFill.snowflake),
    77 => (label: 'Snow grains', icon: PhosphorIconsFill.snowflake),
    80 => (label: 'Light showers', icon: PhosphorIconsFill.cloudRain),
    81 => (label: 'Showers', icon: PhosphorIconsFill.cloudRain),
    82 => (label: 'Violent showers', icon: PhosphorIconsFill.cloudRain),
    85 || 86 => (label: 'Snow showers', icon: PhosphorIconsFill.cloudSnow),
    95 => (label: 'Thunderstorm', icon: PhosphorIconsFill.cloudLightning),
    96 ||
    99 => (label: 'Thunderstorm, hail', icon: PhosphorIconsFill.cloudLightning),
    _ => (label: 'Unknown', icon: PhosphorIconsFill.cloud),
  };
}

/// Conditions right now.
class CurrentWeather {
  const CurrentWeather({
    required this.time,
    required this.temperature,
    required this.feelsLike,
    required this.code,
    required this.isDay,
    required this.humidity,
    required this.windKmh,
    required this.precipitationMm,
  });

  /// Local time at the location.
  final DateTime time;
  final double temperature;
  final double feelsLike;
  final int code;
  final bool isDay;
  final int humidity;
  final double windKmh;
  final double precipitationMm;

  String get condition => describeWeatherCode(code, isDay: isDay).label;
  IconData get icon => describeWeatherCode(code, isDay: isDay).icon;
}

class HourlyForecast {
  const HourlyForecast({
    required this.time,
    required this.temperature,
    required this.code,
    required this.isDay,
    required this.rainChance,
  });

  final DateTime time;
  final double temperature;
  final int code;
  final bool isDay;

  /// Precipitation probability, %; null when the model has none.
  final int? rainChance;

  IconData get icon => describeWeatherCode(code, isDay: isDay).icon;
}

class DailyForecast {
  const DailyForecast({
    required this.date,
    required this.high,
    required this.low,
    required this.code,
    required this.rainChance,
    required this.rainMm,
    required this.windKmh,
    required this.humidity,
    required this.uv,
    required this.sunrise,
    required this.sunset,
  });

  final DateTime date;
  final double high;
  final double low;
  final int code;

  /// Highest precipitation probability of the day, %; null when unknown.
  final int? rainChance;
  final double rainMm;

  /// Strongest wind of the day.
  final double windKmh;

  /// Mean relative humidity; null when unknown.
  final int? humidity;
  final double? uv;
  final DateTime? sunrise;
  final DateTime? sunset;

  String get condition => describeWeatherCode(code).label;
  IconData get icon => describeWeatherCode(code).icon;

  bool get rainLikely => (rainChance ?? 0) >= 50 || rainMm >= 5;

  /// Good for spraying: light wind and a low chance of rain.
  bool get sprayWindow =>
      windKmh <= 12 && (rainChance ?? 0) <= 20 && rainMm < 1;

  bool get frostRisk => low <= 3;

  /// Farm advice worked out from this day's forecast (nothing invented: each
  /// line follows from the numbers above).
  String get advisory {
    if (rainLikely) {
      final mm = rainMm >= 0.5 ? ' (${rainMm.toStringAsFixed(1)} mm)' : '';
      return 'Rain likely$mm. Hold sprays and fertilizer, and skip irrigation if it rains.';
    }
    if (frostRisk) {
      return 'Frost risk (low ${low.round()}°). A light evening irrigation protects sensitive crops.';
    }
    if (high >= 40) {
      return 'Very hot (${high.round()}°). Irrigate early or late and avoid midday field work.';
    }
    if (windKmh >= 25) {
      return 'Strong wind (${windKmh.round()} km/h). Not a day for spraying.';
    }
    if (sprayWindow) {
      return 'Calm and dry. A good window for spraying and irrigation.';
    }
    return 'No weather risks for field work.';
  }
}

/// Rain that fell in one calendar month (from the weather archive).
class MonthlyRainfall {
  const MonthlyRainfall(this.month, this.mm, {this.complete = true});

  /// First day of the month.
  final DateTime month;
  final double mm;

  /// False for the current month (still adding up).
  final bool complete;
}

/// Where weather is shown for, and why that place was chosen.
enum WeatherPlaceSource {
  /// The device's position in this session.
  device,

  /// The last saved device position (location not available right now).
  saved,

  /// The selected farm's mapped coordinates.
  farm,
}

@immutable
class WeatherPlace {
  const WeatherPlace({
    required this.lat,
    required this.lng,
    required this.source,
    this.label,
  });

  final double lat;
  final double lng;
  final String? label;
  final WeatherPlaceSource source;

  /// About 1 km: closer positions share one forecast (and one API call).
  String get key => '${lat.toStringAsFixed(2)},${lng.toStringAsFixed(2)}';

  String get display =>
      label ?? '${lat.toStringAsFixed(2)}°, ${lng.toStringAsFixed(2)}°';

  @override
  bool operator ==(Object other) =>
      other is WeatherPlace &&
      other.key == key &&
      other.label == label &&
      other.source == source;

  @override
  int get hashCode => Object.hash(key, label, source);
}

/// One forecast download: current conditions, the next 24 hours and 7 days.
class WeatherReport {
  const WeatherReport({
    required this.place,
    required this.current,
    required this.hourly,
    required this.daily,
    required this.fetchedAt,
    this.timezone,
  });

  final WeatherPlace place;
  final CurrentWeather current;
  final List<HourlyForecast> hourly;
  final List<DailyForecast> daily;

  /// When the device received it.
  final DateTime fetchedAt;
  final String? timezone;

  DailyForecast? get today => daily.isEmpty ? null : daily.first;
}
