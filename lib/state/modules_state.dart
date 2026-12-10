import 'package:cloud_firestore/cloud_firestore.dart' hide Transaction;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/firestore/market_repository.dart';
import '../data/models/models.dart';
import 'account_state.dart';
import 'data_state.dart';

// -----------------------------------------------------------------------------
// Crops
// -----------------------------------------------------------------------------
final harvestsProvider = harvestsData.list;

// -----------------------------------------------------------------------------
// Inventory
// -----------------------------------------------------------------------------
final inventoryProvider = inventoryData.list;
final stockMovementsProvider = stockMovementsData.list;
final purchasesProvider = purchasesData.list;

/// Suppliers, each with the total of the purchases recorded from them.
final suppliersProvider = Provider<List<Supplier>>((ref) {
  final purchases = ref.watch(purchasesProvider);
  return [
    for (final s in ref.watch(suppliersData.list))
      Supplier(
        id: s.id,
        name: s.name,
        contact: s.contact,
        phone: s.phone,
        location: s.location,
        categories: s.categories,
        rating: s.rating,
        since: s.since,
        icon: s.icon,
        totalSpend: purchases
            .where((p) => p.supplierId == s.id)
            .fold(0, (a, p) => a + p.amount),
      ),
  ];
});

final supplierByIdProvider = Provider.family<Supplier?, String>((ref, id) {
  for (final s in ref.watch(suppliersProvider)) {
    if (s.id == id) return s;
  }
  return null;
});

/// Records a stock movement and changes the item's quantity in one atomic
/// write, plus [expense] (the money paid for stock coming in) and the
/// supplier [purchase] when given. Stock out never takes more than is in
/// store.
Future<WriteOutcome?> recordStockMovement(
  WidgetRef ref,
  StockMovement m, {
  Transaction? expense,
  Purchase? purchase,
}) {
  final item = ref
      .read(inventoryProvider)
      .where((i) => i.id == m.itemId)
      .firstOrNull;
  if (item == null) return Future.value(null);
  final delta = m.direction == StockDirection.stockIn
      ? m.quantity
      : -m.quantity.clamp(0, item.quantity).toDouble();
  return ref.read(dataWriterProvider).batch((b) {
    b.add(stockMovementsData, m);
    b.patch(inventoryData, item.id, {'quantity': FieldValue.increment(delta)});
    if (expense != null) b.add(transactionsData, expense);
    if (purchase != null) b.add(purchasesData, purchase);
  });
}

// -----------------------------------------------------------------------------
// Workforce
// -----------------------------------------------------------------------------

/// Workers, each with their attendance rate over [attendanceWindow].
final workersProvider = Provider<List<Worker>>((ref) {
  final days = ref.watch(attendanceHistoryProvider).value ?? const [];
  return [
    for (final w in ref.watch(workersData.list))
      Worker(
        id: w.id,
        name: w.name,
        role: w.role,
        phone: w.phone,
        type: w.type,
        wage: w.wage,
        wageUnit: w.wageUnit,
        joined: w.joined,
        field: w.field,
        skills: w.skills,
        cnic: w.cnic,
        village: w.village,
        attendanceRate: _rate(w.id, days),
      ),
  ];
});

/// Writes for workers (add, edit, remove).
final workersWriter = workersData.list;

double _rate(String workerId, List<AttendanceDay> days) {
  var marked = 0;
  var worked = 0.0;
  for (final d in days) {
    final s = d.marks[workerId];
    if (s == null || s == AttendanceStatus.leave) continue;
    marked++;
    worked += switch (s) {
      AttendanceStatus.present => 1,
      AttendanceStatus.halfDay => 0.5,
      _ => 0,
    };
  }
  return marked == 0 ? 0 : worked / marked;
}

/// Attendance for one day: worker id → status. Stored as one document per
/// day (`attendance/{yyyy-MM-dd}`), so a day costs one read.
class AttendanceDay {
  const AttendanceDay(this.date, this.marks);

  final DateTime date;
  final Map<String, AttendanceStatus> marks;
}

const attendanceWindow = Duration(days: 30);

String attendanceDayId(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

CollectionReference<Map<String, dynamic>>? _attendanceCol(Ref ref) {
  final ws = ref.watch(workspaceIdProvider);
  if (ws == null || ref.watch(signedInUidProvider) == null) return null;
  return ref
      .watch(firestoreProvider)
      .collection('workspaces')
      .doc(ws)
      .collection('attendance');
}

AttendanceDay _decodeDay(String id, Map<String, dynamic> m) {
  final marks = <String, AttendanceStatus>{};
  for (final e in ((m['marks'] as Map?) ?? const {}).entries) {
    for (final s in AttendanceStatus.values) {
      if (s.name == e.value) marks['${e.key}'] = s;
    }
  }
  return AttendanceDay(DateTime.tryParse(id) ?? Clock.today, marks);
}

/// The last [attendanceWindow] of attendance (one query, one read per day
/// that has marks).
final attendanceHistoryProvider = StreamProvider<List<AttendanceDay>>((ref) {
  final col = _attendanceCol(ref);
  if (col == null) return Stream.value(const []);
  final from = attendanceDayId(Clock.today.subtract(attendanceWindow));
  return col
      .where(FieldPath.documentId, isGreaterThanOrEqualTo: from)
      .snapshots()
      .map((s) => [for (final d in s.docs) _decodeDay(d.id, d.data())]);
});

/// Today's attendance; marking writes straight to today's document.
class AttendanceNotifier extends Notifier<Map<String, AttendanceStatus>> {
  @override
  Map<String, AttendanceStatus> build() {
    final today = attendanceDayId(Clock.today);
    for (final d in ref.watch(attendanceHistoryProvider).value ?? const []) {
      if (attendanceDayId(d.date) == today) return d.marks;
    }
    return const {};
  }

  Future<void> mark(String workerId, AttendanceStatus s) =>
      markAll([workerId], s);

  Future<void> markAll(Iterable<String> ids, AttendanceStatus s) async {
    final col = _attendanceCol(ref);
    if (col == null) return;
    final uid = ref.read(signedInUidProvider)!;
    try {
      await commitWrite(
        col.doc(attendanceDayId(Clock.today)).set({
          'marks': {for (final id in ids) id: s.name},
          'updatedBy': uid,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true)),
        onLateError: reportLateWriteError,
      );
    } on DataFailure catch (e) {
      reportWriteError(e);
    }
  }
}

final attendanceProvider =
    NotifierProvider<AttendanceNotifier, Map<String, AttendanceStatus>>(
      AttendanceNotifier.new,
    );

final laborPaymentsProvider = laborPaymentsData.list;

// -----------------------------------------------------------------------------
// Equipment
// -----------------------------------------------------------------------------
final equipmentProvider = equipmentData.list;
final maintenanceProvider = maintenanceData.list;

// -----------------------------------------------------------------------------
// Irrigation
// -----------------------------------------------------------------------------
final irrigationProvider = irrigationData.list;

// -----------------------------------------------------------------------------
// Marketplace (shared between users) and the price log
// -----------------------------------------------------------------------------
final marketRepositoryProvider = Provider<MarketRepository?>((ref) {
  final uid = ref.watch(signedInUidProvider);
  if (uid == null) return null;
  return MarketRepository(
    ref.watch(firestoreProvider),
    uid,
    onLateError: reportLateWriteError,
  );
});

Stream<T> _market<T>(
  Ref ref,
  Stream<T> Function(MarketRepository r) open,
  T empty,
) {
  final r = ref.watch(marketRepositoryProvider);
  return r == null ? Stream.value(empty) : open(r);
}

/// Everyone's live listings, newest first.
final marketListingsProvider = StreamProvider<List<Product>>(
  (ref) => _market(ref, (r) => r.activeListings(), const <Product>[]),
);

/// This user's own listings (drafts and sold included).
final myListingsProvider = StreamProvider<List<Product>>(
  (ref) => _market(ref, (r) => r.myListings(), const <Product>[]),
);

/// One listing, live. Null when it was removed or can't be seen.
final listingProvider = StreamProvider.autoDispose.family<Product?, String>(
  (ref, id) => _market(ref, (r) => r.listing(id), null),
);

final sellerListingsProvider = StreamProvider.autoDispose
    .family<List<Product>, String>(
      (ref, uid) =>
          _market(ref, (r) => r.sellerListings(uid), const <Product>[]),
    );

final buyerRequestsProvider = StreamProvider<List<BuyerRequest>>(
  (ref) => _market(ref, (r) => r.openRequests(), const <BuyerRequest>[]),
);

final myBuyerRequestsProvider = StreamProvider<List<BuyerRequest>>(
  (ref) => _market(ref, (r) => r.myRequests(), const <BuyerRequest>[]),
);

/// Offers others sent on something this user posted.
final offersOnProvider = StreamProvider.autoDispose
    .family<List<Offer>, (OfferTarget, String)>(
      (ref, key) =>
          _market(ref, (r) => r.offersOn(key.$1, key.$2), const <Offer>[]),
    );

/// This user's own offer on a listing or request.
final myOfferProvider = StreamProvider.autoDispose
    .family<Offer?, (OfferTarget, String)>(
      (ref, key) => _market(ref, (r) => r.myOffer(key.$1, key.$2), null),
    );

/// Runs a marketplace write; a refused write is shown to the user and the
/// result is null.
Future<WriteOutcome?> marketWrite(
  WidgetRef ref,
  Future<WriteOutcome> Function(MarketRepository r) write,
) async {
  final r = ref.read(marketRepositoryProvider);
  if (r == null) return null;
  try {
    return await write(r);
  } on DataFailure catch (e) {
    reportWriteError(e);
    return null;
  }
}

/// Ids of the listings this user saved (hearted).
final savedProductsProvider = Provider<Set<String>>(
  (ref) => {...ref.watch(savedListingsData.list)},
);

Future<void> toggleSavedListing(WidgetRef ref, String id) async {
  final n = ref.read(savedListingsData.list.notifier);
  if (ref.read(savedProductsProvider).contains(id)) {
    await n.remove(id);
  } else {
    await n.add(id);
  }
}

/// Prices the user noted, newest first.
final priceNotesProvider = priceNotesData.list;

/// What the user's own price records say about one crop.
class CropPrices {
  const CropPrices(this.crop, this.notes);

  final CropType crop;

  /// Newest first; never empty.
  final List<PriceNote> notes;

  PriceNote get latest => notes.first;

  /// The record before the latest one at the same market and unit.
  PriceNote? get previous => notes
      .skip(1)
      .where((n) => n.market == latest.market && n.unit == latest.unit)
      .firstOrNull;

  double? get change => previous == null || previous!.price == 0
      ? null
      : (latest.price - previous!.price) / previous!.price;

  /// Prices in the latest unit, oldest first (for charts).
  List<PriceNote> get series =>
      notes.where((n) => n.unit == latest.unit).toList().reversed.toList();

  /// The latest price at each market, in the latest unit, highest first.
  List<PriceNote> get byMarket {
    final seen = <String, PriceNote>{};
    for (final n in notes.where((n) => n.unit == latest.unit)) {
      seen.putIfAbsent(n.market.toLowerCase(), () => n);
    }
    return seen.values.toList()..sort((a, b) => b.price.compareTo(a.price));
  }
}

/// Price records grouped by crop, the most recently priced crop first.
final cropPricesProvider = Provider<List<CropPrices>>((ref) {
  final byCrop = <String, List<PriceNote>>{};
  for (final n in ref.watch(priceNotesProvider)) {
    byCrop.putIfAbsent(n.crop.id, () => []).add(n);
  }
  return [for (final e in byCrop.values) CropPrices(e.first.crop, e)]
    ..sort((a, b) => b.latest.date.compareTo(a.latest.date));
});

/// Markets the user has noted prices at, with their latest price per crop.
final notedMarketsProvider = Provider<Map<String, List<PriceNote>>>((ref) {
  final out = <String, Map<String, PriceNote>>{};
  for (final n in ref.watch(priceNotesProvider)) {
    out.putIfAbsent(n.market.trim(), () => {}).putIfAbsent(n.crop.id, () => n);
  }
  return {for (final e in out.entries) e.key: e.value.values.toList()};
});
