import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/models.dart';
import 'account_state.dart';
import 'data_state.dart';

export 'data_state.dart';

/// The workspace's farms from Firestore, live. Loading, empty and error
/// states are read from this; most screens just use [farmsProvider].
final farmsStreamProvider = StreamProvider<List<Farm>>((ref) {
  final repo = ref.watch(farmRepositoryProvider);
  return repo == null ? Stream.value(const <Farm>[]) : repo.watchAll();
});

/// Every farm the user manages (empty while loading or when there are none).
final farmsProvider = Provider<List<Farm>>(
  (ref) => ref.watch(farmsStreamProvider).value ?? const [],
);

/// The farm with [id], or null if it doesn't exist (or isn't loaded yet).
final farmByIdProvider = Provider.family<Farm?, String>((ref, id) {
  for (final f in ref.watch(farmsProvider)) {
    if (f.id == id) return f;
  }
  return null;
});

/// The farm the dashboard is showing, by id (null = the first farm).
class SelectedFarmNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String farmId) => state = farmId;
}

final selectedFarmIdProvider = NotifierProvider<SelectedFarmNotifier, String?>(
  SelectedFarmNotifier.new,
);

/// The selected farm, falling back to the first; null when there are none.
final selectedFarmProvider = Provider<Farm?>((ref) {
  final farms = ref.watch(farmsProvider);
  if (farms.isEmpty) return null;
  final id = ref.watch(selectedFarmIdProvider);
  return farms.firstWhere((f) => f.id == id, orElse: () => farms.first);
});

/// Every field across all farms, with its farm.
final allFieldsProvider = Provider<List<(Farm, FieldPlot)>>(
  (ref) => [
    for (final farm in ref.watch(farmsProvider))
      for (final f in farm.fields) (farm, f),
  ],
);

/// The workspace's activities, live from Firestore, soonest first. Open
/// activities whose day has passed are shown as overdue (worked out here,
/// never stored).
class ActivitiesNotifier extends FirestoreListNotifier<FarmActivity> {
  ActivitiesNotifier() : super(activitiesData);

  @override
  List<FarmActivity> build() {
    final today = Clock.today;
    return [
      for (final a in super.build())
        if (a.status != ActivityStatus.completed && a.date.isBefore(today))
          a.copyWith(status: ActivityStatus.overdue)
        else
          a,
    ];
  }

  Future<WriteOutcome?> update(FarmActivity activity) => replace(activity);

  Future<WriteOutcome?> setStatus(String id, ActivityStatus status) =>
      patch(id, {
        'status': status == ActivityStatus.overdue
            ? ActivityStatus.scheduled.name
            : status.name,
      });
}

final activitiesProvider =
    NotifierProvider<ActivitiesNotifier, List<FarmActivity>>(
      ActivitiesNotifier.new,
    );

/// Activities that are still open, soonest first.
final upcomingActivitiesProvider = Provider<List<FarmActivity>>((ref) {
  final list =
      ref
          .watch(activitiesProvider)
          .where((a) => a.status != ActivityStatus.completed)
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));
  return list;
});

enum ReportPeriod {
  season('This season'),
  sixMonths('6 months'),
  year('12 months');

  const ReportPeriod(this.label);
  final String label;
}

class ReportPeriodNotifier extends Notifier<ReportPeriod> {
  @override
  ReportPeriod build() => ReportPeriod.sixMonths;

  void select(ReportPeriod p) => state = p;
}

final reportPeriodProvider =
    NotifierProvider<ReportPeriodNotifier, ReportPeriod>(
      ReportPeriodNotifier.new,
    );

/// Money in and out, newest first, live from Firestore.
final transactionsProvider = transactionsData.list;

/// Crops in the ground, live from Firestore, each with what has been spent
/// on it so far: expenses recorded against the crop, plus expenses recorded
/// against its field during its season.
class ActiveCropsNotifier extends FirestoreListNotifier<ActiveCrop> {
  ActiveCropsNotifier() : super(cropsData);

  @override
  List<ActiveCrop> build() {
    final crops = super.build();
    final money = ref.watch(transactionsProvider);
    return [
      for (final c in crops)
        c.withCost(
          money
              .where((t) => !t.isIncome && isFor(t, c))
              .fold<int>(0, (a, t) => a - t.amount),
        ),
    ];
  }

  /// Whether [t] is money spent on or earned from [c].
  static bool isFor(Transaction t, ActiveCrop c) {
    if (t.cropId != null) return t.cropId == c.id;
    if (t.field == null || t.field != c.field) return false;
    final from = DateTime(c.sownOn.year, c.sownOn.month, c.sownOn.day);
    return !t.date.isBefore(from) &&
        !t.date.isAfter(c.harvestOn.add(const Duration(days: 30)));
  }
}

final activeCropsProvider =
    NotifierProvider<ActiveCropsNotifier, List<ActiveCrop>>(
      ActiveCropsNotifier.new,
    );
