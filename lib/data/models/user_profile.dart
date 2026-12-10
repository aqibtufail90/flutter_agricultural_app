import 'dart:typed_data';

enum FarmerRole {
  farmer('Farmer', 'I work my own land'),
  owner('Farm Owner', 'I own and oversee land'),
  manager('Farm Manager', 'I run operations for others'),
  business('Agri Business', 'I run an agricultural company');

  const FarmerRole(this.label, this.description);
  final String label;
  final String description;

  static FarmerRole fromName(String? name) => FarmerRole.values.firstWhere(
    (r) => r.name == name,
    orElse: () => FarmerRole.farmer,
  );
}

/// Default reminder categories for a new account (all on except money).
const defaultNotificationPrefs = {
  'activity': true,
  'irrigation': true,
  'weather': true,
  'crop': true,
  'finance': false,
};

/// The last place the device was found, saved so weather can show local
/// conditions straight away on the next launch (and on other devices).
class SavedLocation {
  const SavedLocation({
    required this.lat,
    required this.lng,
    this.label,
    this.updatedAt,
  });

  final double lat;
  final double lng;
  final String? label;
  final DateTime? updatedAt;

  String get display =>
      label ?? '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
}

/// A person's profile and preferences, stored at `users/{uid}`.
///
/// Only that person can read or change it (see firestore.rules).
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.fullName,
    required this.workspaceId,
    this.email = '',
    this.phone = '',
    this.photo,
    this.role = FarmerRole.farmer,
    this.country = '',
    this.province = '',
    this.city = '',
    this.language = 'English',
    this.experience = '',
    this.crops = const {},
    this.notifications = defaultNotificationPrefs,
    this.reminderTime = 'Morning',
    this.channels = const {'Push'},
    this.units = 'Acres',
    this.currency = 'PKR (Rs)',
    this.setupComplete = false,
    this.lastLocation,
    this.readAlerts = const {},
    this.createdAt,
  });

  final String uid;
  final String fullName;
  final String email;
  final String phone;

  /// Small JPEG (≤ 256 px). Kept in the profile document because Cloud
  /// Storage needs a paid Firebase plan.
  final Uint8List? photo;
  final FarmerRole role;
  final String country;
  final String province;
  final String city;
  final String language;
  final String experience;

  /// Crop type ids the user grows (see `Catalog`).
  final Set<String> crops;
  final Map<String, bool> notifications;
  final String reminderTime;
  final Set<String> channels;
  final String units;
  final String currency;

  /// The workspace (farm business) this person works in.
  final String workspaceId;

  /// False until farm setup has been finished once.
  final bool setupComplete;

  /// Where the device was last found (null until location was allowed).
  final SavedLocation? lastLocation;

  /// Alerts the user has seen (ids of [AppNotification]s still current).
  final Set<String> readAlerts;
  final DateTime? createdAt;

  /// "City, Province", skipping parts that are empty.
  String get location =>
      [city, province].where((p) => p.trim().isNotEmpty).join(', ');

  UserProfile copyWith({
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
    Set<String>? crops,
    Map<String, bool>? notifications,
    String? reminderTime,
    Set<String>? channels,
    String? units,
    String? currency,
    bool? setupComplete,
  }) => UserProfile(
    uid: uid,
    workspaceId: workspaceId,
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
    crops: crops ?? this.crops,
    notifications: notifications ?? this.notifications,
    reminderTime: reminderTime ?? this.reminderTime,
    channels: channels ?? this.channels,
    units: units ?? this.units,
    currency: currency ?? this.currency,
    setupComplete: setupComplete ?? this.setupComplete,
    lastLocation: lastLocation,
    readAlerts: readAlerts,
    createdAt: createdAt,
  );
}
