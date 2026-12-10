import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/formatters.dart';
import '../data/catalog/categories.dart';
import '../data/models/models.dart';
import 'app_state.dart';
import 'modules_state.dart';

/// Figures for finance, reports and the dashboard. Every number here is
/// added up from the user's own records (transactions, crops, harvests);
/// nothing is stored or estimated.

DateTime monthOf(DateTime d) => DateTime(d.year, d.month);

/// The [n] calendar months up to and including this one, oldest first.
List<DateTime> lastMonths(int n, {DateTime? until}) {
  final now = until ?? Clock.today;
  return [for (var i = n - 1; i >= 0; i--) DateTime(now.year, now.month - i)];
}

/// A stretch of whole months.
class FinancePeriod {
  const FinancePeriod(this.label, this.months);

  final String label;
  final List<DateTime> months;

  DateTime get from => months.first;

  /// First moment after the period.
  DateTime get to => DateTime(months.last.year, months.last.month + 1);

  bool contains(DateTime d) => !d.isBefore(from) && d.isBefore(to);

  /// The same number of months just before this period.
  FinancePeriod get previous => FinancePeriod(
    'Previous',
    lastMonths(months.length, until: DateTime(from.year, from.month - 1)),
  );
}

/// Pakistan's two crop seasons: Kharif (May–Oct) and Rabi (Nov–Apr).
class CropSeason {
  const CropSeason(this.rabi, this.startYear);

  final bool rabi;
  final int startYear;

  factory CropSeason.of(DateTime d) {
    if (d.month >= 5 && d.month <= 10) return CropSeason(false, d.year);
    return CropSeason(true, d.month >= 11 ? d.year : d.year - 1);
  }

  DateTime get start => rabi ? DateTime(startYear, 11) : DateTime(startYear, 5);
  DateTime get end => DateTime(start.year, start.month + 6);

  CropSeason get previous =>
      rabi ? CropSeason(false, startYear) : CropSeason(true, startYear - 1);

  String get label => rabi
      ? 'Rabi ${startYear % 100}–${(startYear + 1) % 100}'
      : 'Kharif ${startYear % 100}';

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);

  /// The season's months up to today.
  List<DateTime> get monthsSoFar {
    final today = monthOf(Clock.today);
    return [
      for (
        var m = start;
        !m.isAfter(today) && m.isBefore(end);
        m = DateTime(m.year, m.month + 1)
      )
        m,
    ];
  }
}

String periodLabel(List<DateTime> months) {
  if (months.isEmpty) return '';
  final a = months.first, b = months.last;
  if (a.year == b.year) {
    return a.month == b.month
        ? '${Fmt.monthShort(a.month)} ${a.year}'
        : '${Fmt.monthShort(a.month)}–${Fmt.monthShort(b.month)} ${b.year}';
  }
  return '${Fmt.monthShort(a.month)} ${a.year} – ${Fmt.monthShort(b.month)} ${b.year}';
}

FinancePeriod periodFor(ReportPeriod p) => switch (p) {
  ReportPeriod.season => () {
    final s = CropSeason.of(Clock.today);
    return FinancePeriod(s.label, s.monthsSoFar);
  }(),
  ReportPeriod.sixMonths => () {
    final m = lastMonths(6);
    return FinancePeriod(periodLabel(m), m);
  }(),
  ReportPeriod.year => () {
    final m = lastMonths(12);
    return FinancePeriod(periodLabel(m), m);
  }(),
};

List<MonthlyFinance> monthlyTotals(
  List<Transaction> txs,
  List<DateTime> months,
) {
  final revenue = {for (final m in months) m: 0};
  final expenses = {for (final m in months) m: 0};
  for (final t in txs) {
    final m = monthOf(t.date);
    if (!revenue.containsKey(m)) continue;
    if (t.isIncome) {
      revenue[m] = revenue[m]! + t.amount;
    } else {
      expenses[m] = expenses[m]! - t.amount;
    }
  }
  return [
    for (final m in months)
      MonthlyFinance(Fmt.monthShort(m.month), revenue[m]!, expenses[m]!),
  ];
}

class FinanceSummary {
  const FinanceSummary({
    required this.period,
    required this.months,
    required this.revenue,
    required this.expenses,
    required this.changeVsLast,
    required this.breakdown,
    required this.count,
  });

  final FinancePeriod period;
  final List<MonthlyFinance> months;
  final int revenue;
  final int expenses;

  /// Profit change against the previous period of the same length; null
  /// when there is nothing to compare with.
  final double? changeVsLast;

  /// Spending by category, largest first.
  final List<ExpenseSlice> breakdown;

  /// Number of transactions in the period.
  final int count;

  int get profit => revenue - expenses;
  double get margin => revenue == 0 ? 0 : profit / revenue;
  bool get isEmpty => count == 0;
}

FinanceSummary summarise(List<Transaction> txs, FinancePeriod period) {
  final inPeriod = txs.where((t) => period.contains(t.date)).toList();
  final months = monthlyTotals(inPeriod, period.months);
  final revenue = months.fold<int>(0, (a, m) => a + m.revenue);
  final expenses = months.fold<int>(0, (a, m) => a + m.expenses);
  final prev = period.previous;
  final prevTx = txs.where((t) => prev.contains(t.date)).toList();
  final prevProfit = prevTx.fold<int>(0, (a, t) => a + t.amount);
  final profit = revenue - expenses;
  final byCategory = <String, int>{};
  for (final t in inPeriod.where((t) => !t.isIncome)) {
    byCategory.update(
      t.category,
      (v) => v - t.amount,
      ifAbsent: () => -t.amount,
    );
  }
  final breakdown = [
    for (final e in byCategory.entries)
      ExpenseSlice(e.key, e.value, Categories.iconFor(e.key)),
  ]..sort((a, b) => b.amount.compareTo(a.amount));
  return FinanceSummary(
    period: period,
    months: months,
    revenue: revenue,
    expenses: expenses,
    changeVsLast: prevTx.isEmpty || prevProfit == 0
        ? null
        : (profit - prevProfit) / prevProfit.abs(),
    breakdown: breakdown,
    count: inPeriod.length,
  );
}

/// Totals for the period picked on the reports screens.
final financeSummaryProvider = Provider<FinanceSummary>((ref) {
  final period = periodFor(ref.watch(reportPeriodProvider));
  return summarise(ref.watch(transactionsProvider), period);
});

/// The last six months, for the dashboard and finance overview.
final sixMonthSummaryProvider = Provider<FinanceSummary>((ref) {
  final m = lastMonths(6);
  return summarise(
    ref.watch(transactionsProvider),
    FinancePeriod(periodLabel(m), m),
  );
});

/// The current crop season so far.
final seasonSummaryProvider = Provider<FinanceSummary>((ref) {
  final s = CropSeason.of(Clock.today);
  return summarise(
    ref.watch(transactionsProvider),
    FinancePeriod(s.label, s.monthsSoFar),
  );
});

/// The last twelve months.
final yearSummaryProvider = Provider<FinanceSummary>((ref) {
  final m = lastMonths(12);
  return summarise(
    ref.watch(transactionsProvider),
    FinancePeriod(periodLabel(m), m),
  );
});

/// Income, cost and area per crop type, from the crops being grown and the
/// money recorded against them.
final cropProfitsProvider = Provider<List<CropProfit>>((ref) {
  final crops = ref.watch(activeCropsProvider);
  final txs = ref.watch(transactionsProvider);
  final byType = <String, (CropType, int, int, double)>{};
  for (final c in crops) {
    final revenue = txs
        .where((t) => t.isIncome && t.cropId == c.id)
        .fold<int>(0, (a, t) => a + t.amount);
    final prev = byType[c.crop.id];
    byType[c.crop.id] = (
      c.crop,
      (prev?.$2 ?? 0) + revenue,
      (prev?.$3 ?? 0) + c.costToDate,
      (prev?.$4 ?? 0) + c.acres,
    );
  }
  return [for (final v in byType.values) CropProfit(v.$1, v.$2, v.$3, v.$4)]
    ..sort((a, b) => b.profit.compareTo(a.profit));
});

/// The last [count] crop seasons that have any money recorded, oldest
/// first.
final seasonsProvider = Provider<List<SeasonSummary>>((ref) {
  final txs = ref.watch(transactionsProvider);
  if (txs.isEmpty) return const [];
  var s = CropSeason.of(Clock.today);
  final out = <SeasonSummary>[];
  for (var i = 0; i < 6; i++) {
    final inSeason = txs.where((t) => s.contains(t.date));
    if (inSeason.isNotEmpty) {
      out.add(
        SeasonSummary(
          s.label,
          inSeason.where((t) => t.isIncome).fold(0, (a, t) => a + t.amount),
          inSeason.where((t) => !t.isIncome).fold(0, (a, t) => a - t.amount),
        ),
      );
    }
    s = s.previous;
  }
  return out.reversed.toList();
});

/// Yield per acre from recorded harvests, per crop type and season.
class YieldStat {
  const YieldStat(this.crop, this.season, this.perAcre, this.unit);

  final CropType crop;
  final String season;
  final double perAcre;
  final String unit;
}

/// Harvested quantity per acre for each crop type and season, from harvests
/// whose crop record has a known area. Oldest season first.
final yieldStatsProvider = Provider<List<YieldStat>>((ref) {
  final crops = {for (final c in ref.watch(cropsData.list)) c.id: c};
  final groups =
      <
        String,
        ({
          CropType crop,
          CropSeason season,
          double qty,
          Map<String, double> acres,
          String unit,
        })
      >{};
  for (final h in ref.watch(harvestsProvider)) {
    final crop = crops[h.cropId];
    if (crop == null || crop.acres <= 0 || h.quantity <= 0) continue;
    final season = CropSeason.of(h.date);
    final key = '${h.crop.id}|${season.label}';
    final prev = groups[key];
    // Units differ between crops but not within one crop; keep the first.
    if (prev != null && prev.unit != h.unit) continue;
    groups[key] = (
      crop: h.crop,
      season: season,
      qty: (prev?.qty ?? 0) + h.quantity,
      acres: {...?prev?.acres, crop.id: crop.acres},
      unit: h.unit,
    );
  }
  final list = groups.values.toList()
    ..sort((a, b) => a.season.start.compareTo(b.season.start));
  return [
    for (final g in list)
      // Per acre needs an area: crops recorded without one are left out
      // rather than shown as an infinite yield.
      if (g.acres.values.fold<double>(0, (a, v) => a + v) case final acres
          when acres > 0)
        YieldStat(g.crop, g.season.label, g.qty / acres, g.unit),
  ];
});

/// Every expense category with a budget or with spending this season: the
/// budget the user set and what the season's expenses add up to.
final categoryBudgetsProvider = Provider<List<CategoryBudget>>((ref) {
  final budgets = {
    for (final b in ref.watch(budgetsData.list)) b.category: b.amount,
  };
  final season = CropSeason.of(Clock.today);
  final spent = <String, int>{};
  for (final t in ref.watch(transactionsProvider)) {
    if (t.isIncome || !season.contains(t.date)) continue;
    spent.update(t.category, (v) => v - t.amount, ifAbsent: () => -t.amount);
  }
  final labels = <String>{
    for (final (l, _) in Categories.expense) l,
    ...budgets.keys,
    ...spent.keys,
  };
  return [
    for (final l in labels)
      if ((budgets[l] ?? 0) > 0 || (spent[l] ?? 0) > 0)
        CategoryBudget(
          l,
          Categories.iconFor(l),
          budgets[l] ?? 0,
          spent[l] ?? 0,
        ),
  ]..sort((a, b) {
    final u = b.used.compareTo(a.used);
    return u != 0 ? u : b.spent.compareTo(a.spent);
  });
});

/// Sets (or with 0, clears) the season budget for [category].
Future<void> setBudget(WidgetRef ref, String category, int amount) async {
  final n = ref.read(budgetsData.list.notifier);
  if (amount <= 0) {
    await n.remove(Budget.idFor(category));
  } else {
    await n.add(Budget(category: category, amount: amount));
  }
}
