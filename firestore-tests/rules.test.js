// Security-rule tests, run against the Firestore emulator:
//   cd firestore-tests && npm install
//   firebase emulators:exec --only firestore "npm --prefix firestore-tests test"
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Bytes,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  collection,
  serverTimestamp,
  setDoc,
  updateDoc,
  writeBatch,
  Timestamp,
  setLogLevel,
} from 'firebase/firestore';

// Refused writes are expected here; keep the output readable.
setLogLevel('silent');

let env;

const ALICE = 'alice-uid';
const BOB = 'bob-uid';

/** Firestore for a signed-in user (email verified unless told otherwise). */
const as = (uid, { verified = true } = {}) =>
  env.authenticatedContext(uid, { email_verified: verified }).firestore();

const profile = (uid, extra = {}) => ({
  fullName: 'Alice Farmer',
  email: 'alice@test.dev',
  role: 'owner',
  country: 'Pakistan',
  province: 'Punjab',
  city: 'Okara',
  crops: ['wheat'],
  notifications: { weather: true },
  workspaceId: uid,
  setupComplete: true,
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...extra,
});

const farm = (uid, extra = {}) => ({
  name: 'River Farm',
  location: 'Okara, Punjab',
  acres: 25,
  irrigation: 'Canal',
  soil: 'Loam',
  ownership: 'Owned',
  cover: 'assets/images/farm_cover.jpg',
  lat: 30.8,
  lng: 73.4,
  fields: [],
  createdBy: uid,
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...extra,
});

/** Writes data bypassing the rules (test setup only). */
async function seed(path, data) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), path), data);
  });
}

const now = () => Timestamp.now();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-growledger-rules',
    firestore: {
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
    },
  });
});

beforeEach(() => env.clearFirestore());
after(() => env.cleanup());

describe('users/{uid}', () => {
  test('a user can create and read their own profile', async () => {
    const db = as(ALICE);
    await assertSucceeds(setDoc(doc(db, `users/${ALICE}`), profile(ALICE)));
    await assertSucceeds(getDoc(doc(db, `users/${ALICE}`)));
  });

  test("nobody can read or write someone else's profile", async () => {
    await seed(`users/${ALICE}`, { ...profile(ALICE), createdAt: now(), updatedAt: now() });
    const bob = as(BOB);
    await assertFails(getDoc(doc(bob, `users/${ALICE}`)));
    await assertFails(setDoc(doc(bob, `users/${ALICE}`), profile(ALICE)));
    await assertFails(updateDoc(doc(bob, `users/${ALICE}`), { fullName: 'Hacked' }));
  });

  test('profiles cannot be listed', async () => {
    await assertFails(getDocs(collection(as(ALICE), 'users')));
  });

  test('signed-out and unverified users are refused', async () => {
    const anon = env.unauthenticatedContext().firestore();
    await assertFails(setDoc(doc(anon, `users/${ALICE}`), profile(ALICE)));
    const unverified = as(ALICE, { verified: false });
    await assertFails(setDoc(doc(unverified, `users/${ALICE}`), profile(ALICE)));
  });

  test('invalid profiles are rejected', async () => {
    const db = as(ALICE);
    const ref = doc(db, `users/${ALICE}`);
    await assertFails(setDoc(ref, profile(ALICE, { fullName: 'A' })));
    await assertFails(setDoc(ref, profile(ALICE, { role: 'admin' })));
    await assertFails(setDoc(ref, profile(ALICE, { isAdmin: true })));
    await assertFails(setDoc(ref, profile(ALICE, { workspaceId: BOB })));
    await assertFails(setDoc(ref, profile(ALICE, { createdAt: Timestamp.fromMillis(0) })));
    await assertFails(
      setDoc(ref, profile(ALICE, { photo: Bytes.fromUint8Array(new Uint8Array(200000)) })),
    );
  });

  test('a small photo is accepted', async () => {
    await assertSucceeds(
      setDoc(
        doc(as(ALICE), `users/${ALICE}`),
        profile(ALICE, { photo: Bytes.fromUint8Array(new Uint8Array(20000)) }),
      ),
    );
  });

  test('updates keep createdAt and refresh updatedAt', async () => {
    const created = now();
    await seed(`users/${ALICE}`, { ...profile(ALICE), createdAt: created, updatedAt: created });
    const ref = doc(as(ALICE), `users/${ALICE}`);
    await assertSucceeds(updateDoc(ref, { city: 'Sahiwal', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { city: 'Lahore' }));
    await assertFails(
      updateDoc(ref, { createdAt: serverTimestamp(), updatedAt: serverTimestamp() }),
    );
  });

  test('only the owner can delete a profile (account deletion)', async () => {
    await seed(`users/${ALICE}`, { ...profile(ALICE), createdAt: now(), updatedAt: now() });
    await assertFails(deleteDoc(doc(as(BOB), `users/${ALICE}`)));
    await assertFails(deleteDoc(doc(as(ALICE, { verified: false }), `users/${ALICE}`)));
    await assertSucceeds(deleteDoc(doc(as(ALICE), `users/${ALICE}`)));
  });
});

describe('workspaces/{wsId}', () => {
  const workspace = (uid) => ({
    name: 'River Farm',
    ownerId: uid,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  });

  test('a user can create only the workspace keyed by their uid', async () => {
    const db = as(ALICE);
    await assertSucceeds(setDoc(doc(db, `workspaces/${ALICE}`), workspace(ALICE)));
    await assertFails(setDoc(doc(db, `workspaces/${BOB}`), workspace(BOB)));
    await assertFails(setDoc(doc(db, 'workspaces/other'), workspace(ALICE)));
  });

  test('the owner cannot be changed', async () => {
    await seed(`workspaces/${ALICE}`, { name: 'R', ownerId: ALICE, createdAt: now(), updatedAt: now() });
    await assertFails(
      updateDoc(doc(as(ALICE), `workspaces/${ALICE}`), {
        ownerId: BOB,
        updatedAt: serverTimestamp(),
      }),
    );
  });
});

describe('workspaces/{wsId}/farms', () => {
  test('the owner has full CRUD on their farms', async () => {
    const db = as(ALICE);
    const ref = doc(db, `workspaces/${ALICE}/farms/f1`);
    await assertSucceeds(setDoc(ref, farm(ALICE)));
    await assertSucceeds(getDocs(collection(db, `workspaces/${ALICE}/farms`)));
    await assertSucceeds(
      updateDoc(ref, {
        fields: [{ id: 'a', name: 'North', acres: 5, status: 'growing' }],
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(deleteDoc(ref));
  });

  test("other users cannot read or change someone's farms", async () => {
    await seed(`workspaces/${ALICE}/farms/f1`, { ...farm(ALICE), createdAt: now(), updatedAt: now() });
    const bob = as(BOB);
    await assertFails(getDoc(doc(bob, `workspaces/${ALICE}/farms/f1`)));
    await assertFails(getDocs(collection(bob, `workspaces/${ALICE}/farms`)));
    await assertFails(setDoc(doc(bob, `workspaces/${ALICE}/farms/f2`), farm(BOB)));
    await assertFails(deleteDoc(doc(bob, `workspaces/${ALICE}/farms/f1`)));
  });

  test('invalid farms are rejected', async () => {
    const db = as(ALICE);
    const ref = doc(db, `workspaces/${ALICE}/farms/f1`);
    await assertFails(setDoc(ref, farm(ALICE, { acres: 0 })));
    await assertFails(setDoc(ref, farm(ALICE, { acres: '25' })));
    await assertFails(setDoc(ref, farm(ALICE, { name: '' })));
    await assertFails(setDoc(ref, farm(ALICE, { lat: 120 })));
    await assertFails(setDoc(ref, farm(ALICE, { createdBy: BOB })));
    await assertFails(setDoc(ref, farm(ALICE, { secret: 1 })));
    const tooMany = Array.from({ length: 201 }, (_, i) => ({ id: `${i}` }));
    await assertFails(setDoc(ref, farm(ALICE, { fields: tooMany })));
  });

  describe('shared with members', () => {
    beforeEach(async () => {
      await seed(`workspaces/${ALICE}/farms/f1`, { ...farm(ALICE), createdAt: now(), updatedAt: now() });
    });

    test('a viewer can read but not write', async () => {
      await seed(`workspaces/${ALICE}/members/${BOB}`, { role: 'viewer' });
      const bob = as(BOB);
      await assertSucceeds(getDoc(doc(bob, `workspaces/${ALICE}/farms/f1`)));
      await assertFails(
        updateDoc(doc(bob, `workspaces/${ALICE}/farms/f1`), {
          name: 'Mine now',
          updatedAt: serverTimestamp(),
        }),
      );
      await assertFails(deleteDoc(doc(bob, `workspaces/${ALICE}/farms/f1`)));
    });

    test('a manager can add and edit farms', async () => {
      await seed(`workspaces/${ALICE}/members/${BOB}`, { role: 'manager' });
      const bob = as(BOB);
      await assertSucceeds(setDoc(doc(bob, `workspaces/${ALICE}/farms/f2`), farm(BOB)));
      await assertSucceeds(
        updateDoc(doc(bob, `workspaces/${ALICE}/farms/f1`), {
          name: 'River Farm East',
          updatedAt: serverTimestamp(),
        }),
      );
    });

    test('members cannot add members; only the owner can', async () => {
      await seed(`workspaces/${ALICE}/members/${BOB}`, { role: 'manager' });
      await assertFails(
        setDoc(doc(as(BOB), `workspaces/${ALICE}/members/carol`), { role: 'manager' }),
      );
      await assertSucceeds(
        setDoc(doc(as(ALICE), `workspaces/${ALICE}/members/carol`), { role: 'viewer' }),
      );
      await assertFails(
        setDoc(doc(as(ALICE), `workspaces/${ALICE}/members/dave`), { role: 'owner' }),
      );
    });
  });
});

describe("finishing farm setup (the app's exact write)", () => {
  // Mirrors ProfileRepository.completeSetup: one atomic batch.
  const setupBatch = (db, uid, overrides = {}) => {
    const now = serverTimestamp();
    const batch = writeBatch(db);
    batch.set(doc(db, `users/${uid}`), {
      fullName: 'Zainab Ali',
      email: 'zainab@test.dev',
      phone: '',
      photo: null,
      role: 'farmer',
      country: 'Pakistan',
      province: '',
      city: '',
      language: 'English',
      experience: '',
      crops: ['wheat'],
      notifications: { activity: true, irrigation: true, weather: true, crop: true, finance: false },
      reminderTime: 'Morning',
      channels: ['Push'],
      units: 'Acres',
      currency: 'PKR (Rs)',
      setupComplete: true,
      workspaceId: uid,
      createdAt: now,
      updatedAt: now,
      ...overrides,
    });
    batch.set(doc(db, `workspaces/${uid}`), {
      name: 'Zainab Fields',
      ownerId: uid,
      createdAt: now,
      updatedAt: now,
    });
    batch.set(doc(db, `workspaces/${uid}/farms/auto1`), {
      name: 'Zainab Fields',
      location: 'Sahiwal, Punjab',
      acres: 15,
      irrigation: 'Canal',
      soil: 'Loam',
      ownership: 'Owned',
      cover: 'assets/images/farm_cover.jpg',
      lat: null,
      lng: null,
      fields: [],
      createdBy: uid,
      createdAt: now,
      updatedAt: now,
    });
    return batch.commit();
  };

  test('is accepted for a new account', async () => {
    await assertSucceeds(setupBatch(as(ALICE), ALICE));
  });

  test('is refused as a whole if any part is invalid', async () => {
    await assertFails(setupBatch(as(ALICE), ALICE, { role: 'admin' }));
    await env.withSecurityRulesDisabled(async (ctx) => {
      const ws = await getDoc(doc(ctx.firestore(), `workspaces/${ALICE}`));
      if (ws.exists()) throw new Error('workspace written despite refusal');
    });
  });

  test('cannot be repeated to reset an existing account', async () => {
    await assertSucceeds(setupBatch(as(ALICE), ALICE));
    await assertFails(setupBatch(as(ALICE), ALICE));
  });
});

// ---------------------------------------------------------------------------
// Farm records (exact shapes the app writes, see lib/data/firestore/codecs.dart)
// ---------------------------------------------------------------------------
const CAROL = 'carol-uid';
const stamps = (uid) => ({
  createdBy: uid,
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
});

const expense = (uid, extra = {}) => ({
  title: 'DAP 10 bags',
  category: 'Fertilizer',
  amount: -48000,
  date: Timestamp.now(),
  party: 'Kisan Agro',
  method: 'Cash',
  field: null,
  note: null,
  reference: null,
  cropId: null,
  ...stamps(uid),
  ...extra,
});

const item = (uid, extra = {}) => ({
  name: 'Urea',
  category: 'Fertilizer',
  quantity: 10,
  unit: 'bags',
  capacity: 40,
  reorderAt: 5,
  unitCost: 4800,
  supplierId: null,
  location: 'Main store',
  ...stamps(uid),
  ...extra,
});

const movement = (uid, extra = {}) => ({
  itemId: 'item-1',
  direction: 'stockIn',
  quantity: 5.5,
  date: Timestamp.now(),
  party: 'Kisan Agro',
  note: null,
  amount: 26400,
  ...stamps(uid),
  ...extra,
});

describe('workspaces/{wsId}/<records>', () => {
  test('the owner has full CRUD on their records', async () => {
    const db = as(ALICE);
    const ref = doc(db, `workspaces/${ALICE}/transactions/t1`);
    await assertSucceeds(setDoc(ref, expense(ALICE)));
    await assertSucceeds(getDoc(ref));
    await assertSucceeds(getDocs(collection(db, `workspaces/${ALICE}/transactions`)));
    await assertSucceeds(
      updateDoc(ref, { amount: -50000, updatedAt: serverTimestamp() }),
    );
    await assertSucceeds(deleteDoc(ref));
  });

  test("nobody else can read or write a user's records", async () => {
    await seed(`workspaces/${ALICE}/transactions/t1`, {
      ...expense(ALICE),
      createdAt: now(),
      updatedAt: now(),
    });
    const bob = as(BOB);
    await assertFails(getDoc(doc(bob, `workspaces/${ALICE}/transactions/t1`)));
    await assertFails(getDocs(collection(bob, `workspaces/${ALICE}/transactions`)));
    await assertFails(setDoc(doc(bob, `workspaces/${ALICE}/transactions/t2`), expense(BOB)));
    await assertFails(deleteDoc(doc(bob, `workspaces/${ALICE}/transactions/t1`)));
    const anon = env.unauthenticatedContext().firestore();
    await assertFails(getDocs(collection(anon, `workspaces/${ALICE}/transactions`)));
  });

  test('invalid records are rejected', async () => {
    const db = as(ALICE);
    const ref = (id) => doc(db, `workspaces/${ALICE}/transactions/${id}`);
    await assertFails(setDoc(ref('a'), expense(ALICE, { createdBy: BOB })));
    await assertFails(setDoc(ref('b'), expense(ALICE, { isAdmin: true })));
    await assertFails(setDoc(ref('c'), expense(ALICE, { amount: 0 })));
    await assertFails(setDoc(ref('d'), expense(ALICE, { amount: 12.5 })));
    await assertFails(setDoc(ref('e'), expense(ALICE, { title: '' })));
    await assertFails(setDoc(ref('f'), expense(ALICE, { createdAt: Timestamp.fromMillis(0) })));
    await assertFails(
      setDoc(doc(db, `workspaces/${ALICE}/activities/x`), {
        title: 'Spray',
        category: 'hacking',
        farm: '',
        field: '',
        date: Timestamp.now(),
        status: 'scheduled',
        ...stamps(ALICE),
      }),
    );
    // Collections the app doesn't use stay closed.
    await assertFails(setDoc(doc(db, `workspaces/${ALICE}/secrets/x`), stamps(ALICE)));
  });

  test('createdBy cannot be changed on update', async () => {
    await seed(`workspaces/${ALICE}/inventory/item-1`, {
      ...item(ALICE),
      createdAt: now(),
      updatedAt: now(),
    });
    await assertFails(
      updateDoc(doc(as(ALICE), `workspaces/${ALICE}/inventory/item-1`), {
        createdBy: BOB,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('stock in: movement, new quantity and expense commit together', async () => {
    await seed(`workspaces/${ALICE}/inventory/item-1`, {
      ...item(ALICE),
      createdAt: now(),
      updatedAt: now(),
    });
    const db = as(ALICE);
    const b = writeBatch(db);
    b.set(doc(db, `workspaces/${ALICE}/stockMovements/m1`), movement(ALICE));
    b.update(doc(db, `workspaces/${ALICE}/inventory/item-1`), {
      quantity: 15.5,
      updatedAt: serverTimestamp(),
    });
    b.set(doc(db, `workspaces/${ALICE}/transactions/tx-m1`), expense(ALICE));
    await assertSucceeds(b.commit());
  });

  test('stock can never go below zero', async () => {
    await seed(`workspaces/${ALICE}/inventory/item-1`, {
      ...item(ALICE),
      createdAt: now(),
      updatedAt: now(),
    });
    await assertFails(
      updateDoc(doc(as(ALICE), `workspaces/${ALICE}/inventory/item-1`), {
        quantity: -1,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('every collection the app writes accepts its records', async () => {
    const db = as(ALICE);
    const ts = Timestamp.now();
    const records = {
      activities: { title: 'Spray', category: 'spraying', farm: 'River Farm', field: 'North', date: ts, status: 'scheduled', assignee: null, notes: null, cost: 2500 },
      crops: { cropId: 'wheat', farmId: 'f1', variety: 'Akbar-2019', field: 'North', acres: 12.5, sownOn: Timestamp.fromMillis(Date.now() - 86400000), harvestOn: Timestamp.fromMillis(Date.now() + 86400000 * 120), expectedYield: 40, yieldUnit: 'maunds' },
      harvests: { crop: 'wheat', cropId: 'c1', field: 'North', date: ts, quantity: 400.5, unit: 'maunds', pricePerUnit: 3900, buyer: 'Mill', grade: 'A' },
      budgets: { category: 'Fertilizer', amount: 150000 },
      inventory: item(ALICE),
      stockMovements: movement(ALICE),
      purchases: { supplierId: 's1', itemName: 'Urea', quantity: 5, unit: 'bags', amount: 24000, date: ts, status: 'delivered', invoice: null },
      suppliers: { name: 'Kisan Agro', contact: '', phone: '0300 1234567', location: 'Okara', categories: ['Fertilizer'] },
      workers: { name: 'Muhammad Asif', role: 'Farm worker', phone: '03001234567', type: 'daily', wage: 1500, wageUnit: 'day', joined: ts, field: 'All fields', skills: ['Sowing'], cnic: null, village: null },
      laborPayments: { workerId: 'w1', amount: 9000, date: ts, period: 'Week 1', method: 'Cash', paid: false },
      equipment: { name: 'Tractor', type: 'Tractor', model: 'MF 385', year: 2019, status: 'active', hours: 1200, serviceInterval: 250, lastServiceHours: 1000, value: 3500000, fuel: 'Diesel', operator: null, registration: null },
      maintenance: { equipmentId: 'e1', title: 'Oil change', date: ts, kind: 'service', done: false, cost: 8000, vendor: null, notes: null },
      irrigation: { field: 'North', crop: 'Wheat', date: ts, durationMin: 180, source: 'Tubewell', method: 'Flood', waterM3: 420, status: 'completed' },
      priceNotes: { crop: 'wheat', market: 'Okara Grain Market', price: 3950, unit: '40 kg', date: ts, note: null },
      savedListings: {},
    };
    for (const [coll, data] of Object.entries(records)) {
      await assertSucceeds(
        setDoc(doc(db, `workspaces/${ALICE}/${coll}/r1`), { ...data, ...stamps(ALICE) }),
      );
    }
  });

  test('attendance: one document per day, written by the workspace only', async () => {
    const day = (uid) => ({
      marks: { w1: 'present' },
      updatedBy: uid,
      updatedAt: serverTimestamp(),
    });
    await assertSucceeds(setDoc(doc(as(ALICE), `workspaces/${ALICE}/attendance/2026-12-08`), day(ALICE)));
    await assertFails(setDoc(doc(as(ALICE), `workspaces/${ALICE}/attendance/today`), day(ALICE)));
    await assertFails(setDoc(doc(as(BOB), `workspaces/${ALICE}/attendance/2026-12-08`), day(BOB)));
    await assertFails(getDoc(doc(as(BOB), `workspaces/${ALICE}/attendance/2026-12-08`)));
  });
});

// ---------------------------------------------------------------------------
// Marketplace
// ---------------------------------------------------------------------------
const listing = (uid, extra = {}) => ({
  sellerId: uid,
  sellerName: 'Alice Farmer',
  title: 'Wheat Akbar-2019, cleaned',
  categoryId: 'grains',
  price: 4000,
  unit: '40 kg',
  quantity: 120,
  location: 'Okara, Punjab',
  contactPhone: null,
  image: 'assets/images/crop_wheat.jpg',
  description: '',
  grade: 'Grade A',
  negotiable: true,
  status: 'active',
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...extra,
});

const offer = (fromUid, extra = {}) => ({
  fromUid,
  fromName: 'Bob Buyer',
  fromPhone: null,
  price: 3900,
  quantity: 50,
  message: null,
  at: serverTimestamp(),
  ...extra,
});

describe('listings', () => {
  test('a seller creates, edits and removes their own listing', async () => {
    const ref = doc(as(ALICE), 'listings/l1');
    await assertSucceeds(setDoc(ref, listing(ALICE)));
    await assertSucceeds(updateDoc(ref, { status: 'sold', updatedAt: serverTimestamp() }));
    await assertSucceeds(deleteDoc(ref));
  });

  test("nobody can post as someone else or change another seller's listing", async () => {
    await assertFails(setDoc(doc(as(BOB), 'listings/x'), listing(ALICE)));
    await seed('listings/l1', { ...listing(ALICE), createdAt: now(), updatedAt: now() });
    const bob = as(BOB);
    await assertFails(updateDoc(doc(bob, 'listings/l1'), { price: 1, updatedAt: serverTimestamp() }));
    await assertFails(deleteDoc(doc(bob, 'listings/l1')));
  });

  test('live listings are public to signed-in users; drafts are not', async () => {
    await seed('listings/live', { ...listing(ALICE), createdAt: now(), updatedAt: now() });
    await seed('listings/draft', { ...listing(ALICE, { status: 'draft' }), createdAt: now(), updatedAt: now() });
    const bob = as(BOB);
    await assertSucceeds(getDoc(doc(bob, 'listings/live')));
    await assertFails(getDoc(doc(bob, 'listings/draft')));
    await assertSucceeds(getDoc(doc(as(ALICE), 'listings/draft')));
    const anon = env.unauthenticatedContext().firestore();
    await assertFails(getDoc(doc(anon, 'listings/live')));
  });

  test("the app's queries are allowed", async () => {
    const { query, where, orderBy, limit } = await import('firebase/firestore');
    const bob = as(BOB);
    await assertSucceeds(
      getDocs(query(collection(bob, 'listings'), where('status', '==', 'active'), orderBy('createdAt', 'desc'), limit(200))),
    );
    await assertSucceeds(getDocs(query(collection(bob, 'listings'), where('sellerId', '==', BOB))));
    await assertSucceeds(
      getDocs(query(collection(bob, 'listings'), where('sellerId', '==', ALICE), where('status', '==', 'active'))),
    );
    // Listing everything would expose drafts.
    await assertFails(getDocs(collection(bob, 'listings')));
  });

  test('offers are private to the sender and the seller', async () => {
    await seed('listings/l1', { ...listing(ALICE), createdAt: now(), updatedAt: now() });
    await assertSucceeds(setDoc(doc(as(BOB), `listings/l1/offers/${BOB}`), offer(BOB)));
    await assertSucceeds(getDoc(doc(as(BOB), `listings/l1/offers/${BOB}`)));
    await assertSucceeds(getDocs(collection(as(ALICE), 'listings/l1/offers')));
    await assertFails(getDoc(doc(as(CAROL), `listings/l1/offers/${BOB}`)));
    await assertFails(getDocs(collection(as(CAROL), 'listings/l1/offers')));
    // Not in someone else's name, and not on your own listing.
    await assertFails(setDoc(doc(as(CAROL), `listings/l1/offers/${BOB}`), offer(BOB)));
    await assertFails(setDoc(doc(as(ALICE), `listings/l1/offers/${ALICE}`), offer(ALICE)));
  });

  test('an offer must name its real sender', async () => {
    await seed('listings/l1', { ...listing(ALICE), createdAt: now(), updatedAt: now() });
    await assertFails(setDoc(doc(as(BOB), `listings/l1/offers/${BOB}`), offer(CAROL)));
    const { fromUid, ...noSender } = offer(BOB);
    await assertFails(setDoc(doc(as(BOB), `listings/l1/offers/${BOB}`), noSender));
  });

  test('the seller removes a listing together with its offers', async () => {
    await seed('listings/l1', { ...listing(ALICE), createdAt: now(), updatedAt: now() });
    await seed(`listings/l1/offers/${BOB}`, { ...offer(BOB), at: now() });
    // Someone else can't remove the offers.
    await assertFails(deleteDoc(doc(as(CAROL), `listings/l1/offers/${BOB}`)));
    const db = as(ALICE);
    const b = writeBatch(db);
    b.delete(doc(db, `listings/l1/offers/${BOB}`));
    b.delete(doc(db, 'listings/l1'));
    await assertSucceeds(b.commit());
  });

  test('no offers on sold listings', async () => {
    await seed('listings/l1', { ...listing(ALICE, { status: 'sold' }), createdAt: now(), updatedAt: now() });
    await assertFails(setDoc(doc(as(BOB), `listings/l1/offers/${BOB}`), offer(BOB)));
  });
});

describe('buyerRequests', () => {
  const request = (uid, extra = {}) => ({
    buyerId: uid,
    buyer: 'Bob Buyer',
    crop: 'wheat',
    quantity: 200,
    unit: '40 kg',
    targetPrice: 3900,
    location: 'Okara',
    needBy: Timestamp.fromMillis(Date.now() + 86400000 * 14),
    contactPhone: null,
    notes: null,
    open: true,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...extra,
  });

  test('a buyer posts and closes their own request; others only read it', async () => {
    const ref = doc(as(BOB), 'buyerRequests/r1');
    await assertSucceeds(setDoc(ref, request(BOB)));
    await assertSucceeds(getDoc(doc(as(ALICE), 'buyerRequests/r1')));
    await assertFails(updateDoc(doc(as(ALICE), 'buyerRequests/r1'), { open: false, updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(ref, { open: false, updatedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(as(ALICE), 'buyerRequests/r2'), request(BOB)));
  });

  test('sellers can answer an open request with an offer the buyer sees', async () => {
    await seed('buyerRequests/r1', { ...request(BOB), createdAt: now(), updatedAt: now() });
    await assertSucceeds(setDoc(doc(as(ALICE), `buyerRequests/r1/offers/${ALICE}`), offer(ALICE, { fromName: 'Alice' })));
    await assertSucceeds(getDocs(collection(as(BOB), 'buyerRequests/r1/offers')));
    await assertFails(getDocs(collection(as(CAROL), 'buyerRequests/r1/offers')));
  });
});

describe('feedback', () => {
  test("signed-in users send feedback; only the sender can see or delete it", async () => {
    const db = as(ALICE);
    await assertSucceeds(
      setDoc(doc(db, 'feedback/f1'), { uid: ALICE, message: 'Great app!', createdAt: serverTimestamp() }),
    );
    await assertFails(setDoc(doc(db, 'feedback/f2'), { uid: BOB, message: 'Not me', createdAt: serverTimestamp() }));
    await assertFails(getDoc(doc(as(BOB), 'feedback/f1')));
    await assertFails(deleteDoc(doc(as(BOB), 'feedback/f1')));
    await assertFails(updateDoc(doc(db, 'feedback/f1'), { message: 'Changed it' }));
    const { query, where } = await import('firebase/firestore');
    await assertFails(getDocs(collection(as(BOB), 'feedback')));
    await assertSucceeds(getDocs(query(collection(db, 'feedback'), where('uid', '==', ALICE))));
    await assertSucceeds(deleteDoc(doc(db, 'feedback/f1')));
  });
});

describe('deleting an account', () => {
  test("the owner can remove their workspace and its records; nobody else can", async () => {
    await seed(`workspaces/${ALICE}`, { name: 'River Farm', ownerId: ALICE, createdAt: now(), updatedAt: now() });
    await seed(`workspaces/${ALICE}/farms/f1`, { ...farm(ALICE), createdAt: now(), updatedAt: now() });
    await seed(`workspaces/${ALICE}/attendance/2026-12-01`, { marks: {}, updatedBy: ALICE, updatedAt: now() });
    const bob = as(BOB);
    await assertFails(deleteDoc(doc(bob, `workspaces/${ALICE}`)));
    await assertFails(deleteDoc(doc(bob, `workspaces/${ALICE}/attendance/2026-12-01`)));
    const alice = as(ALICE);
    await assertSucceeds(deleteDoc(doc(alice, `workspaces/${ALICE}/farms/f1`)));
    await assertSucceeds(deleteDoc(doc(alice, `workspaces/${ALICE}/attendance/2026-12-01`)));
    await assertSucceeds(deleteDoc(doc(alice, `workspaces/${ALICE}`)));
  });

  test('a person can find and delete every offer they sent, and only theirs', async () => {
    const { query, where, collectionGroup } = await import('firebase/firestore');
    await seed('listings/l1', { ...listing(ALICE), createdAt: now(), updatedAt: now() });
    await seed(`listings/l1/offers/${BOB}`, { ...offer(BOB), at: now() });
    await seed(`listings/l1/offers/${CAROL}`, { ...offer(CAROL), at: now() });
    const bob = as(BOB);
    const mine = await assertSucceeds(
      getDocs(query(collectionGroup(bob, 'offers'), where('fromUid', '==', BOB))),
    );
    if (mine.size !== 1) throw new Error(`expected 1 offer, got ${mine.size}`);
    await assertFails(getDocs(query(collectionGroup(bob, 'offers'), where('fromUid', '==', CAROL))));
    await assertFails(getDocs(collectionGroup(bob, 'offers')));
    await assertSucceeds(deleteDoc(mine.docs[0].ref));
  });
});

describe('everything else', () => {
  test('unknown collections are denied', async () => {
    const db = as(ALICE);
    await assertFails(setDoc(doc(db, 'anything/else'), { a: 1 }));
    await assertFails(getDocs(collection(db, 'users')));
  });
});
