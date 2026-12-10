// "Delete account": the Firestore clean-up, the sign-in steps around it,
// and the screen that runs them.
import 'package:cloud_firestore/cloud_firestore.dart' hide Transaction;
import 'package:flutter/material.dart';
import 'package:flutter_agricultural_app/core/router/routes.dart';
import 'package:flutter_agricultural_app/data/firestore/account_deletion.dart';
import 'package:flutter_agricultural_app/data/firestore/market_repository.dart';
import 'package:flutter_agricultural_app/data/models/models.dart';
import 'package:flutter_agricultural_app/features/auth/welcome_screen.dart';
import 'package:flutter_agricultural_app/state/account_state.dart';
import 'package:flutter_agricultural_app/state/auth_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

const _bob = AuthUser(
  uid: 'uid-bob',
  email: 'bob@example.com',
  displayName: 'Bob Khan',
  emailVerified: true,
  providerIds: {'password'},
);

String get _alice => testFarmer.uid;

Map<String, Object?> _listing(String id, String sellerId) => {
  ...MarketRepository.encodeListing(
    Product(
      id: id,
      title: 'Wheat, cleaned and bagged',
      categoryId: 'grains',
      price: 4000,
      unit: '40 kg',
      quantity: 50,
      sellerId: sellerId,
      sellerName: 'Seller',
      location: 'Okara',
      image: 'assets/images/crop_wheat.jpg',
      description: '',
      postedAt: Clock.now(),
    ),
  ),
  'createdAt': Timestamp.now(),
  'updatedAt': Timestamp.now(),
};

Map<String, Object?> _offer(String fromUid) => {
  'fromUid': fromUid,
  'fromName': 'Someone',
  'fromPhone': '0300 0000000',
  'price': 3900,
  'quantity': 10,
  'at': Timestamp.now(),
};

/// Alice (the test farmer) and Bob, each with a profile, a workspace,
/// records, marketplace posts, offers on each other's posts and feedback.
Future<FakeFirebaseFirestore> _twoAccounts() async {
  final db = FakeFirebaseFirestore();
  await seedAccount(db, testFarmer);
  await seedAccount(db, _bob);
  for (final uid in [_alice, _bob.uid]) {
    await db.doc('workspaces/$uid/transactions/t1').set({'amount': -500});
    await db.doc('workspaces/$uid/attendance/2026-12-01').set({'marks': {}});
    await db.doc('feedback/fb-$uid').set({'uid': uid, 'message': 'Hello'});
  }
  await db.doc('listings/alice-l').set(_listing('alice-l', _alice));
  await db.doc('listings/alice-l/offers/${_bob.uid}').set(_offer(_bob.uid));
  await db.doc('listings/bob-l').set(_listing('bob-l', _bob.uid));
  await db.doc('listings/bob-l/offers/$_alice').set(_offer(_alice));
  await db.doc('listings/bob-l/offers/uid-carol').set(_offer('uid-carol'));
  await db.doc('buyerRequests/alice-r').set({'buyerId': _alice, 'open': true});
  await db
      .doc('buyerRequests/alice-r/offers/${_bob.uid}')
      .set(_offer(_bob.uid));
  return db;
}

Future<bool> _exists(FirebaseFirestore db, String path) async =>
    (await db.doc(path).get()).exists;

Future<int> _count(FirebaseFirestore db, String path) async =>
    (await db.collection(path).get()).size;

ProviderContainer _container(FakeAuthRepository auth, FirebaseFirestore db) {
  final c = ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      firestoreProvider.overrideWithValue(db),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('AccountDeletion', () {
    test('removes everything the account stored, and nothing else', () async {
      final db = await _twoAccounts();
      await AccountDeletion(db, _alice).run();

      // Alice's profile, workspace and records.
      expect(await _exists(db, 'users/$_alice'), isFalse);
      expect(await _exists(db, 'workspaces/$_alice'), isFalse);
      for (final c in AccountDeletion.workspaceCollections) {
        expect(await _count(db, 'workspaces/$_alice/$c'), 0, reason: c);
      }
      // Her posts, with the offers others sent on them.
      expect(await _exists(db, 'listings/alice-l'), isFalse);
      expect(await _count(db, 'listings/alice-l/offers'), 0);
      expect(await _exists(db, 'buyerRequests/alice-r'), isFalse);
      expect(await _count(db, 'buyerRequests/alice-r/offers'), 0);
      // The offer she sent on Bob's listing, and her feedback.
      expect(await _exists(db, 'listings/bob-l/offers/$_alice'), isFalse);
      expect(await _exists(db, 'feedback/fb-$_alice'), isFalse);

      // Bob keeps everything, including Carol's offer on his listing.
      expect(await _exists(db, 'users/${_bob.uid}'), isTrue);
      expect(await _exists(db, 'workspaces/${_bob.uid}'), isTrue);
      expect(await _count(db, 'workspaces/${_bob.uid}/farms'), isPositive);
      expect(await _count(db, 'workspaces/${_bob.uid}/transactions'), 1);
      expect(await _exists(db, 'listings/bob-l'), isTrue);
      expect(await _exists(db, 'listings/bob-l/offers/uid-carol'), isTrue);
      expect(await _exists(db, 'feedback/fb-${_bob.uid}'), isTrue);
    });

    test('can run again after a partial run', () async {
      final db = await _twoAccounts();
      await AccountDeletion(db, _alice).run();
      await AccountDeletion(db, _alice).run();
      expect(await _exists(db, 'users/$_alice'), isFalse);
    });

    test('deletes collections larger than one batch', () async {
      final db = FakeFirebaseFirestore();
      await seedAccount(db, testFarmer);
      for (var i = 0; i < AccountDeletion.batchSize + 25; i++) {
        await db.doc('workspaces/$_alice/activities/a$i').set({'n': i});
      }
      await AccountDeletion(db, _alice).run();
      expect(await _count(db, 'workspaces/$_alice/activities'), 0);
    });
  });

  group('AuthNotifier.deleteAccount', () {
    test('a wrong password deletes nothing', () async {
      final db = await _twoAccounts();
      final auth = FakeAuthRepository(signedInAs: testFarmer);
      final c = _container(auth, db);
      var ranDataStep = false;
      await expectLater(
        c
            .read(authProvider.notifier)
            .deleteAccount(
              password: 'not-it',
              deleteData: () async => ranDataStep = true,
            ),
        throwsA(isA<AuthFailure>()),
      );
      expect(ranDataStep, isFalse);
      expect(auth.deletedUids, isEmpty);
      expect(c.read(authProvider).status, AuthStatus.signedIn);
    });

    test('keeps the account when removing the data fails', () async {
      final auth = FakeAuthRepository(signedInAs: testFarmer);
      final c = _container(auth, FakeFirebaseFirestore());
      await expectLater(
        c
            .read(authProvider.notifier)
            .deleteAccount(
              password: 'Harvest2026',
              deleteData: () async => throw const DataFailure(
                DataErrorKind.unavailable,
                'Offline.',
              ),
            ),
        throwsA(isA<DataFailure>()),
      );
      expect(auth.deletedUids, isEmpty);
      expect(c.read(authProvider).status, AuthStatus.signedIn);
    });

    test('confirms, removes the data, then deletes the sign-in', () async {
      final auth = FakeAuthRepository(signedInAs: testFarmer);
      final c = _container(auth, FakeFirebaseFirestore());
      await c
          .read(authProvider.notifier)
          .deleteAccount(
            password: 'Harvest2026',
            deleteData: () async => auth.calls.add('deleteData'),
          );
      expect(auth.calls, ['reauthenticate', 'deleteData', 'deleteUser']);
      expect(auth.deletedUids, [_alice]);
      expect(c.read(authProvider).status, AuthStatus.signedOut);
    });

    test('Google accounts confirm with the same Google account', () async {
      const googleUser = AuthUser(
        uid: 'uid-g',
        email: 'g@example.com',
        emailVerified: true,
        providerIds: {'google.com'},
      );
      final auth = FakeAuthRepository(signedInAs: googleUser);
      final c = _container(auth, FakeFirebaseFirestore());
      final n = c.read(authProvider.notifier);
      Future<void> attempt() => n.deleteAccount(deleteData: () async {});

      // Closing the picker is not an error and changes nothing.
      await expectLater(
        attempt(),
        throwsA(
          isA<AuthFailure>().having((f) => f.kind, 'kind', isCancelled),
        ),
      );
      auth.googleAccount = _bob;
      await expectLater(attempt(), throwsA(isA<AuthFailure>()));
      expect(auth.deletedUids, isEmpty);

      auth.googleAccount = googleUser;
      await attempt();
      expect(auth.deletedUids, ['uid-g']);
    });
  });

  group('marketplace clean-up', () {
    test('deleting a listing or request removes its offers too', () async {
      final db = await _twoAccounts();
      final repo = MarketRepository(db, _alice);
      await repo.deleteListing('alice-l');
      await repo.deleteRequest('alice-r');
      expect(await _exists(db, 'listings/alice-l'), isFalse);
      expect(await _count(db, 'listings/alice-l/offers'), 0);
      expect(await _exists(db, 'buyerRequests/alice-r'), isFalse);
      expect(await _count(db, 'buyerRequests/alice-r/offers'), 0);
    });

    test('an offer records who sent it', () async {
      final db = await _twoAccounts();
      await MarketRepository(db, _alice).sendOffer(
        OfferTarget.listing,
        'bob-l',
        Offer(
          id: _alice,
          fromName: 'Aqib',
          price: 4100,
          quantity: 5,
          at: Clock.now(),
        ),
      );
      final sent = await db.doc('listings/bob-l/offers/$_alice').get();
      expect(sent.data()?['fromUid'], _alice);
    });
  });

  testWidgets('Delete account screen removes the account and signs out', (
    tester,
  ) async {
    final db = await _twoAccounts();
    final auth = FakeAuthRepository(signedInAs: testFarmer);
    await pumpApp(tester, Routes.security, auth: auth, firestore: db);
    await tester.pump(const Duration(seconds: 1));

    final tile = find.text('Delete account and data');
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    // Bring it clear of the navigation bar.
    await tester.drag(tile, const Offset(0, -250));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(tile);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('This can\'t be undone'), findsOneWidget);

    // Without the password nothing happens.
    await tester.tap(find.text('Delete my account'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Enter your password to confirm'), findsWidgets);
    expect(auth.deletedUids, isEmpty);

    await tester.enterText(find.byType(TextField).last, 'Harvest2026');
    await tester.tap(find.text('Delete my account'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }

    expect(auth.deletedUids, [_alice]);
    expect(await _exists(db, 'users/$_alice'), isFalse);
    expect(await _exists(db, 'users/${_bob.uid}'), isTrue);
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.text('Your account and farm records were deleted.'), findsOne);
  });
}

const isCancelled = AuthErrorKind.cancelled;
