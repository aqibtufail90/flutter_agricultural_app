import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/location/location_service.dart';
import '../data/models/user_profile.dart';
import 'account_state.dart';

export '../data/location/location_service.dart';

/// What GrowLedger knows about the device's location in this session.
@immutable
class DeviceLocation {
  const DeviceLocation({
    this.access,
    this.fix,
    this.checking = false,
    this.requesting = false,
    this.locating = false,
    this.failure,
    this.gateOpen = false,
  });

  /// Permission state; null until it has been checked.
  final LocationAccess? access;

  /// Where the device was found in this session.
  final PlaceFix? fix;

  /// Reading the permission state (no prompt).
  final bool checking;

  /// The system permission prompt is on screen.
  final bool requesting;

  /// Waiting for a position.
  final bool locating;

  /// Why the last attempt didn't produce a position.
  final LocationFailure? failure;

  /// The post-login location step is waiting for the user: the router keeps
  /// them on the location screen until it closes.
  final bool gateOpen;

  bool get busy => checking || requesting || locating;

  DeviceLocation copyWith({
    LocationAccess? access,
    PlaceFix? fix,
    bool? checking,
    bool? requesting,
    bool? locating,
    LocationFailure? failure,
    bool clearFailure = false,
    bool? gateOpen,
  }) => DeviceLocation(
    access: access ?? this.access,
    fix: fix ?? this.fix,
    checking: checking ?? this.checking,
    requesting: requesting ?? this.requesting,
    locating: locating ?? this.locating,
    failure: clearFailure ? null : (failure ?? this.failure),
    gateOpen: gateOpen ?? this.gateOpen,
  );
}

/// Runs the location step after signing in, and keeps the device position
/// current while the app is in use.
///
/// * Right after an explicit sign-in it checks the permission; if the user
///   hasn't allowed location yet, the router shows the location screen,
///   which asks straight away. Already allowed: no screen, the position is
///   read in the background.
/// * When the app is simply reopened with a saved session it never prompts:
///   it uses the permission it already has, or the saved location.
/// * The position is saved to the profile (`users/{uid}.lastLocation`) so
///   weather is local from the first frame of the next launch.
///
/// Only foreground, low-accuracy positions are read; nothing is tracked in
/// the background.
class DeviceLocationNotifier extends Notifier<DeviceLocation> {
  late LocationService _service;
  AppLifecycleListener? _lifecycle;

  /// Increases on every sign-in or sign-out, so an answer that arrives
  /// after the session changed is dropped.
  int _session = 0;
  Future<PlaceFix?>? _inFlight;

  /// A saved position is replaced only after moving this far, or once it is
  /// this old, to keep Firestore writes rare.
  static const saveDistanceMeters = 1000.0;
  static const saveAfter = Duration(hours: 12);

  /// On returning to the app, a position older than this is refreshed.
  static const refreshAfter = Duration(minutes: 30);

  @override
  DeviceLocation build() {
    _service = ref.watch(locationServiceProvider);
    _lifecycle?.dispose();
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    ref.onDispose(() => _lifecycle?.dispose());
    // The profile loads (or setup finishes) after the position may already
    // be known: save it then.
    ref.listen(profileProvider, (_, _) => unawaited(_maybeSave()));
    return const DeviceLocation();
  }

  /// Called when a session becomes signed in. [freshLogin] is true when
  /// the user has just signed in (rather than the app reopening).
  Future<void> start({required bool freshLogin}) async {
    final session = ++_session;
    state = DeviceLocation(checking: true, gateOpen: freshLogin);
    final access = await _service.checkAccess();
    if (session != _session) return;
    final granted = access == LocationAccess.granted;
    state = DeviceLocation(
      access: access,
      // Already allowed: nothing to ask, carry on to the app.
      gateOpen: freshLogin && !granted,
      failure: granted ? null : LocationFailure.forAccess(access),
    );
    if (granted) unawaited(locate());
  }

  /// Forgets everything on sign-out, so the next account starts clean.
  void reset() {
    _session++;
    _inFlight = null;
    state = const DeviceLocation();
  }

  /// Shows the system prompt (when it can still be shown), then reads the
  /// position if allowed. Used by the location screen and the "Allow
  /// location" buttons.
  Future<void> requestAccess() async {
    if (state.requesting) return;
    final session = _session;
    state = state.copyWith(requesting: true, clearFailure: true);
    final access = await _service.requestAccess();
    if (session != _session) return;
    final granted = access == LocationAccess.granted;
    state = state.copyWith(
      access: access,
      requesting: false,
      gateOpen: granted ? false : state.gateOpen,
      failure: granted ? null : LocationFailure.forAccess(access),
      clearFailure: granted,
    );
    if (granted) await locate();
  }

  /// Reads the current position (town-level accuracy). Concurrent calls
  /// share one request.
  Future<PlaceFix?> locate() {
    return _inFlight ??= _locate().whenComplete(() => _inFlight = null);
  }

  Future<PlaceFix?> _locate() async {
    final session = _session;
    state = state.copyWith(locating: true, clearFailure: true);
    try {
      final fix = await _service.approximate();
      if (session != _session) return null;
      state = state.copyWith(
        access: LocationAccess.granted,
        fix: fix,
        locating: false,
        gateOpen: false,
        clearFailure: true,
      );
      unawaited(_maybeSave());
      return fix;
    } on LocationFailure catch (f) {
      if (session != _session) return null;
      state = state.copyWith(
        locating: false,
        failure: f,
        access: switch (f.problem) {
          LocationProblem.serviceOff => LocationAccess.serviceOff,
          LocationProblem.denied => LocationAccess.denied,
          LocationProblem.deniedForever => LocationAccess.deniedForever,
          _ => state.access,
        },
      );
      return null;
    }
  }

  /// Lets the user carry on without location (the app works without it).
  void skip() => state = state.copyWith(gateOpen: false);

  /// Opens the device settings that fix the current problem.
  Future<void> openSettings() async {
    final f =
        state.failure ??
        LocationFailure.forAccess(state.access ?? LocationAccess.denied);
    await _service.openSettings(f);
  }

  /// Back from the settings (or from another app): pick up a permission
  /// that was just given, and refresh an old position.
  Future<void> _onResume() async {
    if (state.access == null || state.busy) return;
    final session = _session;
    if (state.access != LocationAccess.granted) {
      final access = await _service.checkAccess();
      if (session != _session) return;
      if (access == LocationAccess.granted) {
        state = state.copyWith(
          access: access,
          clearFailure: true,
          gateOpen: false,
        );
        await locate();
      } else if (access != state.access) {
        state = state.copyWith(
          access: access,
          failure: LocationFailure.forAccess(access),
        );
      }
      return;
    }
    final at = state.fix?.at;
    if (at == null || DateTime.now().difference(at) > refreshAfter) {
      await locate();
    }
  }

  Future<void> _maybeSave() async {
    final fix = state.fix;
    if (fix == null) return;
    final profile = ref.read(profileProvider).value;
    final repo = ref.read(profileRepositoryProvider);
    if (profile == null || !profile.setupComplete || repo == null) return;
    final saved = profile.lastLocation;
    if (saved != null) {
      final moved = fix.distanceTo(PlaceFix(lat: saved.lat, lng: saved.lng));
      final age = saved.updatedAt == null
          ? Duration.zero
          : DateTime.now().difference(saved.updatedAt!);
      final sameName = (fix.label ?? saved.label) == saved.label;
      if (moved < saveDistanceMeters && age < saveAfter && sameName) return;
    }
    try {
      await repo.saveLastLocation(
        SavedLocation(lat: fix.lat, lng: fix.lng, label: fix.label),
      );
    } on DataFailure {
      // Not critical: the position still works for this session and is
      // saved next time.
    }
  }
}

final deviceLocationProvider =
    NotifierProvider<DeviceLocationNotifier, DeviceLocation>(
      DeviceLocationNotifier.new,
    );

/// True while the post-login location step must be shown.
final locationGateProvider = Provider<bool>(
  (ref) => ref.watch(deviceLocationProvider.select((s) => s.gateOpen)),
);
