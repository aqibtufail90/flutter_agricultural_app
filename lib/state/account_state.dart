import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/firestore/account_deletion.dart';
import '../data/firestore/data_failure.dart';
import '../data/firestore/farm_repository.dart';
import '../data/firestore/profile_repository.dart';
import '../data/models/models.dart';
import 'auth_state.dart';

export '../data/firestore/data_failure.dart';

/// The Firestore instance. Overridden with an in-memory fake in tests.
final firestoreProvider = Provider<FirebaseFirestore>(
  (ref) => FirebaseFirestore.instance,
);

/// Shows app-wide messages, such as a write the server rejected after it was
/// saved offline (no screen is waiting for it any more).
final appMessengerKey = GlobalKey<ScaffoldMessengerState>();

void reportLateWriteError(DataFailure failure) {
  appMessengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('A change couldn\'t be saved. ${failure.message}'),
      ),
    );
}

/// The signed-in account's uid, or null when signed out or unverified.
final signedInUidProvider = Provider<String?>((ref) {
  final session = ref.watch(authProvider);
  return session.status == AuthStatus.signedIn ? session.user?.uid : null;
});

// -----------------------------------------------------------------------------
// Profile
// -----------------------------------------------------------------------------

final profileRepositoryProvider = Provider<ProfileRepository?>((ref) {
  final uid = ref.watch(signedInUidProvider);
  if (uid == null) return null;
  return ProfileRepository(
    ref.watch(firestoreProvider),
    uid,
    onLateError: reportLateWriteError,
  );
});

/// The stored profile: null when signed out or setup was never finished.
final profileProvider = StreamProvider<UserProfile?>((ref) {
  final repo = ref.watch(profileRepositoryProvider);
  return repo == null ? Stream.value(null) : repo.watch();
});

/// The profile to show on screen. Until the stored one has loaded (or
/// during setup) it falls back to the account's own name and email, never
/// to made-up details.
final currentProfileProvider = Provider<UserProfile>((ref) {
  final stored = ref.watch(profileProvider).value;
  if (stored != null) return stored;
  final user = ref.watch(authProvider.select((s) => s.user));
  final uid = user?.uid ?? '';
  return UserProfile(
    uid: uid,
    workspaceId: uid,
    fullName: user?.preferredName ?? '',
    email: user?.email ?? '',
  );
});

/// Where the signed-in account stands, for routing.
enum AccountStatus {
  /// Not signed in (or not verified): nothing to load.
  none,

  /// Waiting for the profile from Firestore.
  loading,

  /// Signed in, but farm setup was never finished.
  needsSetup,
  ready,

  /// The profile couldn't be loaded (e.g. offline on a new device).
  unavailable,
}

/// True while the account is being deleted. Its profile disappears before
/// the sign-in does; meanwhile the account counts as loading, so the router
/// doesn't send the user into farm setup.
class AccountClosingNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool closing) => state = closing;
}

final accountClosingProvider = NotifierProvider<AccountClosingNotifier, bool>(
  AccountClosingNotifier.new,
);

/// Deletes the signed-in account's Firestore data (see [AccountDeletion]).
final accountDeletionProvider = Provider<AccountDeletion?>((ref) {
  final uid = ref.watch(signedInUidProvider);
  if (uid == null) return null;
  return AccountDeletion(ref.watch(firestoreProvider), uid);
});

final accountStatusProvider = Provider<AccountStatus>((ref) {
  if (ref.watch(signedInUidProvider) == null) return AccountStatus.none;
  if (ref.watch(accountClosingProvider)) return AccountStatus.loading;
  final profile = ref.watch(profileProvider);
  if (profile.hasValue) {
    return profile.value?.setupComplete == true
        ? AccountStatus.ready
        : AccountStatus.needsSetup;
  }
  return profile.hasError ? AccountStatus.unavailable : AccountStatus.loading;
});

// -----------------------------------------------------------------------------
// Farms
// -----------------------------------------------------------------------------

/// The workspace the user works in (their own, until sharing arrives).
final workspaceIdProvider = Provider<String?>((ref) {
  final uid = ref.watch(signedInUidProvider);
  if (uid == null) return null;
  return ref.watch(profileProvider.select((p) => p.value?.workspaceId)) ?? uid;
});

final farmRepositoryProvider = Provider<FarmRepository?>((ref) {
  final uid = ref.watch(signedInUidProvider);
  final ws = ref.watch(workspaceIdProvider);
  if (uid == null || ws == null) return null;
  return FarmRepository(
    ref.watch(firestoreProvider),
    ws,
    uid,
    onLateError: reportLateWriteError,
  );
});

/// Shorthand for screens that only act when signed in.
extension RequireRepository<T> on T? {
  T get orSignedOut {
    final v = this;
    if (v == null) {
      throw const DataFailure(
        DataErrorKind.permissionDenied,
        'You\'re signed out. Sign in again to continue.',
      );
    }
    return v;
  }
}
