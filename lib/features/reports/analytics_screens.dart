import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../data/models/models.dart';
import '../../state/analytics_state.dart';
import '../../state/app_state.dart';
import '../dashboard/dashboard_sheets.dart';
import '../crops/crop_widgets.dart';
import '../finance/finance_screens.dart';

const _medals = [Color(0xFFE9B949), Color(0xFFB8C2CC), Color(0xFFCD8B5B)];

/// Period chips shared by the analysis pages.
class _PeriodTabs extends ConsumerWidget {
  const _PeriodTabs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(reportPeriodProvider);
    return SegmentedTabs(
      labels: [for (final p in ReportPeriod.values) p.label],
      index: period.index,
      onChanged: (i) => ref
          .read(reportPeriodProvider.notifier)
          .select(ReportPeriod.values[i]),
    );
  }
}

/// Shown in place of a report when nothing was recorded in the period.
class _NoMoneyYet extends StatelessWidget {
  const _NoMoneyYet({required this.period});

  final String period;

  @override
  Widget build(BuildContext context) => AppCard(
    child: EmptyStateWidget(
      compact: true,
      icon: PhosphorIconsRegular.chartBar,
      title: 'Nothing recorded in $period',
      message:
          'This report is worked out from the income and expenses you record.',
      actionLabel: 'Add expense',
      onAction: () => showAddExpenseSheet(context),
    ),
  );
}

// -----------------------------------------------------------------------------
// Crop performance
// -----------------------------------------------------------------------------
class CropPerformanceReportScreen extends ConsumerWidget {
  const CropPerformanceReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crops = ref.watch(activeCropsProvider);
    // Crops without a projection (no expected yield or sale price yet) are
    // ranked by what has been spent on them.
    int score(ActiveCrop c) => (projectedRevenue(ref, c) ?? 0) - c.costToDate;
    final ranked = [...crops]..sort((a, b) => score(b).compareTo(score(a)));
    final latest = <String, YieldStat>{};
    for (final y in ref.watch(yieldStatsProvider)) {
      latest[y.crop.id] = y;
    }
    return PremiumPage(
      eyebrow: 'Analytics',
      title: 'Crop performance',
      subtitle: 'Progress, yield and projected profit for every crop',
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Your yield per acre', style: AppTypography.subtitle),
              Text(
                'Latest season, from recorded harvests',
                style: AppTypography.caption,
              ),
              const SizedBox(height: 16),
              if (latest.isEmpty)
                const EmptyStateWidget(
                  compact: true,
                  icon: PhosphorIconsRegular.grains,
                  title: 'No harvests recorded',
                  message:
                      'Record harvests to see the yield each crop gives per acre.',
                ),
              for (final y in latest.values) ...[
                Row(
                  children: [
                    ClipOval(
                      child: SizedBox(
                        width: 32,
                        height: 32,
                        child: CropImage(crop: y.crop, decodeWidth: 32),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(y.crop.name, style: AppTypography.label),
                          Text(
                            '${y.season} · ${y.unit} per acre',
                            style: AppTypography.micro,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      Fmt.grouped(double.parse(y.perAcre.toStringAsFixed(1))),
                      style: AppTypography.numberS,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
        Section(
          title: 'Ranked by projected profit',
          child: Column(
            children: [
              for (var i = 0; i < ranked.length; i++) ...[
                EntranceFade(
                  index: i,
                  child: _RankedCrop(crop: ranked[i], rank: i),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        AppButton(
          label: 'Compare yields across seasons',
          icon: PhosphorIconsRegular.chartBar,
          variant: AppButtonVariant.secondary,
          onPressed: () => context.open(Routes.yieldComparison),
        ),
      ],
    );
  }
}

class _RankedCrop extends ConsumerWidget {
  const _RankedCrop({required this.crop, required this.rank});

  final ActiveCrop crop;
  final int rank;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rev = projectedRevenue(ref, crop);
    final profit = rev == null ? null : rev - crop.costToDate;
    return AppCard(
      onTap: () => context.open(Routes.cropPerformance(crop.id)),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: CropImage(
                  crop: crop.crop,
                  borderRadius: AppRadius.brMd,
                  decodeWidth: 52,
                ),
              ),
              Positioned(
                left: -6,
                top: -6,
                child: Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: rank < 3 ? _medals[rank] : AppColors.surfaceMuted,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Text(
                    '${rank + 1}',
                    style: AppTypography.micro.copyWith(
                      color: rank < 3 ? Colors.white : AppColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${crop.crop.name} · ${crop.field}',
                  style: AppTypography.subtitle,
                ),
                const SizedBox(height: 2),
                Text(
                  '${Fmt.percent(crop.progress)} grown · ${Fmt.rsCompact(crop.costToDate)} spent',
                  style: AppTypography.caption,
                ),
                const SizedBox(height: 8),
                AnimatedProgressBar(value: crop.progress, height: 5),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                profit == null ? '—' : Fmt.rsCompact(profit),
                style: AppTypography.numberS.copyWith(color: AppColors.primary),
              ),
              Text(
                profit == null ? 'no projection' : 'projected',
                style: AppTypography.micro,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Expense analysis
// -----------------------------------------------------------------------------
class ExpenseAnalysisScreen extends ConsumerWidget {
  const ExpenseAnalysisScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(financeSummaryProvider);
    final months = summary.months;
    final total = summary.expenses;
    final acres = ref
        .watch(farmsProvider)
        .fold<double>(0, (a, f) => a + f.acres);
    final largest =
        ref
            .watch(transactionsProvider)
            .where((t) => !t.isIncome && summary.period.contains(t.date))
            .toList()
          ..sort((a, b) => a.amount.compareTo(b.amount));
    final peak = months.reduce((a, b) => a.expenses > b.expenses ? a : b);
    final top = summary.breakdown.firstOrNull;

    return PremiumPage(
      eyebrow: 'Analytics',
      title: 'Expense analysis',
      subtitle: 'Understand where and when money is spent',
      header: const _PeriodTabs(),
      children: [
        if (total == 0)
          _NoMoneyYet(period: summary.period.label)
        else ...[
          MetricGrid(
            children: [
              MetricTile(
                icon: PhosphorIconsRegular.wallet,
                value: Fmt.rsCompact(total),
                label: 'Total expenses',
              ),
              MetricTile(
                icon: PhosphorIconsRegular.ruler,
                value: acres > 0 ? Fmt.rsCompact(total / acres) : '–',
                label: 'Cost per acre',
              ),
              MetricTile(
                icon: PhosphorIconsRegular.calendarBlank,
                value: peak.month,
                label: 'Highest month · ${Fmt.rsCompact(peak.expenses)}',
                tone: ChipTone.warning,
              ),
            ],
          ),
          Section(
            title: 'Monthly spending',
            child: AppCard(
              child: GroupedBarChart(
                colors: const [AppColors.forest],
                initialSelection: months.length - 1,
                valueFormatter: (v) => Fmt.rsCompact(v),
                groups: [
                  for (final m in months)
                    BarGroup(m.month, [m.expenses.toDouble()]),
                ],
              ),
            ),
          ),
          Section(
            title: 'By category',
            actionLabel: 'Budgets',
            onAction: () => context.open(Routes.expenseCategories),
            child: AppCard(
              child: DistributionBars(
                items: [
                  for (final s in summary.breakdown)
                    BarItem(
                      s.label,
                      s.amount.toDouble(),
                      icon: s.icon,
                      trailing: Fmt.rsCompact(s.amount),
                    ),
                ],
              ),
            ),
          ),
          if (top != null) ...[
            const SizedBox(height: 12),
            InsightBanner(
              tone: BannerTone.info,
              title: '${top.label} is your biggest cost',
              message:
                  '${Fmt.percent(top.amount / total)} of spending in ${summary.period.label} (${Fmt.rs(top.amount)}).',
            ),
          ],
          Section(
            title: 'Largest expenses',
            child: ListCard(
              children: [
                for (final t in largest.take(5))
                  TransactionTile(
                    t: t,
                    onTap: () => context.open(Routes.transaction(t.id)),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Revenue analysis
// -----------------------------------------------------------------------------
class RevenueAnalysisScreen extends ConsumerWidget {
  const RevenueAnalysisScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(financeSummaryProvider);
    final months = summary.months;
    final total = summary.revenue;
    final income = ref
        .watch(transactionsProvider)
        .where((t) => t.isIncome && summary.period.contains(t.date));
    final byBuyer = <String, int>{};
    for (final t in income) {
      final k = (t.party ?? '').trim().isEmpty ? 'Not named' : t.party!.trim();
      byBuyer[k] = (byBuyer[k] ?? 0) + t.amount;
    }
    final buyers = byBuyer.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final best = months.reduce((a, b) => a.revenue > b.revenue ? a : b);
    final crops = [
      for (final c in ref.watch(cropProfitsProvider))
        if (c.revenue > 0) c,
    ]..sort((a, b) => b.revenue.compareTo(a.revenue));

    return PremiumPage(
      eyebrow: 'Analytics',
      title: 'Revenue analysis',
      subtitle: 'Sales by month, crop and buyer',
      header: const _PeriodTabs(),
      children: [
        if (total == 0)
          AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.trendUp,
              title: 'No sales in ${summary.period.label}',
              message:
                  'Record a harvest sale or other income and it shows up here.',
              actionLabel: 'Add income',
              onAction: () => showAddIncomeSheet(context),
            ),
          )
        else ...[
          HeroSummaryCard(
            icon: PhosphorIconsFill.trendUp,
            label: 'Revenue · ${summary.period.label}',
            value: Fmt.rs(total),
            metrics: [
              HeroMetric('Best month', best.month),
              HeroMetric('Monthly avg', Fmt.rsCompact(total / months.length)),
              HeroMetric('Buyers', '${buyers.length}'),
            ],
          ),
          Section(
            title: 'Revenue trend',
            child: AppCard(
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
              child: AreaChart(
                height: 190,
                labels: [for (final m in months) m.month],
                initialSelection: months.length - 1,
                series: [
                  ChartSeries(
                    name: 'Revenue',
                    values: [for (final m in months) m.revenue],
                    color: AppColors.forest,
                    filled: true,
                  ),
                ],
              ),
            ),
          ),
          if (crops.isNotEmpty)
            Section(
              title: 'By crop',
              child: AppCard(
                child: DistributionBars(
                  items: [
                    for (final c in crops)
                      BarItem(
                        c.crop.name,
                        c.revenue.toDouble(),
                        trailing: Fmt.rsCompact(c.revenue),
                      ),
                  ],
                ),
              ),
            ),
          Section(
            title: 'Top buyers',
            child: ListCard(
              children: [
                for (var i = 0; i < buyers.length && i < 5; i++)
                  PremiumListTile(
                    leading: UserAvatar(name: buyers[i].key, size: 40),
                    title: buyers[i].key,
                    subtitle: i == 0 && buyers.length > 1
                        ? 'Your biggest buyer'
                        : null,
                    value: Fmt.rsCompact(buyers[i].value),
                    valueColor: AppColors.primary,
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Yield comparison
// -----------------------------------------------------------------------------
class YieldComparisonScreen extends ConsumerStatefulWidget {
  const YieldComparisonScreen({super.key});

  @override
  ConsumerState<YieldComparisonScreen> createState() => _YieldComparisonState();
}

class _YieldComparisonState extends ConsumerState<YieldComparisonScreen> {
  int _crop = 0;

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(yieldStatsProvider);
    final crops = <String, CropType>{
      for (final y in stats) y.crop.id: y.crop,
    }.values.toList();
    if (crops.isEmpty) {
      return PremiumPage(
        eyebrow: 'Analytics',
        title: 'Yield comparison',
        subtitle: 'Your yield per acre, season by season',
        children: [
          AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.grains,
              title: 'No harvests recorded yet',
              message:
                  'Record a harvest against one of your crops and its yield per acre shows up here.',
              actionLabel: 'Record harvest',
              onAction: () => showRecordHarvestSheet(context),
            ),
          ),
        ],
      );
    }
    final index = _crop.clamp(0, crops.length - 1);
    final c = crops[index];
    final rows = stats.where((y) => y.crop.id == c.id).toList();
    final last = rows.last;
    final prev = rows.length < 2 ? null : rows[rows.length - 2];
    final growth = prev == null || prev.perAcre == 0
        ? null
        : last.perAcre / prev.perAcre - 1;
    return PremiumPage(
      eyebrow: 'Analytics',
      title: 'Yield comparison',
      subtitle: 'Your yield per acre, season by season',
      filters: crops.length < 2
          ? null
          : FilterBar(
              fullWidth: true,
              labels: [for (final c in crops) c.name],
              index: index,
              onChanged: (i) => setState(() => _crop = i),
            ),
      children: [
        MetricGrid(
          children: [
            MetricTile(
              icon: PhosphorIconsRegular.grains,
              value: Fmt.grouped(last.perAcre),
              label: '${last.unit}/acre · ${last.season}',
            ),
            MetricTile(
              icon: PhosphorIconsRegular.trendUp,
              value: growth == null
                  ? '—'
                  : '${growth >= 0 ? '+' : ''}${Fmt.percent(growth)}',
              label: 'Change vs last season',
            ),
            MetricTile(
              icon: PhosphorIconsRegular.calendarBlank,
              value: '${rows.length}',
              label: rows.length == 1 ? 'Season recorded' : 'Seasons recorded',
            ),
          ],
        ),
        Section(
          title: '${c.name} yield',
          subtitle: '${last.unit} per acre',
          child: AppCard(
            child: GroupedBarChart(
              key: ValueKey(c.id),
              height: 190,
              colors: const [AppColors.primary],
              seriesNames: const ['Your farm'],
              valueFormatter: (v) => Fmt.grouped(v),
              groups: [
                for (final y in rows) BarGroup(y.season, [y.perAcre]),
              ],
            ),
          ),
        ),
        if (growth != null) ...[
          const SizedBox(height: 12),
          InsightBanner(
            tone: growth >= 0 ? BannerTone.positive : BannerTone.warning,
            title: growth >= 0
                ? '${c.name} yield up ${Fmt.percent(growth)}'
                : '${c.name} yield down ${Fmt.percent(-growth)}',
            message:
                '${Fmt.grouped(last.perAcre)} ${last.unit}/acre in ${last.season} against ${Fmt.grouped(prev!.perAcre)} in ${prev.season}.',
          ),
        ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Seasonal comparison
// -----------------------------------------------------------------------------
class SeasonalComparisonScreen extends ConsumerWidget {
  const SeasonalComparisonScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seasons = ref.watch(seasonsProvider);
    if (seasons.isEmpty) {
      return PremiumPage(
        eyebrow: 'Analytics',
        title: 'Seasonal comparison',
        subtitle: 'How each season performed',
        children: [
          AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.calendarBlank,
              title: 'No seasons to compare yet',
              message:
                  'Each Rabi and Kharif season appears here once income or expenses are recorded in it.',
              actionLabel: 'Add expense',
              onAction: () => showAddExpenseSheet(context),
            ),
          ),
        ],
      );
    }
    final best = seasons.reduce((a, b) => a.profit > b.profit ? a : b);
    String margin(SeasonSummary s) =>
        s.revenue == 0 ? '—' : Fmt.percent(s.profit / s.revenue);
    return PremiumPage(
      eyebrow: 'Analytics',
      title: 'Seasonal comparison',
      subtitle: 'How each season performed',
      children: [
        AppCard(
          child: GroupedBarChart(
            height: 200,
            colors: const [AppColors.forest, AppColors.sprout, AppColors.fresh],
            seriesNames: const ['Revenue', 'Expenses', 'Profit'],
            valueFormatter: (v) => Fmt.rsCompact(v),
            initialSelection: seasons.length - 1,
            groups: [
              for (final s in seasons)
                BarGroup(s.label, [
                  s.revenue.toDouble(),
                  s.expenses.toDouble(),
                  s.profit < 0 ? 0 : s.profit.toDouble(),
                ]),
            ],
          ),
        ),
        if (seasons.length > 1 && best.profit > 0) ...[
          const SizedBox(height: 12),
          InsightBanner(
            title: '${best.label} was your best season',
            message: best.revenue == 0
                ? 'Profit of ${Fmt.rsCompact(best.profit)}.'
                : 'Profit of ${Fmt.rsCompact(best.profit)} at a ${margin(best)} margin.',
          ),
        ],
        Section(
          title: 'Season by season',
          child: Column(
            children: [
              for (var i = seasons.length - 1; i >= 0; i--) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              seasons[i].label,
                              style: AppTypography.title,
                            ),
                          ),
                          if (i > 0 && seasons[i - 1].profit != 0)
                            TrendBadge(
                              label: Fmt.percent(
                                ((seasons[i].profit - seasons[i - 1].profit) /
                                        seasons[i - 1].profit.abs())
                                    .abs(),
                              ),
                              up: seasons[i].profit >= seasons[i - 1].profit,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: MiniStat(
                              label: 'Revenue',
                              value: Fmt.rsCompact(seasons[i].revenue),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: MiniStat(
                              label: 'Expenses',
                              value: Fmt.rsCompact(seasons[i].expenses),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: MiniStat(
                              label: 'Margin',
                              value: margin(seasons[i]),
                              background: AppColors.mint,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Profitability overview
// -----------------------------------------------------------------------------
class ProfitabilityScreen extends ConsumerWidget {
  const ProfitabilityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(financeSummaryProvider);
    final months = summary.months;
    final revenue = summary.revenue;
    final expenses = summary.expenses;
    final profit = summary.profit;
    final acres = ref
        .watch(farmsProvider)
        .fold<double>(0, (a, f) => a + f.acres);
    final lossMonths = months.where((m) => m.profit < 0).toList();
    return PremiumPage(
      eyebrow: 'Analytics',
      title: 'Profitability',
      subtitle: 'Margins, profit per acre and the months that drove them',
      header: const _PeriodTabs(),
      children: [
        if (summary.isEmpty)
          _NoMoneyYet(period: summary.period.label)
        else ...[
          HeroSummaryCard(
            icon: PhosphorIconsFill.chartLineUp,
            label: 'Net profit · ${summary.period.label}',
            value: '${profit < 0 ? '−' : ''}${Fmt.rs(profit.abs())}',
            badge: revenue == 0
                ? null
                : TrendBadge(
                    label: Fmt.percent(summary.margin.abs()),
                    up: profit >= 0,
                    onDark: true,
                  ),
            metrics: [
              HeroMetric(
                'Per acre',
                acres > 0 ? Fmt.rsCompact(profit / acres) : '—',
              ),
              HeroMetric(
                'Cost ratio',
                revenue == 0 ? '—' : Fmt.percent(expenses / revenue),
              ),
              HeroMetric('Loss months', '${lossMonths.length}'),
            ],
          ),
          Section(
            title: 'Monthly profit',
            child: AppCard(
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
              child: AreaChart(
                height: 190,
                labels: [for (final m in months) m.month],
                initialSelection: months.length - 1,
                series: [
                  ChartSeries(
                    name: 'Profit',
                    values: [
                      for (final m in months) m.profit < 0 ? 0 : m.profit,
                    ],
                    color: AppColors.primary,
                    filled: true,
                  ),
                ],
              ),
            ),
          ),
          if (lossMonths.isNotEmpty) ...[
            const SizedBox(height: 12),
            InsightBanner(
              tone: BannerTone.warning,
              title:
                  '${lossMonths.map((m) => m.month).join(', ')} ran at a loss',
              message:
                  'Spending in ${lossMonths.length == 1 ? 'that month' : 'those months'} was higher than income. Inputs are usually bought before harvest income arrives, so plan cash for them.',
            ),
          ],
        ],
        Section(
          title: 'Go deeper',
          child: ListCard(
            children: [
              PremiumListTile(
                icon: PhosphorIconsRegular.plant,
                title: 'Crop-wise profitability',
                subtitle: 'Profit, margin and return per acre by crop',
                onTap: () => context.open(Routes.cropProfitability),
              ),
              PremiumListTile(
                icon: PhosphorIconsRegular.trendDown,
                title: 'Expense analysis',
                onTap: () => context.open(Routes.expenseAnalysis),
              ),
              PremiumListTile(
                icon: PhosphorIconsRegular.trendUp,
                title: 'Revenue analysis',
                onTap: () => context.open(Routes.revenueAnalysis),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Crop-wise profitability
// -----------------------------------------------------------------------------
class CropProfitabilityScreen extends ConsumerWidget {
  const CropProfitabilityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = [
      for (final c in ref.watch(cropProfitsProvider))
        if (c.revenue > 0 || c.cost > 0) c,
    ];
    final total = list.fold<int>(0, (a, c) => a + c.profit);
    return PremiumPage(
      eyebrow: 'Analytics',
      title: 'Crop-wise profitability',
      subtitle: list.isEmpty
          ? 'Income and costs recorded against each crop'
          : 'Crops you are growing · ${total < 0 ? '−' : ''}${Fmt.rsCompact(total.abs())} net',
      children: [
        if (list.isEmpty)
          AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.plant,
              title: 'No crop money recorded yet',
              message:
                  'Expenses and sales you link to a crop (or record on its field during the season) are added up here.',
              actionLabel: 'Add expense',
              onAction: () => showAddExpenseSheet(context),
            ),
          )
        else ...[
          AppCard(
            child: GroupedBarChart(
              height: 180,
              colors: const [AppColors.forest, AppColors.sprout],
              seriesNames: const ['Revenue', 'Cost'],
              valueFormatter: (v) => Fmt.rsCompact(v),
              groups: [
                for (final c in list)
                  BarGroup(c.crop.name, [
                    c.revenue.toDouble(),
                    c.cost.toDouble(),
                  ]),
              ],
            ),
          ),
          const SizedBox(height: 20),
          ResponsiveGrid(
            minItemWidth: 300,
            maxColumns: 2,
            children: [
              for (var i = 0; i < list.length; i++)
                EntranceFade(
                  index: i,
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            ClipOval(
                              child: SizedBox(
                                width: 40,
                                height: 40,
                                child: CropImage(
                                  crop: list[i].crop,
                                  decodeWidth: 40,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    list[i].crop.name,
                                    style: AppTypography.subtitle,
                                  ),
                                  Text(
                                    '${Fmt.acres(list[i].acres)} · rank #${i + 1}',
                                    style: AppTypography.caption,
                                  ),
                                ],
                              ),
                            ),
                            if (i < 3 && list[i].profit > 0)
                              Icon(
                                PhosphorIconsFill.medal,
                                color: _medals[i],
                                size: 22,
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: MiniStat(
                                label: 'Profit',
                                value:
                                    '${list[i].profit < 0 ? '−' : ''}${Fmt.rsCompact(list[i].profit.abs())}',
                                background: AppColors.mint,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: MiniStat(
                                label: 'Margin',
                                value: list[i].revenue == 0
                                    ? '—'
                                    : Fmt.percent(list[i].margin),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: MiniStat(
                                label: 'Per acre',
                                value: list[i].acres <= 0
                                    ? '—'
                                    : Fmt.rsCompact(
                                        list[i].profit / list[i].acres,
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Financial reports
// -----------------------------------------------------------------------------
class FinancialReportsScreen extends ConsumerWidget {
  const FinancialReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(financeSummaryProvider);
    final revenue = summary.revenue;
    final expenses = summary.expenses;
    final txs = [
      for (final t in ref.watch(transactionsProvider))
        if (summary.period.contains(t.date)) t,
    ]..sort((a, b) => a.date.compareTo(b.date));
    final crops = ref.watch(cropProfitsProvider);
    final reports = <(IconData, String, String, String Function())>[
      (
        PhosphorIconsRegular.presentationChart,
        'Profit & loss statement',
        'Income, costs by category and net profit',
        () => ReportCsv.profitAndLoss(summary),
      ),
      (
        PhosphorIconsRegular.arrowsDownUp,
        'Cash flow statement',
        'Money in and out by month',
        () => ReportCsv.cashFlow(summary),
      ),
      (
        PhosphorIconsRegular.receipt,
        'Transaction ledger',
        'Every income and expense with category and party',
        () => ReportCsv.ledger(txs),
      ),
      (
        PhosphorIconsRegular.plant,
        'Crop-wise P&L',
        'Revenue, cost and profit per crop',
        () => ReportCsv.crops(crops),
      ),
    ];
    return PremiumPage(
      eyebrow: 'Analytics',
      title: 'Financial reports',
      subtitle: 'Statements from your own records, ready for your accountant',
      header: const _PeriodTabs(),
      children: [
        if (summary.isEmpty)
          _NoMoneyYet(period: summary.period.label)
        else
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Profit & loss · ${summary.period.label}',
                  style: AppTypography.subtitle,
                ),
                const SizedBox(height: 14),
                _LedgerLine('Crop sales & income', revenue, bold: true),
                const Divider(height: 18),
                for (final b in summary.breakdown)
                  _LedgerLine(b.label, -b.amount),
                if (summary.breakdown.isNotEmpty) const Divider(height: 18),
                _LedgerLine('Total expenses', -expenses, bold: true),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.mint,
                    borderRadius: AppRadius.brSm,
                  ),
                  child: _LedgerLine(
                    'Net profit',
                    revenue - expenses,
                    bold: true,
                  ),
                ),
              ],
            ),
          ),
        Section(
          title: 'Copy as spreadsheet (CSV)',
          subtitle: 'Paste into Excel, Google Sheets or a message',
          child: ListCard(
            children: [
              for (final (icon, title, sub, build) in reports)
                PremiumListTile(
                  icon: icon,
                  title: title,
                  subtitle: sub,
                  trailing: const Icon(
                    PhosphorIconsRegular.copy,
                    size: 18,
                    color: AppColors.forest,
                  ),
                  onTap: summary.isEmpty
                      ? null
                      : () => _copy(context, title, build()),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _copy(BuildContext context, String title, String csv) async {
    await Clipboard.setData(ClipboardData(text: csv));
    if (!context.mounted) return;
    showToast(
      context,
      '$title copied. Paste it into a spreadsheet.',
      icon: PhosphorIconsFill.copy,
    );
  }
}

/// Plain CSV versions of the reports, built from the same figures the
/// screens show.
abstract final class ReportCsv {
  static String _cell(Object? v) {
    final s = '${v ?? ''}';
    return s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  static String _rows(List<List<Object?>> rows) =>
      '${rows.map((r) => r.map(_cell).join(',')).join('\n')}\n';

  static String profitAndLoss(FinanceSummary s) => _rows([
    ['Profit & loss', s.period.label],
    ['Line', 'Amount (PKR)'],
    ['Crop sales & income', s.revenue],
    for (final b in s.breakdown) [b.label, -b.amount],
    ['Total expenses', -s.expenses],
    ['Net profit', s.profit],
  ]);

  static String cashFlow(FinanceSummary s) => _rows([
    ['Cash flow', s.period.label],
    ['Month', 'Money in (PKR)', 'Money out (PKR)', 'Net (PKR)'],
    for (var i = 0; i < s.months.length; i++)
      [
        '${s.months[i].month} ${s.period.months[i].year}',
        s.months[i].revenue,
        s.months[i].expenses,
        s.months[i].profit,
      ],
    ['Total', s.revenue, s.expenses, s.profit],
  ]);

  static String ledger(List<Transaction> txs) => _rows([
    [
      'Date',
      'Type',
      'Category',
      'Description',
      'Party',
      'Field',
      'Payment',
      'Amount (PKR)',
    ],
    for (final t in txs)
      [
        '${t.date.year}-${t.date.month.toString().padLeft(2, '0')}-${t.date.day.toString().padLeft(2, '0')}',
        t.isIncome ? 'Income' : 'Expense',
        t.category,
        t.title,
        t.party,
        t.field,
        t.method,
        t.amount,
      ],
  ]);

  static String crops(List<CropProfit> list) => _rows([
    ['Crop', 'Acres', 'Revenue (PKR)', 'Cost (PKR)', 'Profit (PKR)'],
    for (final c in list) [c.crop.name, c.acres, c.revenue, c.cost, c.profit],
  ]);
}

class _LedgerLine extends StatelessWidget {
  const _LedgerLine(this.label, this.amount, {this.bold = false});

  final String label;
  final int amount;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: bold ? AppTypography.subtitle : AppTypography.bodyMuted,
            ),
          ),
          Text(
            '${amount < 0 ? '−' : ''}${Fmt.rs(amount.abs())}',
            style: AppTypography.numberS.copyWith(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: amount < 0 ? AppColors.textPrimary : AppColors.forest,
            ),
          ),
        ],
      ),
    );
  }
}
