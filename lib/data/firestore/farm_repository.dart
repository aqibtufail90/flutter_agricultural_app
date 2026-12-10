import 'package:cloud_firestore/cloud_firestore.dart';

import '../catalog/catalog.dart';
import '../models/models.dart';
import 'data_failure.dart';

/// Farms of one workspace, at `workspaces/{wsId}/farms/{farmId}`.
///
/// A farm's fields are stored inside the farm document, so listing every
/// farm with all of its fields costs one read per farm.
class FarmRepository {
  FarmRepository(this._db, this.workspaceId, this.uid, {this.onLateError});

  final FirebaseFirestore _db;
  final String workspaceId;

  /// The person making changes (recorded as a new farm's creator).
  final String uid;
  final void Function(DataFailure failure)? onLateError;

  static const maxFields = 200;

  static CollectionReference<Map<String, dynamic>> collection(
    FirebaseFirestore db,
    String workspaceId,
  ) => db.collection('workspaces').doc(workspaceId).collection('farms');

  CollectionReference<Map<String, dynamic>> get _col =>
      collection(_db, workspaceId);

  /// A fresh, collision-free id for a new farm or field.
  String newId() => _col.doc().id;

  /// Every farm, oldest first. Updates live, including changes made on
  /// other devices. Sorted on the device, so no index is needed and farms
  /// whose creation time is still pending (offline) are included.
  Stream<List<Farm>> watchAll() => _col.snapshots().map((snap) {
    final farms = [for (final d in snap.docs) decode(d.id, d.data())];
    farms.sort((a, b) {
      final x = a.createdAt, y = b.createdAt;
      if (x == null && y == null) return a.name.compareTo(b.name);
      if (x == null) return 1;
      if (y == null) return -1;
      return x.compareTo(y);
    });
    return farms;
  });

  Future<WriteOutcome> add(Farm farm) => commitWrite(
    _col.doc(farm.id).set(encodeNew(farm, createdBy: uid)),
    onLateError: onLateError,
  );

  /// Saves the farm's details and fields.
  Future<WriteOutcome> update(Farm farm) => commitWrite(
    _col.doc(farm.id).update({
      ...encode(farm),
      'updatedAt': FieldValue.serverTimestamp(),
    }),
    onLateError: onLateError,
  );

  Future<WriteOutcome> delete(String farmId) =>
      commitWrite(_col.doc(farmId).delete(), onLateError: onLateError);

  /// Adds [field] to [farm], or replaces the field with the same id.
  Future<WriteOutcome> upsertField(Farm farm, FieldPlot field) {
    final exists = farm.fields.any((f) => f.id == field.id);
    if (!exists && farm.fields.length >= maxFields) {
      throw const DataFailure(
        DataErrorKind.permissionDenied,
        'A farm can have up to $maxFields fields.',
      );
    }
    return _saveFields(farm, [
      if (exists)
        for (final f in farm.fields) f.id == field.id ? field : f
      else ...[...farm.fields, field],
    ]);
  }

  Future<WriteOutcome> removeField(Farm farm, String fieldId) =>
      _saveFields(farm, farm.fields.where((f) => f.id != fieldId).toList());

  Future<WriteOutcome> _saveFields(Farm farm, List<FieldPlot> fields) =>
      commitWrite(
        _col.doc(farm.id).update({
          'fields': [for (final f in fields) encodeField(f)],
          'updatedAt': FieldValue.serverTimestamp(),
        }),
        onLateError: onLateError,
      );

  // ------------------------------------------------------------ serialising

  static Map<String, Object?> encode(Farm f) => {
    'name': f.name.trim(),
    'location': f.location.trim(),
    'acres': f.acres,
    'irrigation': f.irrigation,
    'soil': f.soil,
    'ownership': f.ownership,
    'cover': f.coverImage,
    'lat': f.lat,
    'lng': f.lng,
    'fields': [for (final x in f.fields) encodeField(x)],
  };

  static Map<String, Object?> encodeNew(Farm f, {required String createdBy}) {
    final now = FieldValue.serverTimestamp();
    return {
      ...encode(f),
      'createdBy': createdBy,
      'createdAt': now,
      'updatedAt': now,
    };
  }

  static Map<String, Object?> encodeField(FieldPlot f) => {
    'id': f.id,
    'name': f.name.trim(),
    'acres': f.acres,
    'status': f.status.name,
    'cropId': f.crop?.id,
    'stage': f.stage,
    'progress': f.progress,
  };

  static Farm decode(String id, Map<String, dynamic> d) {
    final created = d['createdAt'];
    final cover = d['cover'] as String?;
    return Farm(
      id: id,
      name: (d['name'] as String?) ?? '',
      location: (d['location'] as String?) ?? '',
      acres: (d['acres'] as num?)?.toDouble() ?? 0,
      coverImage: Catalog.farmCovers.contains(cover)
          ? cover!
          : Catalog.farmCovers.first,
      irrigation: (d['irrigation'] as String?) ?? '',
      soil: (d['soil'] as String?) ?? '',
      ownership: d['ownership'] as String?,
      lat: (d['lat'] as num?)?.toDouble(),
      lng: (d['lng'] as num?)?.toDouble(),
      createdAt: created is Timestamp ? created.toDate() : null,
      fields: [
        for (final f in (d['fields'] as List?) ?? const [])
          if (f is Map) decodeField(Map<String, dynamic>.from(f)),
      ],
    );
  }

  static FieldPlot decodeField(Map<String, dynamic> d) => FieldPlot(
    id: '${d['id']}',
    name: (d['name'] as String?) ?? '',
    acres: (d['acres'] as num?)?.toDouble() ?? 0,
    status: FieldStatus.values.firstWhere(
      (s) => s.name == d['status'],
      orElse: () => FieldStatus.fallow,
    ),
    crop: Catalog.cropById(d['cropId'] as String?),
    stage: d['stage'] as String?,
    progress: ((d['progress'] as num?)?.toDouble() ?? 0).clamp(0, 1),
  );
}
