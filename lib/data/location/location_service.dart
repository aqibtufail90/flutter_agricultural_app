import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

/// A GPS position, with a readable place name when the device could find
/// one (reverse geocoding is done on the device, at no cost).
class PlaceFix {
  const PlaceFix({
    required this.lat,
    required this.lng,
    this.label,
    this.accuracyMeters,
    this.at,
  });

  final double lat;
  final double lng;
  final String? label;

  /// Radius of uncertainty reported by the device, when known.
  final double? accuracyMeters;

  /// When the device took this position.
  final DateTime? at;

  /// The place name, or the coordinates when no name was found.
  String get display =>
      label ?? '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';

  /// Straight-line distance to [other] in metres.
  double distanceTo(PlaceFix other) =>
      Geolocator.distanceBetween(lat, lng, other.lat, other.lng);
}

/// Whether GrowLedger may read the device's location right now.
enum LocationAccess {
  /// Allowed while the app is in use (the only kind GrowLedger asks for).
  granted,

  /// Not allowed yet; asking again shows the system prompt.
  denied,

  /// Refused for good ("Don't ask again"); only the system settings can
  /// change it.
  deniedForever,

  /// Location services are switched off for the whole device.
  serviceOff,
}

enum LocationProblem { serviceOff, denied, deniedForever, timeout, unknown }

class LocationFailure implements Exception {
  const LocationFailure(this.problem, this.message);

  final LocationProblem problem;
  final String message;

  /// The user can fix this in the system settings.
  bool get canOpenSettings =>
      problem == LocationProblem.serviceOff ||
      problem == LocationProblem.deniedForever;

  factory LocationFailure.forAccess(LocationAccess access) => switch (access) {
    LocationAccess.serviceOff => const LocationFailure(
      LocationProblem.serviceOff,
      'Location is turned off on this device. Turn it on and try again.',
    ),
    LocationAccess.deniedForever => const LocationFailure(
      LocationProblem.deniedForever,
      'GrowLedger isn\'t allowed to use your location. You can allow it in your device settings.',
    ),
    _ => const LocationFailure(
      LocationProblem.denied,
      'Location permission wasn\'t given.',
    ),
  };

  @override
  String toString() => 'LocationFailure($problem): $message';
}

/// Finds where the device is, using the platform's location services
/// (foreground only: GrowLedger never asks for background location).
/// Overridden in tests.
class LocationService {
  const LocationService();

  /// A position no older than this is reused instead of asking the GPS again.
  static const freshFor = Duration(minutes: 15);

  /// The current permission state, without showing any prompt.
  Future<LocationAccess> checkAccess() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationAccess.serviceOff;
      }
      return _toAccess(await Geolocator.checkPermission());
    } catch (_) {
      // Platforms without location support behave as "not allowed".
      return LocationAccess.denied;
    }
  }

  /// Shows the system permission prompt if the user can still be asked.
  /// Returns the resulting state; never throws.
  Future<LocationAccess> requestAccess() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationAccess.serviceOff;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return _toAccess(permission);
    } catch (_) {
      return LocationAccess.denied;
    }
  }

  static LocationAccess _toAccess(LocationPermission p) => switch (p) {
    LocationPermission.always ||
    LocationPermission.whileInUse => LocationAccess.granted,
    LocationPermission.deniedForever => LocationAccess.deniedForever,
    _ => LocationAccess.denied,
  };

  /// A precise position (farm mapping). Asks for permission if needed.
  /// Throws [LocationFailure] with a user-ready message.
  Future<PlaceFix> current() => _locate(
    accuracy: LocationAccuracy.high,
    reuseLastKnown: false,
    timeout: const Duration(seconds: 25),
  );

  /// A town-level position for local weather. Reuses a recent position the
  /// device already has, and asks the GPS only at low accuracy (less power,
  /// works indoors). Asks for permission if needed.
  /// Throws [LocationFailure] with a user-ready message.
  Future<PlaceFix> approximate() => _locate(
    accuracy: LocationAccuracy.low,
    reuseLastKnown: true,
    timeout: const Duration(seconds: 20),
  );

  Future<PlaceFix> _locate({
    required LocationAccuracy accuracy,
    required bool reuseLastKnown,
    required Duration timeout,
  }) async {
    final access = await requestAccess();
    if (access != LocationAccess.granted) {
      throw LocationFailure.forAccess(access);
    }
    Position? last;
    if (!kIsWeb) {
      try {
        last = await Geolocator.getLastKnownPosition();
      } catch (_) {
        last = null;
      }
    }
    try {
      Position pos;
      final lastAge = last == null
          ? null
          : DateTime.now().difference(last.timestamp).abs();
      if (reuseLastKnown && lastAge != null && lastAge <= freshFor) {
        pos = last!;
      } else {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: accuracy,
            timeLimit: timeout,
          ),
        );
      }
      return _fix(pos);
    } on TimeoutException {
      // No fresh fix in time: an older position is still good enough for
      // weather, but not for placing a farm on the map.
      if (reuseLastKnown && last != null) return _fix(last);
      throw const LocationFailure(
        LocationProblem.timeout,
        'Couldn\'t get a location fix in time. Move to an open area and try again.',
      );
    } on LocationServiceDisabledException {
      throw LocationFailure.forAccess(LocationAccess.serviceOff);
    } on PermissionDeniedException {
      throw LocationFailure.forAccess(LocationAccess.denied);
    } catch (_) {
      if (reuseLastKnown && last != null) return _fix(last);
      throw const LocationFailure(
        LocationProblem.unknown,
        'Couldn\'t read your location right now. Please try again.',
      );
    }
  }

  Future<PlaceFix> _fix(Position pos) async => PlaceFix(
    lat: pos.latitude,
    lng: pos.longitude,
    accuracyMeters: pos.accuracy,
    at: pos.timestamp,
    label: await _placeName(pos.latitude, pos.longitude),
  );

  /// Opens the screen where the user can fix [failure]: the device's
  /// location switch, or GrowLedger's app permissions.
  Future<void> openSettings(LocationFailure failure) async {
    try {
      if (failure.problem == LocationProblem.serviceOff) {
        await Geolocator.openLocationSettings();
      } else {
        await Geolocator.openAppSettings();
      }
    } catch (_) {
      // Not available on this platform (e.g. the web): nothing to open.
    }
  }

  /// "Village, Tehsil, District" from the device geocoder; null if it has
  /// no answer (offline, or unsupported such as on the web).
  Future<String?> _placeName(double lat, double lng) async {
    if (kIsWeb) return null;
    try {
      final marks = await Geocoding()
          .placemarkFromCoordinates(lat, lng)
          .timeout(const Duration(seconds: 8));
      if (marks.isEmpty) return null;
      final m = marks.first;
      final parts = <String>[];
      for (final p in [
        m.subLocality,
        m.locality,
        m.subAdministrativeArea,
        m.administrativeArea,
      ]) {
        final t = p?.trim() ?? '';
        if (t.isNotEmpty && !parts.contains(t)) parts.add(t);
      }
      return parts.isEmpty ? null : parts.take(3).join(', ');
    } catch (_) {
      return null;
    }
  }
}

final locationServiceProvider = Provider<LocationService>(
  (ref) => const LocationService(),
);
