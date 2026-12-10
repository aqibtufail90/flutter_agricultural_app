import 'package:cloud_firestore/cloud_firestore.dart'
    show FieldValue, WriteBatch;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/firestore/codecs.dart';
import '../data/firestore/workspace_collection.dart';
import 'account_state.dart';

export '../data/firestore/workspace_collection.dart' show newDocId;

/// Tells the user a change wasn't saved (the rules or the server refused).
void reportWriteError(DataFailure failure) {
  appMessengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text('Couldn\'t save. ${failure.message}')),
    );
}

/// Everything a screen needs for one kind of record in the signed-in
/// workspace:
///
/// * [list]: the records, live (empty while loading or signed out); its
///   notifier adds, replaces, patches and removes them in Firestore.
/// * [stream]: the same as an AsyncValue, for loading and error states.
/// * [repo]: direct access for batched writes.
///
/// There is one listener per collection for the whole session (records are
/// used across many screens); it closes on sign-out.
class CollectionSpec<T> {
  CollectionSpec(this.codec);

  final DocCodec<T> codec;

  late final repo = Provider<WorkspaceCollection<T>?>((ref) {
    final uid = ref.watch(signedInUidProvider);
    final ws = ref.watch(workspaceIdProvider);
    if (uid == null || ws == null) return null;
    return WorkspaceCollection<T>(
      ref.watch(firestoreProvider),
      ws,
      uid,
      codec,
      onLateError: reportLateWriteError,
    );
  });

  late final stream = StreamProvider<List<T>>((ref) {
    final r = ref.watch(repo);
    return r == null ? Stream.value(<T>[]) : r.watch();
  });

  late final list = NotifierProvider<FirestoreListNotifier<T>, List<T>>(
    () => FirestoreListNotifier<T>(this),
  );
}

/// The live records of a [CollectionSpec], with writes that go to
/// Firestore. The list updates from Firestore's local cache straight away,
/// so screens change instantly (also offline) and sync later.
///
/// Write methods never throw: a refused write is shown to the user and the
/// result is null.
class FirestoreListNotifier<T> extends Notifier<List<T>> {
  FirestoreListNotifier(this.spec);

  final CollectionSpec<T> spec;

  @override
  List<T> build() => ref.watch(spec.stream).value ?? const [];

  WorkspaceCollection<T> get _repo => ref.read(spec.repo).orSignedOut;

  Future<WriteOutcome?> add(T item) => _guard(() => _repo.add(item));

  Future<WriteOutcome?> replace(T item) => _guard(() => _repo.update(item));

  Future<WriteOutcome?> patch(String id, Map<String, Object?> fields) =>
      _guard(() => _repo.patch(id, fields));

  Future<WriteOutcome?> remove(String id) => _guard(() => _repo.delete(id));

  Future<WriteOutcome?> _guard(Future<WriteOutcome> Function() write) async {
    try {
      return await write();
    } on DataFailure catch (e) {
      reportWriteError(e);
      return null;
    }
  }
}

/// Several writes that must succeed or fail together (e.g. a stock
/// movement and the item's new quantity).
class BatchOps {
  BatchOps._(this._ref, this._batch);

  final Ref _ref;
  final WriteBatch _batch;

  WorkspaceCollection<T> _repo<T>(CollectionSpec<T> spec) =>
      _ref.read(spec.repo).orSignedOut;

  void add<T>(CollectionSpec<T> spec, T item) {
    final r = _repo(spec);
    _batch.set(r.doc(spec.codec.idOf(item)), r.encodeNew(item));
  }

  void update<T>(CollectionSpec<T> spec, T item) {
    final r = _repo(spec);
    _batch.update(r.doc(spec.codec.idOf(item)), r.encodeUpdate(item));
  }

  void patch<T>(CollectionSpec<T> spec, String id, Map<String, Object?> f) {
    _batch.update(_repo(spec).doc(id), {
      ...f,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  void delete<T>(CollectionSpec<T> spec, String id) =>
      _batch.delete(_repo(spec).doc(id));
}

class DataWriter {
  DataWriter(this._ref);

  final Ref _ref;

  /// Commits the writes [build] adds as one atomic batch. Never throws: a
  /// refused batch is shown to the user and the result is null.
  Future<WriteOutcome?> batch(void Function(BatchOps b) build) async {
    try {
      final b = _ref.read(firestoreProvider).batch();
      build(BatchOps._(_ref, b));
      return await commitWrite(b.commit(), onLateError: reportLateWriteError);
    } on DataFailure catch (e) {
      reportWriteError(e);
      return null;
    }
  }
}

final dataWriterProvider = Provider<DataWriter>((ref) => DataWriter(ref));

// ---------------------------------------------------------------------------
// The workspace's collections
// ---------------------------------------------------------------------------

final activitiesData = CollectionSpec(Codecs.activities);
final cropsData = CollectionSpec(Codecs.crops);
final harvestsData = CollectionSpec(Codecs.harvests);
final transactionsData = CollectionSpec(Codecs.transactions);
final budgetsData = CollectionSpec(Codecs.budgets);
final inventoryData = CollectionSpec(Codecs.inventory);
final stockMovementsData = CollectionSpec(Codecs.stockMovements);
final purchasesData = CollectionSpec(Codecs.purchases);
final suppliersData = CollectionSpec(Codecs.suppliers);
final workersData = CollectionSpec(Codecs.workers);
final laborPaymentsData = CollectionSpec(Codecs.laborPayments);
final equipmentData = CollectionSpec(Codecs.equipment);
final maintenanceData = CollectionSpec(Codecs.maintenance);
final irrigationData = CollectionSpec(Codecs.irrigation);
final priceNotesData = CollectionSpec(Codecs.priceNotes);
final savedListingsData = CollectionSpec(Codecs.savedListings);
