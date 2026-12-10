import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

enum DataErrorKind {
  /// The rules refused the request: no access, or invalid data.
  permissionDenied,

  /// The server can't be reached right now.
  unavailable,

  /// The document no longer exists (e.g. deleted on another device).
  notFound,

  /// Two devices changed the same thing at once; retrying usually works.
  conflict,

  /// The account or app hit a Firestore quota.
  quota,
  unknown,
}

/// A Firestore error in terms the UI can show. [message] is user-ready.
class DataFailure implements Exception {
  const DataFailure(this.kind, this.message);

  final DataErrorKind kind;
  final String message;

  factory DataFailure.from(Object error) {
    if (error is DataFailure) return error;
    if (error is FirebaseException) return DataFailure.fromCode(error.code);
    if (error is TimeoutException) {
      return const DataFailure(
        DataErrorKind.unavailable,
        'The server is taking too long to answer. Check your connection and try again.',
      );
    }
    return const DataFailure(
      DataErrorKind.unknown,
      'Something went wrong. Please try again.',
    );
  }

  factory DataFailure.fromCode(String code) => switch (code) {
    'permission-denied' || 'unauthenticated' => const DataFailure(
      DataErrorKind.permissionDenied,
      'You don\'t have permission to do that. If you were just added to a farm, sign out and back in.',
    ),
    'unavailable' || 'deadline-exceeded' => const DataFailure(
      DataErrorKind.unavailable,
      'You\'re offline or the server can\'t be reached. Check your connection and try again.',
    ),
    'not-found' => const DataFailure(
      DataErrorKind.notFound,
      'This item no longer exists. It may have been removed on another device.',
    ),
    'aborted' || 'failed-precondition' || 'already-exists' => const DataFailure(
      DataErrorKind.conflict,
      'This was changed somewhere else at the same time. Please try again.',
    ),
    'resource-exhausted' => const DataFailure(
      DataErrorKind.quota,
      'GrowLedger is busy right now. Please try again in a few minutes.',
    ),
    _ => const DataFailure(
      DataErrorKind.unknown,
      'Something went wrong. Please try again.',
    ),
  };

  @override
  String toString() => 'DataFailure($kind): $message';
}

/// How a write finished.
enum WriteOutcome {
  /// The server confirmed it.
  saved,

  /// Saved on this device; Firestore sends it when the connection returns.
  queuedOffline,
}

/// Waits for [write] to reach the server, but no longer than [patience].
///
/// Firestore applies a write to the local cache immediately and resolves the
/// future only when the server confirms it, which never happens offline.
/// Waiting longer than [patience] means the change is queued on the device:
/// screens update straight away and it syncs later. A rejection that arrives
/// after that is reported to [onLateError].
Future<WriteOutcome> commitWrite(
  Future<void> write, {
  Duration patience = const Duration(seconds: 6),
  void Function(DataFailure failure)? onLateError,
}) async {
  try {
    await write.timeout(patience);
    return WriteOutcome.saved;
  } on TimeoutException {
    unawaited(
      write.catchError((Object e) => onLateError?.call(DataFailure.from(e))),
    );
    return WriteOutcome.queuedOffline;
  } catch (e) {
    throw DataFailure.from(e);
  }
}
