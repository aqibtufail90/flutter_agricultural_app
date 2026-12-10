import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/models.dart';
import '../data/weather/open_meteo_client.dart';
import 'account_state.dart';
import 'app_state.dart';
import 'location_state.dart';

export '../data/weather/open_meteo_client.dart'
    show WeatherApi, WeatherFailure, OpenMeteoClient;

/// The weather service. Overridden in tests.
final weatherApiProvider = Provider<WeatherApi>((ref) => OpenMeteoClient());

/// Where weather is shown for: the device's position in this session, else
/// the last saved position, else the selected farm's mapped coordinates.
/// Null when none is known (the UI then asks for location).
final weatherPlaceProvider = Provider<WeatherPlace?>((ref) {
  final fix = ref.watch(deviceLocationProvider.select((s) => s.fix));
  final saved = ref.watch(profileProvider.select((p) => p.value?.lastLocation));
  if (fix != null) {
    var label = fix.label;
    // No name from the device geocoder (e.g. offline or on the web): reuse
    // the saved name if it's the same place.
    if (label == null && saved?.label != null) {
      final d = fix.distanceTo(PlaceFix(lat: saved!.lat, lng: saved.lng));
      if (d < 5000) label = saved.label;
    }
    return WeatherPlace(
      lat: fix.lat,
      lng: fix.lng,
      label: label,
      source: WeatherPlaceSource.device,
    );
  }
  if (saved != null) {
    return WeatherPlace(
      lat: saved.lat,
      lng: saved.lng,
      label: saved.label,
      source: WeatherPlaceSource.saved,
    );
  }
  final farm = ref.watch(selectedFarmProvider);
  if (farm != null && farm.lat != null && farm.lng != null) {
    return WeatherPlace(
      lat: farm.lat!,
      lng: farm.lng!,
      label: farm.location.trim().isEmpty ? farm.name : farm.location,
      source: WeatherPlaceSource.farm,
    );
  }
  return null;
});

@immutable
class WeatherState {
  const WeatherState({
    this.place,
    this.report,
    this.loading = false,
    this.error,
  });

  /// Where the forecast is for; null when no place is known.
  final WeatherPlace? place;

  /// The latest forecast (possibly older than [WeatherNotifier.maxAge] if a
  /// refresh failed; the UI shows when it was updated).
  final WeatherReport? report;
  final bool loading;

  /// Why the last refresh failed; the previous [report] stays on screen.
  final WeatherFailure? error;

  WeatherState copyWith({
    WeatherReport? report,
    bool? loading,
    WeatherFailure? error,
    bool clearError = false,
  }) => WeatherState(
    place: place,
    report: report ?? this.report,
    loading: loading ?? this.loading,
    error: clearError ? null : (error ?? this.error),
  );
}

/// Forecasts already downloaded in this run of the app, by place.
class WeatherCache {
  final _reports = <String, WeatherReport>{};

  WeatherReport? operator [](String key) => _reports[key];
  void operator []=(String key, WeatherReport r) => _reports[key] = r;
}

final weatherCacheProvider = Provider<WeatherCache>((ref) => WeatherCache());

/// Live weather for [weatherPlaceProvider].
///
/// * Downloads once per place and reuses it for [maxAge] (Open-Meteo
///   refreshes its models hourly, so more often gains nothing).
/// * Refreshes every [maxAge] while the app is open, and when it comes back
///   to the foreground with old data.
/// * A failed refresh keeps the last forecast and reports the error.
class WeatherNotifier extends Notifier<WeatherState> {
  static const maxAge = Duration(minutes: 30);

  /// Manual refreshes closer together than this reuse the last answer.
  static const minGap = Duration(seconds: 60);

  Future<void>? _inFlight;
  DateTime? _lastFetch;

  @override
  WeatherState build() {
    final place = ref.watch(weatherPlaceProvider);
    if (place == null) return const WeatherState();
    final timer = Timer.periodic(maxAge, (_) => refresh());
    final life = AppLifecycleListener(
      onResume: () {
        if (_isStale(state.report)) refresh();
      },
    );
    ref.onDispose(() {
      timer.cancel();
      life.dispose();
    });
    final cached = ref.read(weatherCacheProvider)[place.key];
    if (cached != null && !_isStale(cached)) {
      return WeatherState(place: place, report: cached);
    }
    // Can't change state while building: start right after.
    Future.microtask(refresh);
    return WeatherState(place: place, report: cached, loading: true);
  }

  static bool _isStale(WeatherReport? r) =>
      r == null || DateTime.now().difference(r.fetchedAt) >= maxAge;

  /// Downloads the forecast again if it's old (or [force] for a manual
  /// refresh, at most once a minute). Concurrent calls share one request.
  Future<void> refresh({bool force = false}) {
    final place = state.place;
    if (place == null) return Future.value();
    if (_inFlight != null) return _inFlight!;
    final last = _lastFetch;
    final recent = last != null && DateTime.now().difference(last) < minGap;
    if (!_isStale(state.report) && !(force && !recent)) {
      return Future.value();
    }
    return _inFlight = _fetch(place).whenComplete(() => _inFlight = null);
  }

  Future<void> _fetch(WeatherPlace place) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final report = await ref.read(weatherApiProvider).forecast(place);
      _lastFetch = DateTime.now();
      ref.read(weatherCacheProvider)[place.key] = report;
      if (!ref.mounted || state.place?.key != place.key) return;
      state = state.copyWith(report: report, loading: false, clearError: true);
    } on WeatherFailure catch (e) {
      if (!ref.mounted || state.place?.key != place.key) return;
      state = state.copyWith(loading: false, error: e);
    }
  }
}

final weatherProvider = NotifierProvider<WeatherNotifier, WeatherState>(
  WeatherNotifier.new,
);

/// Rain per month at the weather place, this month and the five before it,
/// from the Open-Meteo archive. Kept for 12 hours once loaded.
final seasonRainfallProvider =
    FutureProvider.autoDispose<List<MonthlyRainfall>>((ref) async {
      final place = ref.watch(weatherPlaceProvider);
      if (place == null) return const [];
      final now = DateTime.now();
      final months = await ref
          .read(weatherApiProvider)
          .monthlyRainfall(place, from: DateTime(now.year, now.month - 5));
      final link = ref.keepAlive();
      final timer = Timer(const Duration(hours: 12), link.close);
      ref.onDispose(timer.cancel);
      return months;
    });
