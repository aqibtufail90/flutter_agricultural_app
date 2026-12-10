import 'dart:async';

import 'package:flutter_agricultural_app/core/router/auth_guard.dart';
import 'package:flutter_agricultural_app/core/router/routes.dart';
import 'package:flutter_agricultural_app/data/auth/auth_failure.dart';
import 'package:flutter_agricultural_app/data/auth/auth_repository.dart';
import 'package:flutter_agricultural_app/data/auth/auth_user.dart';

/// Verified email/password account used when a test needs someone signed in.
const testFarmer = AuthUser(
  uid: 'uid-farmer',
  email: 'aqib.hussain@example.com',
  displayName: 'Aqib Hussain',
  emailVerified: true,
  providerIds: {'password'},
);

/// Same account before the email address was confirmed.
const unverifiedFarmer = AuthUser(
  uid: 'uid-farmer',
  email: 'aqib.hussain@example.com',
  displayName: 'Aqib Hussain',
  providerIds: {'password'},
);

/// In-memory stand-in for Firebase Authentication, for tests only.
///
/// Behaves like a Firebase project with email-enumeration protection on:
/// wrong passwords and unknown emails both fail with `invalid-credential`.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AuthUser? signedInAs, String password = 'Harvest2026'})
    : _user = signedInAs {
    if (signedInAs?.email case final email?) {
      _accounts[email] = (password: password, user: signedInAs!);
    }
  }

  /// Who is signed in for a test that opens [location] directly: nobody on
  /// public screens, an unverified user on the verify screen, else a
  /// verified farmer.
  factory FakeAuthRepository.forLocation(String location) {
    final path = Uri.parse(location).path;
    if (path == Routes.splash || publicRoutes.contains(path)) {
      return FakeAuthRepository();
    }
    if (path == Routes.verifyEmail) {
      return FakeAuthRepository(signedInAs: unverifiedFarmer);
    }
    return FakeAuthRepository(signedInAs: testFarmer);
  }

  AuthUser? _user;
  final _changes = StreamController<AuthUser?>.broadcast(sync: true);
  final _accounts = <String, ({String password, AuthUser user})>{};

  /// Thrown by the next call instead of doing anything, then cleared.
  AuthFailure? nextFailure;

  /// When set, every call waits for it, so tests can see loading states
  /// and tap buttons again while a request is in flight.
  Completer<void>? gate;

  /// The account the Google picker returns; null means the user cancels.
  AuthUser? googleAccount;

  /// Marks the email as verified on the "server"; picked up on reload.
  bool verifiedOnServer = false;

  final calls = <String>[];
  final verificationEmailsTo = <String>[];
  final resetEmailsTo = <String>[];

  /// Accounts registered in this fake project, keyed by email.
  Map<String, ({String password, AuthUser user})> get accounts => _accounts;

  void addAccount(AuthUser user, {required String password}) =>
      _accounts[user.email!] = (password: password, user: user);

  Future<void> _step(String name) async {
    calls.add(name);
    await gate?.future;
    final failure = nextFailure;
    if (failure != null) {
      nextFailure = null;
      throw failure;
    }
  }

  void _emit(AuthUser? user) {
    _user = user;
    _changes.add(user);
  }

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> userChanges() => _changes.stream;

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await _step('signInWithEmail');
    final account = _accounts[email];
    if (account == null || account.password != password) {
      throw AuthFailure.fromFirebaseCode('invalid-credential');
    }
    _emit(account.user);
  }

  @override
  Future<void> signUpWithEmail({
    required String fullName,
    required String email,
    required String password,
  }) async {
    await _step('signUpWithEmail');
    if (_accounts.containsKey(email)) {
      throw AuthFailure.fromFirebaseCode('email-already-in-use');
    }
    // Firebase signs the new user in before the profile name is saved.
    final created = AuthUser(
      uid: 'uid-${_accounts.length + 1}',
      email: email,
      providerIds: const {'password'},
    );
    _accounts[email] = (password: password, user: created);
    _emit(created);
    final named = AuthUser(
      uid: created.uid,
      email: email,
      displayName: fullName,
      providerIds: const {'password'},
    );
    _accounts[email] = (password: password, user: named);
    _emit(named);
  }

  @override
  Future<bool> signInWithGoogle() async {
    await _step('signInWithGoogle');
    final account = googleAccount;
    if (account == null) throw AuthFailure.cancelled;
    final isNew = !_accounts.containsKey(account.email);
    _accounts[account.email!] = (password: '', user: account);
    _emit(account);
    return isNew;
  }

  @override
  Future<void> sendEmailVerification() async {
    await _step('sendEmailVerification');
    final email = _user?.email;
    if (email == null) throw AuthFailure.fromFirebaseCode('user-token-expired');
    verificationEmailsTo.add(email);
  }

  @override
  Future<AuthUser?> reloadUser() async {
    await _step('reloadUser');
    final user = _user;
    if (user == null || !verifiedOnServer) return user;
    final verified = AuthUser(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      emailVerified: true,
      providerIds: user.providerIds,
    );
    _accounts[user.email!] = (
      password: _accounts[user.email!]?.password ?? '',
      user: verified,
    );
    _user = verified;
    return verified;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    await _step('sendPasswordResetEmail');
    // Like Firebase with enumeration protection: succeeds for any address.
    resetEmailsTo.add(email);
  }

  @override
  Future<void> changePassword({
    required String current,
    required String next,
  }) async {
    await _step('changePassword');
    final email = _user?.email;
    final account = email == null ? null : _accounts[email];
    if (account == null || account.password != current) {
      throw AuthFailure.fromFirebaseCode('wrong-password');
    }
    _accounts[email!] = (password: next, user: account.user);
  }

  @override
  Future<void> reauthenticate({String? password}) async {
    await _step('reauthenticate');
    final email = _user?.email;
    final account = email == null ? null : _accounts[email];
    if (password != null) {
      if (account == null || account.password != password) {
        throw AuthFailure.fromFirebaseCode('wrong-password');
      }
      return;
    }
    // Google: the picker returns [googleAccount]; null means cancelled.
    final picked = googleAccount;
    if (picked == null) throw AuthFailure.cancelled;
    if (picked.uid != _user?.uid) {
      throw AuthFailure.fromFirebaseCode('user-mismatch');
    }
  }

  /// Uids of the accounts deleted through [deleteUser].
  final deletedUids = <String>[];

  @override
  Future<void> deleteUser() async {
    await _step('deleteUser');
    final user = _user;
    if (user == null) return;
    deletedUids.add(user.uid);
    _accounts.removeWhere((_, a) => a.user.uid == user.uid);
    _emit(null);
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    _emit(null);
  }
}
