import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'data_failure.dart';

/// Removes everything an account stored in Firestore, for "Delete account".
///
/// GrowLedger runs without Cloud Functions, so the device deletes the data
/// itself, through the same security rules as every other write: only the
/// account's own documents can be removed.
///
/// Every step waits for the server. Deletion must never be queued offline,
/// or the sign-in could be gone before the data (and then the rules would
/// refuse the queued deletes). Offline, [run] fails with a [DataFailure]
/// and nothing about the account changes.
///
/// Removed:
/// * `workspaces/{uid}` and every record under it (farms, crops, money,
///   stock, workers, equipment, …);
/// * the account's marketplace listings and buyer requests, with the offers
///   other people sent on them;
/// * offers the account sent on other people's posts;
/// * feedback messages it sent;
/// * the profile, `users/{uid}`.
class AccountDeletion {
  AccountDeletion(this._db, this.uid);

  final FirebaseFirestore _db;
  final String uid;

  /// Every sub-collection of `workspaces/{uid}`.
  static const workspaceCollections = [
    'farms',
    'activities',
    'crops',
    'harvests',
    'transactions',
    'budgets',
    'inventory',
    'stockMovements',
    'purchases',
    'suppliers',
    'workers',
    'attendance',
    'laborPayments',
    'equipment',
    'maintenance',
    'irrigation',
    'priceNotes',
    'savedListings',
    'members',
  ];

  /// Documents removed per request (a batch holds at most 500 writes).
  static const batchSize = 400;
  static const _timeout = Duration(seconds: 30);

  /// Deletes the account's data. Safe to run again after a failure: it
  /// continues with whatever is left.
  Future<void> run() async {
    try {
      final workspace = _db.collection('workspaces').doc(uid);
      for (final c in workspaceCollections) {
        await _deleteAll(workspace.collection(c));
      }
      for (final (collection, owner) in const [
        ('listings', 'sellerId'),
        ('buyerRequests', 'buyerId'),
      ]) {
        final posts = await _get(
          _db.collection(collection).where(owner, isEqualTo: uid),
        );
        for (final post in posts.docs) {
          // Offers first: the rules check the post to allow deleting them.
          await _deleteAll(post.reference.collection('offers'));
          await _commit((b) => b.delete(post.reference));
        }
      }
      await _deleteAll(
        _db.collectionGroup('offers').where('fromUid', isEqualTo: uid),
      );
      await _deleteAll(
        _db.collection('feedback').where('uid', isEqualTo: uid),
      );
      // The profile goes last: while it exists, a failed run can be retried
      // from the app.
      await _commit(
        (b) => b
          ..delete(workspace)
          ..delete(_db.collection('users').doc(uid)),
      );
    } on DataFailure {
      rethrow;
    } on FirebaseException catch (e) {
      if (e.code == 'failed-precondition') {
        // A query needs an index the server doesn't have yet.
        throw const DataFailure(
          DataErrorKind.unknown,
          'Account deletion isn\'t fully set up on the server yet. Nothing '
          'was signed out; please try again later or contact support.',
        );
      }
      throw DataFailure.from(e);
    } catch (e) {
      throw DataFailure.from(e);
    }
  }

  Future<void> _deleteAll(Query<Map<String, dynamic>> query) async {
    // Bounded, so a server that keeps answering with documents it refuses
    // to delete can't loop forever.
    for (var round = 0; round < 10000; round++) {
      final snap = await _get(query.limit(batchSize));
      if (snap.docs.isEmpty) return;
      await _commit((b) {
        for (final d in snap.docs) {
          b.delete(d.reference);
        }
      });
      if (snap.docs.length < batchSize) return;
    }
  }

  Future<QuerySnapshot<Map<String, dynamic>>> _get(
    Query<Map<String, dynamic>> query,
  ) => query.get(const GetOptions(source: Source.server)).timeout(_timeout);

  Future<void> _commit(void Function(WriteBatch b) build) {
    final batch = _db.batch();
    build(batch);
    return batch.commit().timeout(_timeout);
  }
}
