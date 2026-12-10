// Firestore repositories against an in-memory Firestore: serialisation,
// CRUD, ordering and limits.
import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_agricultural_app/data/catalog/catalog.dart';
import 'package:flutter_agricultural_app/data/firestore/data_failure.dart';
import 'package:flutter_agricultural_app/data/firestore/farm_repository.dart';
import 'package:flutter_agricultural_app/data/firestore/profile_repository.dart';
import 'package:flutter_agricultural_app/data/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

const uid = 'u1';

Farm farm(String id, String name, {List<FieldPlot> fields = const []}) => Farm(
  id: id,
  name: name,
  location: 'Okara, Punjab',
  acres: 20,
  coverImage: Catalog.farmCovers[1],
  fields: fields,
  irrigation: 'Canal',
  soil: 'Loam',
  ownership: 'Leased',
  lat: 30.81,
  lng: 73.45,
);

const plot = FieldPlot(
  id: 'p1',
  name: 'North',
  acres: 5,
  status: FieldStatus.growing,
  crop: Catalog.wheat,
  stage: 'Tillering',
  progress: 0.3,
);

void main() {
  late FakeFirebaseFirestore db;
  late FarmRepository farms;
  late ProfileRepository profiles;

  setUp(() {
    db = FakeFirebaseFirestore();
    farms = FarmRepository(db, uid, uid);
    profiles = ProfileRepository(db, uid);
  });

  group('FarmRepository', () {
    test('a farm survives a save and load unchanged', () async {
      await farms.add(farm('a', 'River Farm', fields: const [plot]));
      final loaded = (await farms.watchAll().first).single;
      expect(loaded.id, 'a');
      expect(loaded.name, 'River Farm');
      expect(loaded.acres, 20);
      expect(loaded.coverImage, Catalog.farmCovers[1]);
      expect(loaded.ownership, 'Leased');
      expect((loaded.lat, loaded.lng), (30.81, 73.45));
      expect(loaded.createdAt, isNotNull);
      final f = loaded.fields.single;
      expect(f.name, 'North');
      expect(f.crop, Catalog.wheat);
      expect(f.status, FieldStatus.growing);
      expect(f.stage, 'Tillering');
    });

    test('stores who created it and server timestamps', () async {
      await farms.add(farm('a', 'River Farm'));
      final raw = (await db.doc('workspaces/$uid/farms/a').get()).data()!;
      expect(raw['createdBy'], uid);
      expect(raw['createdAt'], isA<Timestamp>());
      expect(raw['updatedAt'], isA<Timestamp>());
      expect(raw['fields'], isEmpty);
    });

    test('lists farms oldest first', () async {
      await farms.add(farm('b', 'Second'));
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await farms.add(farm('a', 'Third'));
      await db.doc('workspaces/$uid/farms/c').set({
        ...FarmRepository.encode(farm('c', 'First')),
        'createdAt': Timestamp.fromDate(DateTime(2020)),
      });
      final names = [for (final f in await farms.watchAll().first) f.name];
      expect(names, ['First', 'Second', 'Third']);
    });

    test('updates and deletes', () async {
      await farms.add(farm('a', 'River Farm'));
      var f = (await farms.watchAll().first).single;
      await farms.update(f.copyWith(name: 'River Farm East', acres: 25));
      f = (await farms.watchAll().first).single;
      expect((f.name, f.acres), ('River Farm East', 25));
      await farms.delete('a');
      expect(await farms.watchAll().first, isEmpty);
    });

    test('adds, replaces and removes fields', () async {
      await farms.add(farm('a', 'River Farm'));
      var f = (await farms.watchAll().first).single;
      await farms.upsertField(f, plot);
      f = (await farms.watchAll().first).single;
      expect(f.fields.map((x) => x.name), ['North']);

      await farms.upsertField(
        f,
        const FieldPlot(
          id: 'p1',
          name: 'North Block',
          acres: 6,
          status: FieldStatus.harvesting,
        ),
      );
      f = (await farms.watchAll().first).single;
      expect(f.fields.single.name, 'North Block');
      expect(f.fields.single.crop, isNull);

      await farms.removeField(f, 'p1');
      expect((await farms.watchAll().first).single.fields, isEmpty);
    });

    test('refuses more fields than a farm document may hold', () {
      final full = farm(
        'a',
        'Big',
        fields: [
          for (var i = 0; i < FarmRepository.maxFields; i++)
            FieldPlot(
              id: '$i',
              name: 'F$i',
              acres: 0.1,
              status: FieldStatus.fallow,
            ),
        ],
      );
      expect(() => farms.upsertField(full, plot), throwsA(isA<DataFailure>()));
    });

    test('reads damaged documents without crashing', () {
      final f = FarmRepository.decode('x', {
        'name': 'Odd',
        'cover': 'assets/images/not-bundled.jpg',
        'fields': [
          {'id': 1, 'status': 'flooded', 'cropId': 'durian', 'progress': 3},
          'not a map',
        ],
      });
      expect(f.coverImage, Catalog.farmCovers.first);
      expect(f.acres, 0);
      expect(f.fields.single.status, FieldStatus.fallow);
      expect(f.fields.single.crop, isNull);
      expect(f.fields.single.progress, 1);
    });

    test('new ids never repeat', () {
      final ids = {for (var i = 0; i < 500; i++) farms.newId()};
      expect(ids, hasLength(500));
    });
  });

  group('ProfileRepository', () {
    UserProfile profile() => UserProfile(
      uid: uid,
      workspaceId: uid,
      fullName: 'Sana Tariq',
      email: 'sana@test.dev',
      phone: '+92 300 7654321',
      photo: Uint8List.fromList([1, 2, 3]),
      role: FarmerRole.manager,
      country: 'Pakistan',
      province: 'Sindh',
      city: 'Sukkur',
      language: 'Urdu',
      experience: '5–10 yrs',
      crops: const {'rice', 'wheat'},
      notifications: const {'weather': false, 'finance': true},
      reminderTime: 'Evening',
      channels: const {'Push', 'SMS'},
      units: 'Kanal',
      currency: 'PKR (Rs)',
    );

    test('a new account has no profile', () async {
      expect(await profiles.watch().first, isNull);
    });

    test('finishing setup writes profile, workspace and first farm', () async {
      await profiles.completeSetup(
        profile: profile(),
        firstFarm: farm('ignored', 'River Farm'),
      );
      final p = (await profiles.watch().first)!;
      expect(p.setupComplete, isTrue);
      expect(p.fullName, 'Sana Tariq');
      expect(p.role, FarmerRole.manager);
      expect(p.photo, [1, 2, 3]);
      expect(p.crops, {'rice', 'wheat'});
      expect(p.notifications['weather'], isFalse);
      expect(p.notifications['finance'], isTrue);
      expect(p.notifications['activity'], isTrue, reason: 'defaults kept');
      expect(p.channels, {'Push', 'SMS'});
      expect(p.location, 'Sukkur, Sindh');

      final ws = (await db.doc('workspaces/$uid').get()).data()!;
      expect(ws['ownerId'], uid);
      expect(ws['name'], 'River Farm');

      final saved = await FarmRepository(db, uid, uid).watchAll().first;
      expect(saved.single.name, 'River Farm');
      expect(saved.single.id, isNot('ignored'));
    });

    test('saves edits and can clear the photo', () async {
      await profiles.completeSetup(
        profile: profile(),
        firstFarm: farm('x', 'River Farm'),
      );
      final p = (await profiles.watch().first)!;
      await profiles.save(p.copyWith(city: 'Larkana', clearPhoto: true));
      final q = (await profiles.watch().first)!;
      expect(q.city, 'Larkana');
      expect(q.photo, isNull);
      expect(q.setupComplete, isTrue);
    });
  });

  group('commitWrite', () {
    test('reports a confirmed write as saved', () async {
      expect(await commitWrite(Future.value()), WriteOutcome.saved);
    });

    test(
      'reports an unconfirmed write as queued, then any late error',
      () async {
        final pending = Completer<void>();
        DataFailure? lateError;
        final outcome = await commitWrite(
          pending.future,
          patience: const Duration(milliseconds: 10),
          onLateError: (f) => lateError = f,
        );
        expect(outcome, WriteOutcome.queuedOffline);
        pending.completeError(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(lateError?.kind, DataErrorKind.permissionDenied);
      },
    );

    test('maps Firestore errors to user-ready messages', () async {
      await expectLater(
        commitWrite(
          Future.error(
            FirebaseException(
              plugin: 'cloud_firestore',
              code: 'permission-denied',
            ),
          ),
        ),
        throwsA(
          isA<DataFailure>().having(
            (f) => f.kind,
            'kind',
            DataErrorKind.permissionDenied,
          ),
        ),
      );
      expect(
        DataFailure.fromCode('unavailable').kind,
        DataErrorKind.unavailable,
      );
      expect(DataFailure.fromCode('weird').kind, DataErrorKind.unknown);
    });
  });
}
