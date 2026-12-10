import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_agricultural_app/data/auth/auth_user.dart';
import 'package:flutter_agricultural_app/data/firestore/farm_repository.dart';
import 'package:flutter_agricultural_app/data/firestore/profile_repository.dart';
import 'package:flutter_agricultural_app/data/firestore/workspace_collection.dart';
import 'package:flutter_agricultural_app/data/location/location_service.dart';
import 'package:flutter_agricultural_app/data/models/models.dart';

import 'fixtures/test_farms.dart';

export 'package:fake_cloud_firestore/fake_cloud_firestore.dart';

export 'fixtures/test_farms.dart';

/// The finished profile used for [user] in tests (test fixture only; the app
/// itself never seeds data).
UserProfile fixtureProfile(AuthUser user) => UserProfile(
  uid: user.uid,
  workspaceId: user.uid,
  fullName: user.preferredName,
  email: user.email ?? '',
  phone: '+92 300 1234567',
  role: FarmerRole.owner,
  country: 'Pakistan',
  province: 'Punjab',
  city: 'Sahiwal',
  experience: '10+ yrs',
  crops: const {'wheat', 'sugarcane', 'maize'},
  setupComplete: true,
);

/// Writes a finished profile, its workspace and [farms] for [user], as
/// completing farm setup would.
Future<void> seedAccount(
  FirebaseFirestore db,
  AuthUser user, {
  List<Farm> farms = testFarms,
}) async {
  final uid = user.uid;
  final now = FieldValue.serverTimestamp();
  await db.doc('users/$uid').set({
    ...ProfileRepository.encode(fixtureProfile(user)),
    'workspaceId': uid,
    'createdAt': now,
    'updatedAt': now,
  });
  await db.doc('workspaces/$uid').set({
    'name': farms.isEmpty ? 'Farm' : farms.first.name,
    'ownerId': uid,
    'createdAt': now,
    'updatedAt': now,
  });
  for (final f in farms) {
    await FarmRepository.collection(
      db,
      uid,
    ).doc(f.id).set(FarmRepository.encodeNew(f, createdBy: uid));
  }
}

/// Writes [item] to [user]'s workspace exactly as the app would (test
/// fixtures only).
Future<void> seedRecord<T>(
  FirebaseFirestore db,
  AuthUser user,
  DocCodec<T> codec,
  T item,
) => WorkspaceCollection<T>(db, user.uid, user.uid, codec)
    .doc(codec.idOf(item))
    .set(WorkspaceCollection<T>(db, user.uid, user.uid, codec).encodeNew(item));

/// A location service that answers instantly: [access] is the permission
/// state before asking, [afterRequest] the answer to the system prompt, and
/// positions are [fix] (or [failure] is thrown).
class FakeLocationService extends LocationService {
  FakeLocationService({
    this.fix,
    this.failure,
    this.access = LocationAccess.granted,
    LocationAccess? afterRequest,
  }) : afterRequest = afterRequest ?? access;

  final PlaceFix? fix;
  final LocationFailure? failure;
  LocationAccess access;
  final LocationAccess afterRequest;

  /// How many times the system prompt was shown.
  int prompts = 0;
  int settingsOpened = 0;
  int positionReads = 0;

  static const sahiwal = PlaceFix(
    lat: 30.6682,
    lng: 73.1114,
    label: 'Sahiwal, Punjab',
  );

  @override
  Future<LocationAccess> checkAccess() async => access;

  @override
  Future<LocationAccess> requestAccess() async {
    if (access == LocationAccess.denied) {
      prompts++;
      access = afterRequest;
    }
    return access;
  }

  Future<PlaceFix> _read() async {
    final a = await requestAccess();
    if (a != LocationAccess.granted) throw LocationFailure.forAccess(a);
    positionReads++;
    if (failure != null) throw failure!;
    return fix ?? sahiwal;
  }

  @override
  Future<PlaceFix> current() => _read();

  @override
  Future<PlaceFix> approximate() => _read();

  @override
  Future<void> openSettings(LocationFailure failure) async => settingsOpened++;
}
