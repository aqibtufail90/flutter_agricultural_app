import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'data_failure.dart';

/// How one kind of record is stored: its collection under the workspace and
/// its conversion to and from a Firestore map.
class DocCodec<T> {
  const DocCodec({
    required this.collection,
    required this.idOf,
    required this.encode,
    required this.decode,
    this.compare,
  });

  /// Name of the sub-collection: `workspaces/{wsId}/{collection}`.
  final String collection;
  final String Function(T item) idOf;

  /// The record's own fields (timestamps and creator are added on write).
  final Map<String, Object?> Function(T item) encode;
  final T Function(String id, Map<String, dynamic> data) decode;

  /// Order on screen; sorting is done on the device, so no index is needed.
  final int Function(T a, T b)? compare;
}

/// A Firestore-style random document id (20 letters and digits), made on
/// the device so a form can keep the same id across retries: saving twice
/// overwrites one document instead of creating a duplicate.
String newDocId() {
  const chars =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  final r = Random.secure();
  return String.fromCharCodes(
    List.generate(20, (_) => chars.codeUnitAt(r.nextInt(chars.length))),
  );
}

/// The records of one kind in one workspace, at
/// `workspaces/{workspaceId}/{codec.collection}/{id}`.
class WorkspaceCollection<T> {
  WorkspaceCollection(
    this._db,
    this.workspaceId,
    this.uid,
    this.codec, {
    this.onLateError,
  });

  final FirebaseFirestore _db;
  final String workspaceId;

  /// The person writing (recorded as `createdBy` on new records).
  final String uid;
  final DocCodec<T> codec;
  final void Function(DataFailure failure)? onLateError;

  CollectionReference<Map<String, dynamic>> get ref => _db
      .collection('workspaces')
      .doc(workspaceId)
      .collection(codec.collection);

  FirebaseFirestore get db => _db;

  /// Every record, live (including changes from other devices), in
  /// [DocCodec.compare] order. Documents that can't be read are skipped
  /// rather than failing the whole list.
  Stream<List<T>> watch() => ref.snapshots().map((snap) {
    final items = <T>[];
    for (final d in snap.docs) {
      try {
        items.add(codec.decode(d.id, d.data()));
      } catch (_) {
        // A malformed document (e.g. written by a newer app version).
      }
    }
    final cmp = codec.compare;
    if (cmp != null) items.sort(cmp);
    return items;
  });

  Map<String, Object?> encodeNew(T item) {
    final now = FieldValue.serverTimestamp();
    return {
      ...codec.encode(item),
      'createdBy': uid,
      'createdAt': now,
      'updatedAt': now,
    };
  }

  Map<String, Object?> encodeUpdate(T item) => {
    ...codec.encode(item),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  DocumentReference<Map<String, dynamic>> doc(String id) => ref.doc(id);

  /// Creates [item] under its own id (see [newDocId]).
  Future<WriteOutcome> add(T item) => commitWrite(
    doc(codec.idOf(item)).set(encodeNew(item)),
    onLateError: onLateError,
  );

  /// Saves every field of an existing [item].
  Future<WriteOutcome> update(T item) => commitWrite(
    doc(codec.idOf(item)).update(encodeUpdate(item)),
    onLateError: onLateError,
  );

  /// Changes only [fields] of the record [id].
  Future<WriteOutcome> patch(String id, Map<String, Object?> fields) =>
      commitWrite(
        doc(id).update({...fields, 'updatedAt': FieldValue.serverTimestamp()}),
        onLateError: onLateError,
      );

  Future<WriteOutcome> delete(String id) =>
      commitWrite(doc(id).delete(), onLateError: onLateError);
}

// ---------------------------------------------------------------------------
// Reading documents safely
// ---------------------------------------------------------------------------

/// Typed reads from a document map, with sensible values for missing or
/// mistyped fields (documents can be older or newer than this app).
extension type DocData(Map<String, dynamic> d) {
  String str(String key, [String fallback = '']) {
    final v = d[key];
    return v is String ? v : fallback;
  }

  String? strOrNull(String key) {
    final v = d[key];
    return v is String && v.trim().isNotEmpty ? v : null;
  }

  double dbl(String key, [double fallback = 0]) {
    final v = d[key];
    return v is num ? v.toDouble() : fallback;
  }

  double? dblOrNull(String key) {
    final v = d[key];
    return v is num ? v.toDouble() : null;
  }

  int integer(String key, [int fallback = 0]) {
    final v = d[key];
    return v is num ? v.round() : fallback;
  }

  int? intOrNull(String key) {
    final v = d[key];
    return v is num ? v.round() : null;
  }

  bool flag(String key, [bool fallback = false]) {
    final v = d[key];
    return v is bool ? v : fallback;
  }

  DateTime? dateOrNull(String key) {
    final v = d[key];
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    return null;
  }

  /// A date field; records always have one, so a missing value falls back
  /// to the creation time, then to now (a pending server timestamp).
  DateTime date(String key) =>
      dateOrNull(key) ?? dateOrNull('createdAt') ?? DateTime.now();

  List<String> strings(String key) => [
    for (final v in (d[key] as List?) ?? const []) '$v',
  ];

  T enumOf<T extends Enum>(String key, List<T> values, T fallback) {
    final name = d[key];
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }
}

/// A date for storing.
Timestamp ts(DateTime d) => Timestamp.fromDate(d);
