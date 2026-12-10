import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/models.dart';
import 'data_failure.dart';
import 'farm_repository.dart';

/// Reads and writes the signed-in person's profile at `users/{uid}`, and
/// creates their workspace and first farm when setup is finished.
class ProfileRepository {
  ProfileRepository(this._db, this.uid, {this.onLateError});

  final FirebaseFirestore _db;
  final String uid;

  /// Told about writes the server rejects after they were queued offline.
  final void Function(DataFailure failure)? onLateError;

  DocumentReference<Map<String, dynamic>> get _doc =>
      _db.collection('users').doc(uid);

  /// The profile, or null when the account has never finished setup.
  ///
  /// "No document" read from the device cache alone is not trusted (it may
  /// just not be downloaded yet), so the stream waits for the server before
  /// reporting a missing profile.
  Stream<UserProfile?> watch() => _doc
      .snapshots(includeMetadataChanges: true)
      .where((s) => s.exists || !s.metadata.isFromCache)
      .map((s) => s.exists ? decode(uid, s.data()!) : null);

  /// Saves [profile]'s editable fields.
  Future<WriteOutcome> save(UserProfile profile) => commitWrite(
    _doc.update({
      ...encode(profile),
      'updatedAt': FieldValue.serverTimestamp(),
    }),
    onLateError: onLateError,
  );

  /// Remembers where the device was found, for local weather.
  Future<WriteOutcome> saveLastLocation(SavedLocation place) => commitWrite(
    _doc.update({
      'lastLocation': encodeLocation(place),
      'updatedAt': FieldValue.serverTimestamp(),
    }),
    onLateError: onLateError,
  );

  /// Remembers which alerts have been seen (only ids still current, so the
  /// list stays small).
  Future<WriteOutcome> saveReadAlerts(Set<String> ids) => commitWrite(
    _doc.update({
      'readAlerts': (ids.toList()..sort()).take(maxReadAlerts).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    }),
    onLateError: onLateError,
  );

  static const maxReadAlerts = 300;

  /// Finishes setup in one atomic write: the profile, the workspace it owns
  /// and its first farm ([firstFarm]'s id is ignored; a new one is made).
  /// Nothing is saved if any part is refused.
  Future<WriteOutcome> completeSetup({
    required UserProfile profile,
    required Farm firstFarm,
  }) {
    final now = FieldValue.serverTimestamp();
    final farmRef = FarmRepository.collection(_db, uid).doc();
    final batch = _db.batch()
      ..set(_doc, {
        ...encode(profile.copyWith(setupComplete: true)),
        'workspaceId': uid,
        'createdAt': now,
        'updatedAt': now,
      })
      ..set(_db.collection('workspaces').doc(uid), {
        'name': firstFarm.name,
        'ownerId': uid,
        'createdAt': now,
        'updatedAt': now,
      })
      ..set(farmRef, FarmRepository.encodeNew(firstFarm, createdBy: uid));
    return commitWrite(batch.commit(), onLateError: onLateError);
  }

  // ------------------------------------------------------------ serialising

  static Map<String, Object?> encode(UserProfile p) => {
    'fullName': p.fullName.trim(),
    'email': p.email,
    'phone': p.phone,
    'photo': p.photo == null ? null : Blob(p.photo!),
    'role': p.role.name,
    'country': p.country,
    'province': p.province,
    'city': p.city,
    'language': p.language,
    'experience': p.experience,
    'crops': p.crops.toList()..sort(),
    'notifications': p.notifications,
    'reminderTime': p.reminderTime,
    'channels': p.channels.toList()..sort(),
    'units': p.units,
    'currency': p.currency,
    'setupComplete': p.setupComplete,
    if (p.lastLocation != null) 'lastLocation': encodeLocation(p.lastLocation!),
    'readAlerts': (p.readAlerts.toList()..sort()).take(maxReadAlerts).toList(),
  };

  static Map<String, Object?> encodeLocation(SavedLocation l) => {
    'lat': l.lat,
    'lng': l.lng,
    'label': l.label,
    'at': l.updatedAt == null
        ? FieldValue.serverTimestamp()
        : Timestamp.fromDate(l.updatedAt!),
  };

  static SavedLocation? decodeLocation(Object? v) {
    if (v is! Map) return null;
    final lat = v['lat'], lng = v['lng'], at = v['at'], label = v['label'];
    if (lat is! num || lng is! num) return null;
    return SavedLocation(
      lat: lat.toDouble(),
      lng: lng.toDouble(),
      label: label is String && label.trim().isNotEmpty ? label : null,
      updatedAt: at is Timestamp ? at.toDate() : null,
    );
  }

  static UserProfile decode(String uid, Map<String, dynamic> d) {
    String text(String key, [String fallback = '']) =>
        d[key] is String ? d[key] as String : fallback;
    Set<String> strings(String key) => {
      for (final v in (d[key] as List?) ?? const []) '$v',
    };
    final photo = d['photo'];
    final created = d['createdAt'];
    return UserProfile(
      uid: uid,
      workspaceId: text('workspaceId', uid),
      fullName: text('fullName'),
      email: text('email'),
      phone: text('phone'),
      photo: photo is Blob ? photo.bytes : null,
      role: FarmerRole.fromName(d['role'] as String?),
      country: text('country'),
      province: text('province'),
      city: text('city'),
      language: text('language', 'English'),
      experience: text('experience'),
      crops: strings('crops'),
      notifications: {
        ...defaultNotificationPrefs,
        for (final e in ((d['notifications'] as Map?) ?? const {}).entries)
          if (e.value is bool) '${e.key}': e.value as bool,
      },
      reminderTime: text('reminderTime', 'Morning'),
      channels: d['channels'] == null ? const {'Push'} : strings('channels'),
      units: text('units', 'Acres'),
      currency: text('currency', 'PKR (Rs)'),
      setupComplete: d['setupComplete'] == true,
      lastLocation: decodeLocation(d['lastLocation']),
      readAlerts: strings('readAlerts'),
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }
}
