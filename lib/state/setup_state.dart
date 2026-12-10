import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/catalog/catalog.dart';
import '../data/models/models.dart';
import 'account_state.dart';
import 'auth_state.dart';

export '../data/models/user_profile.dart' show FarmerRole;

enum FarmSize {
  small('Small Farm', '1–5 acres', 3),
  medium('Medium Farm', '5–25 acres', 15),
  large('Large Farm', '25–100 acres', 42),
  commercial('Commercial Farm', '100+ acres', 150);

  const FarmSize(this.label, this.range, this.typicalAcres);
  final String label;
  final String range;
  final double typicalAcres;
}

/// What the user enters during farm setup, before it is saved.
///
/// Held in memory while the user moves through the setup steps; finishing
/// setup ([SetupNotifier.complete]) writes it to Firestore. Starts empty
/// apart from the account's own name and email and neutral choices.
class SetupState {
  const SetupState({
    this.fullName = '',
    this.email = '',
    this.phone = '',
    this.photo,
    this.role = FarmerRole.farmer,
    this.country = 'Pakistan',
    this.province = '',
    this.city = '',
    this.language = 'English',
    this.experience = '',
    this.farmSize = FarmSize.medium,
    this.customAcres,
    this.farmName = '',
    this.farmLocation = '',
    this.farmLat,
    this.farmLng,
    this.ownership = 'Owned',
    this.irrigation = const {'Canal'},
    this.soil = 'Loam',
    this.crops = const {},
    this.notifications = defaultNotificationPrefs,
    this.reminderTime = 'Morning',
    this.channels = const {'Push'},
    this.units = 'Acres',
    this.currency = 'PKR (Rs)',
    this.appearance = 'Light',
  });

  final String fullName;
  final String email;
  final String phone;
  final Uint8List? photo;
  final FarmerRole role;
  final String country;
  final String province;
  final String city;
  final String language;
  final String experience;
  final FarmSize farmSize;
  final double? customAcres;
  final String farmName;
  final String farmLocation;

  /// GPS position captured with "Use my location" (null if not used).
  final double? farmLat;
  final double? farmLng;
  final String ownership;
  final Set<String> irrigation;
  final String soil;
  final Set<String> crops;
  final Map<String, bool> notifications;
  final String reminderTime;
  final Set<String> channels;
  final String units;
  final String currency;
  final String appearance;

  double get totalAcres => customAcres ?? farmSize.typicalAcres;
  String get location =>
      [city, province].where((p) => p.trim().isNotEmpty).join(', ');

  SetupState copyWith({
    String? fullName,
    String? email,
    String? phone,
    Uint8List? photo,
    bool clearPhoto = false,
    FarmerRole? role,
    String? country,
    String? province,
    String? city,
    String? language,
    String? experience,
    FarmSize? farmSize,
    double? customAcres,
    bool clearCustomAcres = false,
    String? farmName,
    String? farmLocation,
    double? farmLat,
    double? farmLng,
    bool clearFarmPosition = false,
    String? ownership,
    Set<String>? irrigation,
    String? soil,
    Set<String>? crops,
    Map<String, bool>? notifications,
    String? reminderTime,
    Set<String>? channels,
    String? units,
    String? currency,
    String? appearance,
  }) {
    return SetupState(
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      photo: clearPhoto ? null : (photo ?? this.photo),
      role: role ?? this.role,
      country: country ?? this.country,
      province: province ?? this.province,
      city: city ?? this.city,
      language: language ?? this.language,
      experience: experience ?? this.experience,
      farmSize: farmSize ?? this.farmSize,
      customAcres: clearCustomAcres ? null : (customAcres ?? this.customAcres),
      farmName: farmName ?? this.farmName,
      farmLocation: farmLocation ?? this.farmLocation,
      farmLat: clearFarmPosition ? null : (farmLat ?? this.farmLat),
      farmLng: clearFarmPosition ? null : (farmLng ?? this.farmLng),
      ownership: ownership ?? this.ownership,
      irrigation: irrigation ?? this.irrigation,
      soil: soil ?? this.soil,
      crops: crops ?? this.crops,
      notifications: notifications ?? this.notifications,
      reminderTime: reminderTime ?? this.reminderTime,
      channels: channels ?? this.channels,
      units: units ?? this.units,
      currency: currency ?? this.currency,
      appearance: appearance ?? this.appearance,
    );
  }
}

class SetupNotifier extends Notifier<SetupState> {
  /// Starts from the signed-in account's name and email. Rebuilt only when
  /// the account (or its name/email) changes, not on every auth refresh.
  @override
  SetupState build() {
    final (name, email) = ref.watch(
      authProvider.select((s) => (s.user?.preferredName, s.user?.email)),
    );
    const defaults = SetupState();
    if (name == null) return defaults;
    return defaults.copyWith(fullName: name, email: email);
  }

  void update(SetupState Function(SetupState s) change) =>
      state = change(state);

  void toggleCrop(String id) {
    final next = {...state.crops};
    next.contains(id) ? next.remove(id) : next.add(id);
    state = state.copyWith(crops: next);
  }

  void toggleIrrigation(String source) {
    final next = {...state.irrigation};
    if (next.contains(source)) {
      if (next.length > 1) next.remove(source);
    } else {
      next.add(source);
    }
    state = state.copyWith(irrigation: next);
  }

  void toggleChannel(String channel) {
    final next = {...state.channels};
    if (next.contains(channel)) {
      if (next.length > 1) next.remove(channel);
    } else {
      next.add(channel);
    }
    state = state.copyWith(channels: next);
  }

  void setNotification(String key, bool value) {
    state = state.copyWith(notifications: {...state.notifications, key: value});
  }

  /// Saves the profile, the workspace and the first farm in one atomic
  /// write. Throws [DataFailure] if the server refuses it.
  Future<WriteOutcome> complete() {
    final repo = ref.read(profileRepositoryProvider).orSignedOut;
    final s = state;
    final profile = UserProfile(
      uid: repo.uid,
      workspaceId: repo.uid,
      fullName: s.fullName.trim(),
      email: s.email,
      phone: s.phone,
      photo: s.photo,
      role: s.role,
      country: s.country,
      province: s.province,
      city: s.city,
      language: s.language,
      experience: s.experience,
      crops: s.crops,
      notifications: s.notifications,
      reminderTime: s.reminderTime,
      channels: s.channels,
      units: s.units,
      currency: s.currency,
      setupComplete: true,
    );
    final farm = Farm(
      id: '',
      name: s.farmName.trim(),
      location: s.farmLocation.trim(),
      acres: s.totalAcres,
      coverImage: Catalog.farmCovers.first,
      fields: const [],
      irrigation: s.irrigation.join(' + '),
      soil: s.soil,
      ownership: s.ownership,
      lat: s.farmLat,
      lng: s.farmLng,
    );
    return repo.completeSetup(profile: profile, firstFarm: farm);
  }
}

final setupProvider = NotifierProvider<SetupNotifier, SetupState>(
  SetupNotifier.new,
);
