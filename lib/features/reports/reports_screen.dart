import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../state/analytics_state.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import 'analytics_screens.dart' show ReportCsv;

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  int? _slice;

  void _select(ReportPeriod p) {
    if (p == ref.read(reportPeriodProvider)) return;
    ref.read(reportPeriodProvider.notifier).select(p);
    setState(() => _slice = null);
  }

  @override
  Widget build(BuildContext context) {
    final period = ref.watch(reportPeriodProvider);
    final summary = ref.watch(financeSummaryProvider);
    final months = summary.months;
    final revenue = summary.revenue;
    final expenses = summary.expenses;
    final profit = summary.profit;
    const scale = 1.0;
    final slices = summary.breakdown;
    final periodLabel = summary.period.label;
    final cropProfits = ref.watch(cropProfitsProvider);
    final seasons = ref.watch(seasonsProvider);
    final maxCrop = cropProfits.fold<int>(
      0,
      (a, c) => [a, c.revenue, c.cost].reduce((x, y) => x > y ? x : y),
    );
    final txState = ref.watch(transactionsData.stream);
    final loading = txState.isLoading && !txState.hasValue;

    final side = Responsive.sidePadding(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, 16, side, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: PageTitle(
                            eyebrow: 'Reports & analytics',
                            title: 'Reports',
                            subtitle: 'All farms · $periodLabel',
                            compact: Responsive.isCompact(context),
                          ),
                        ),
                        HeaderAction(
                          icon: PhosphorIconsRegular.export,
                          tooltip: 'Export report',
                          onPressed: () => _showExport(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SegmentedTabs(
                      labels: [for (final p in ReportPeriod.values) p.label],
                      index: period.index,
                      onChanged: (i) => _select(ReportPeriod.values[i]),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: side),
              sliver: SliverToBoxAdapter(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: loading
                      ? const LoadingStateWidget(
                          key: ValueKey('loading'),
                          chart: true,
                          cards: 3,
                        )
                      : Column(
                          key: ValueKey(period),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // KPIs
                            Row(
                              children: [
                                Expanded(
                                  child: _Kpi(
                                    label: 'Revenue',
                                    value: Fmt.rsCompact(revenue),
                                    icon: PhosphorIconsRegular.arrowDownLeft,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _Kpi(
                                    label: 'Expenses',
                                    value: Fmt.rsCompact(expenses),
                                    icon: PhosphorIconsRegular.arrowUpRight,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _Kpi(
                                    label: 'Net profit',
                                    value: Fmt.rsCompact(profit),
                                    icon: PhosphorIconsRegular.trendUp,
                                    highlight: true,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),
                            const SectionHeader(title: 'Explore reports'),
                            const SizedBox(height: 14),
                            ResponsiveGrid(
                              minItemWidth: 150,
                              minColumns: 2,
                              maxColumns: 4,
                              children: [
                                ModuleTile(
                                  icon: PhosphorIconsRegular.plant,
                                  title: 'Crop performance',
                                  subtitle: 'Yield & profit by crop',
                                  onTap: () => context.open(
                                    Routes.cropPerformanceReport,
                                  ),
                                ),
                                ModuleTile(
                                  icon: PhosphorIconsRegular.trendDown,
                                  title: 'Expense analysis',
                                  subtitle: 'Where money goes',
                                  onTap: () =>
                                      context.open(Routes.expenseAnalysis),
                                ),
                                ModuleTile(
                                  icon: PhosphorIconsRegular.trendUp,
                                  title: 'Revenue analysis',
                                  subtitle: 'Sales & buyers',
                                  onTap: () =>
                                      context.open(Routes.revenueAnalysis),
                                ),
                                ModuleTile(
                                  icon: PhosphorIconsRegular.grains,
                                  title: 'Yield comparison',
                                  subtitle: 'You vs district',
                                  onTap: () =>
                                      context.open(Routes.yieldComparison),
                                ),
                                ModuleTile(
                                  icon: PhosphorIconsRegular.calendarDots,
                                  title: 'Seasons',
                                  subtitle: 'Season by season',
                                  onTap: () =>
                                      context.open(Routes.seasonalComparison),
                                ),
                                ModuleTile(
                                  icon: PhosphorIconsRegular.chartLineUp,
                                  title: 'Profitability',
                                  subtitle: 'Margins & per acre',
                                  onTap: () =>
                                      context.open(Routes.profitability),
                                ),
                                ModuleTile(
                                  icon: PhosphorIconsRegular.coins,
                                  title: 'Crop-wise profit',
                                  subtitle: 'Ranked by profit',
                                  onTap: () =>
                                      context.open(Routes.cropProfitability),
                                ),
                                ModuleTile(
                                  icon: PhosphorIconsRegular.fileText,
                                  title: 'Statements',
                                  subtitle: 'P&L, cash flow',
                                  onTap: () =>
                                      context.open(Routes.financialReports),
                                ),
                              ],
                            ),
                            const SizedBox(height: 28),
                            SectionHeader(
                              title: 'Financial performance',
                              subtitle:
                                  'Tap or drag the chart to inspect a month',
                              actionLabel: 'Profit',
                              onAction: () =>
                                  context.open(Routes.profitability),
                            ),
                            const SizedBox(height: 14),
                            AppCard(
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                18,
                                14,
                                12,
                              ),
                              child: Column(
                                children: [
                                  AreaChart(
                                    height: 200,
                                    labels: [for (final m in months) m.month],
                                    initialSelection: months.length - 1,
                                    series: [
                                      ChartSeries(
                                        name: 'Revenue',
                                        values: [
                                          for (final m in months) m.revenue,
                                        ],
                                        color: AppColors.forest,
                                        filled: true,
                                      ),
                                      ChartSeries(
                                        name: 'Profit',
                                        values: [
                                          for (final m in months)
                                            m.profit < 0 ? 0 : m.profit,
                                        ],
                                        color: AppColors.fresh,
                                        dashed: true,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      ChartLegend(
                                        color: AppColors.forest,
                                        label: 'Revenue',
                                      ),
                                      SizedBox(width: 18),
                                      ChartLegend(
                                        color: AppColors.fresh,
                                        label: 'Profit',
                                        dashed: true,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 28),
                            SectionHeader(
                              title: 'Expense distribution',
                              actionLabel: 'Analyse',
                              onAction: () =>
                                  context.open(Routes.expenseAnalysis),
                            ),
                            const SizedBox(height: 14),
                            AppCard(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                children: [
                                  DonutChart(
                                    size: 184,
                                    thickness: 24,
                                    highlight: _slice,
                                    segments: [
                                      for (var i = 0; i < slices.length; i++)
                                        DonutSegment(
                                          slices[i].amount.toDouble(),
                                          AppColors.chartRamp[i],
                                        ),
                                    ],
                                    center: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          _slice == null
                                              ? 'Total spent'
                                              : slices[_slice!].label,
                                          style: AppTypography.micro,
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          Fmt.rsCompact(
                                            _slice == null
                                                ? expenses
                                                : slices[_slice!].amount,
                                          ),
                                          style: AppTypography.numberM,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  for (var i = 0; i < slices.length; i++)
                                    Pressable(
                                      onTap: () => setState(
                                        () => _slice = _slice == i ? null : i,
                                      ),
                                      scale: 0.98,
                                      semanticLabel: slices[i].label,
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 200,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _slice == i
                                              ? AppColors.mint
                                              : Colors.transparent,
                                          borderRadius: AppRadius.brSm,
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 10,
                                              height: 10,
                                              decoration: BoxDecoration(
                                                color: AppColors.chartRamp[i],
                                                borderRadius:
                                                    BorderRadius.circular(3),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Icon(
                                              slices[i].icon,
                                              size: 16,
                                              color: AppColors.textSecondary,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                slices[i].label,
                                                style: AppTypography.body
                                                    .copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                            ),
                                            Text(
                                              Fmt.percent(
                                                slices[i].amount / expenses,
                                              ),
                                              style: AppTypography.caption,
                                            ),
                                            const SizedBox(width: 12),
                                            SizedBox(
                                              width: 76,
                                              child: Text(
                                                Fmt.rsCompact(slices[i].amount),
                                                textAlign: TextAlign.right,
                                                style: AppTypography.numberS,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 28),
                            SectionHeader(
                              title: 'Crop profitability',
                              subtitle: 'Revenue vs. cost per crop',
                              actionLabel: 'Details',
                              onAction: () =>
                                  context.open(Routes.cropProfitability),
                            ),
                            const SizedBox(height: 14),
                            AppCard(
                              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                              child: Column(
                                children: [
                                  if (cropProfits.isEmpty)
                                    const EmptyStateWidget(
                                      compact: true,
                                      icon: PhosphorIconsRegular.plant,
                                      title: 'No crops to compare',
                                      message:
                                          'Add crops and record their costs and sales to compare them here.',
                                    ),
                                  for (final c in cropProfits)
                                    _CropProfitRow(
                                      profit: c,
                                      scale: scale,
                                      max: maxCrop == 0 ? 1 : maxCrop * scale,
                                    ),
                                  const SizedBox(height: 4),
                                  const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      ChartLegend(
                                        color: AppColors.forest,
                                        label: 'Revenue',
                                      ),
                                      SizedBox(width: 18),
                                      ChartLegend(
                                        color: AppColors.sprout,
                                        label: 'Cost',
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                ],
                              ),
                            ),
                            const SizedBox(height: 28),
                            SectionHeader(
                              title: 'Seasonal comparison',
                              subtitle: 'Last three seasons',
                              actionLabel: 'Details',
                              onAction: () =>
                                  context.open(Routes.seasonalComparison),
                            ),
                            const SizedBox(height: 14),
                            if (seasons.isEmpty)
                              const AppCard(
                                child: EmptyStateWidget(
                                  compact: true,
                                  icon: PhosphorIconsRegular.chartBar,
                                  title: 'No seasons recorded yet',
                                  message:
                                      'Seasons appear here once money is recorded in them.',
                                ),
                              )
                            else
                              _SeasonChart(seasons: seasons),
                            const SizedBox(height: 16),
                            _InsightCard(crops: cropProfits, seasons: seasons),
                          ],
                        ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: NavClearance()),
          ],
        ),
      ),
    );
  }

  void _showExport(BuildContext context) {
    final summary = ref.read(financeSummaryProvider);
    final period = summary.period;
    final txs = ref
        .read(transactionsProvider)
        .where((t) => period.contains(t.date))
        .toList();

    Future<void> copy(BuildContext sheet, String text, String what) async {
      await Clipboard.setData(ClipboardData(text: text));
      if (!sheet.mounted) return;
      Navigator.pop(sheet);
      if (context.mounted) {
        showToast(context, '$what copied.', icon: PhosphorIconsFill.copy);
      }
    }

    showAppBottomSheet<void>(
      context: context,
      title: 'Export report',
      subtitle:
          'Share your farm\'s performance with family, partners or your bank.',
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetActionTile(
            icon: PhosphorIconsRegular.fileCsv,
            title: 'Transactions (CSV)',
            subtitle: txs.isEmpty
                ? 'Nothing recorded in ${period.label.toLowerCase()}'
                : '${txs.length} records in ${period.label.toLowerCase()}, for a spreadsheet',
            onTap: txs.isEmpty
                ? null
                : () => copy(sheet, ReportCsv.ledger(txs), 'Transactions'),
          ),
          SheetActionTile(
            icon: PhosphorIconsRegular.clipboardText,
            title: 'Text summary',
            subtitle: 'Totals to paste into WhatsApp or a message',
            onTap: () => copy(sheet, _summaryText(summary), 'Summary'),
          ),
          SheetActionTile(
            icon: PhosphorIconsRegular.fileText,
            title: 'Financial statements',
            subtitle: 'Profit & loss, cash flow and crop results',
            onTap: () {
              Navigator.pop(sheet);
              context.open(Routes.financialReports);
            },
          ),
        ],
      ),
    );
  }

  /// A plain-text version of the headline figures, from the same numbers
  /// the screen shows.
  static String _summaryText(FinanceSummary s) {
    final p = s.period;
    String month(DateTime d) => '${Fmt.monthShort(d.month)} ${d.year}';
    final range = p.months.length == 1
        ? month(p.from)
        : '${month(p.from)} – ${month(p.months.last)}';
    return [
      'GrowLedger farm summary · ${p.label} ($range)',
      'Income: ${Fmt.rs(s.revenue)}',
      'Expenses: ${Fmt.rs(s.expenses)}',
      'Net profit: ${Fmt.rs(s.profit)}',
      if (s.revenue > 0) 'Margin: ${Fmt.percent(s.profit / s.revenue)}',
      if (s.breakdown.isNotEmpty) ...[
        'Biggest costs:',
        for (final b in s.breakdown.take(3)) '• ${b.label}: ${Fmt.rs(b.amount)}',
      ],
    ].join('\n');
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({
    required this.label,
    required this.value,
    required this.icon,
    this.highlight = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: highlight ? AppColors.heroGradient : null,
        color: highlight ? null : Colors.white,
        borderRadius: AppRadius.brLg,
        border: highlight
            ? null
            : Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 18,
            color: highlight ? AppColors.sprout : AppColors.primary,
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTypography.numberM.copyWith(
                color: highlight ? Colors.white : AppColors.textPrimary,
                fontSize: 17,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTypography.micro.copyWith(
              color: highlight
                  ? AppColors.textOnDarkMuted
                  : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _CropProfitRow extends StatelessWidget {
  const _CropProfitRow({
    required this.profit,
    required this.scale,
    required this.max,
  });

  final CropProfit profit;
  final double scale;
  final double max;

  @override
  Widget build(BuildContext context) {
    final rev = profit.revenue * scale;
    final cost = profit.cost * scale;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: CropImage(
              crop: profit.crop,
              borderRadius: AppRadius.brSm,
              decodeWidth: 40,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(profit.crop.name, style: AppTypography.subtitle),
                    const SizedBox(width: 6),
                    Text(
                      '· ${Fmt.acres(profit.acres)}',
                      style: AppTypography.caption,
                    ),
                    const Spacer(),
                    Text(
                      '+${Fmt.rsCompact(rev - cost)}',
                      style: AppTypography.numberS.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, c) => TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 1000),
                    curve: Curves.easeOutCubic,
                    builder: (context, t, _) => Stack(
                      children: [
                        Container(
                          height: 10,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: AppRadius.brPill,
                          ),
                        ),
                        Container(
                          height: 10,
                          width: c.maxWidth * (rev / max).clamp(0, 1) * t,
                          decoration: BoxDecoration(
                            color: AppColors.forest,
                            borderRadius: AppRadius.brPill,
                          ),
                        ),
                        Container(
                          height: 10,
                          width: c.maxWidth * (cost / max).clamp(0, 1) * t,
                          decoration: BoxDecoration(
                            color: AppColors.sprout,
                            borderRadius: AppRadius.brPill,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${Fmt.percent(profit.margin)} margin · ${Fmt.rsCompact((rev - cost) / profit.acres)}/acre',
                  style: AppTypography.micro,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SeasonChart extends StatelessWidget {
  const _SeasonChart({required this.seasons});

  final List<SeasonSummary> seasons;

  @override
  Widget build(BuildContext context) {
    // Scale by the largest bar of any kind (a season can cost more than it
    // earned), and never by zero: a season with no sales yet would
    // otherwise divide 0 by 0.
    final largest = [
      for (final s in seasons) ...[s.revenue, s.expenses, s.profit.abs()],
    ].fold<int>(0, (a, v) => v > a ? v : a);
    final maxV = largest == 0 ? 1.0 : largest.toDouble();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      child: Column(
        children: [
          SizedBox(
            height: 170,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < seasons.length; i++)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          Fmt.rsCompact(seasons[i].profit),
                          style: AppTypography.micro.copyWith(
                            color: i == seasons.length - 1
                                ? AppColors.forest
                                : AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _VBar(
                                fraction: seasons[i].revenue / maxV,
                                color: AppColors.forest,
                                delay: i * 120,
                              ),
                              const SizedBox(width: 5),
                              _VBar(
                                fraction: seasons[i].expenses / maxV,
                                color: AppColors.sprout,
                                delay: i * 120 + 60,
                              ),
                              const SizedBox(width: 5),
                              _VBar(
                                fraction: seasons[i].profit / maxV,
                                color: AppColors.fresh,
                                delay: i * 120 + 120,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < seasons.length; i++)
                Expanded(
                  child: Text(
                    seasons[i].label,
                    textAlign: TextAlign.center,
                    style: AppTypography.micro.copyWith(
                      color: i == seasons.length - 1
                          ? AppColors.forest
                          : AppColors.textSecondary,
                      fontWeight: i == seasons.length - 1
                          ? FontWeight.w800
                          : FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 6,
            children: [
              ChartLegend(color: AppColors.forest, label: 'Revenue'),
              ChartLegend(color: AppColors.sprout, label: 'Expenses'),
              ChartLegend(color: AppColors.fresh, label: 'Profit'),
            ],
          ),
        ],
      ),
    );
  }
}

class _VBar extends StatelessWidget {
  const _VBar({required this.fraction, required this.color, this.delay = 0});

  final double fraction;
  final Color color;
  final int delay;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: fraction.clamp(0.02, 1)),
      duration: Duration(milliseconds: 900 + delay),
      curve: Interval(delay / (900 + delay), 1, curve: Curves.easeOutCubic),
      builder: (context, v, _) => LayoutBuilder(
        builder: (context, c) => Container(
          width: 14,
          height: c.maxHeight * v,
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(5),
              bottom: Radius.circular(2),
            ),
          ),
        ),
      ),
    );
  }
}

/// One sentence drawn from the user's own figures; hidden when there isn't
/// enough data to say anything true.
class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.crops, required this.seasons});

  final List<CropProfit> crops;
  final List<SeasonSummary> seasons;

  @override
  Widget build(BuildContext context) {
    final sold = crops.where((c) => c.revenue > 0).toList();
    final best = sold.isEmpty
        ? null
        : sold.reduce((a, b) => a.margin > b.margin ? a : b);
    String? growth;
    if (seasons.length >= 2 && seasons[seasons.length - 2].profit != 0) {
      final a = seasons[seasons.length - 2], b = seasons.last;
      final g = (b.profit - a.profit) / a.profit.abs();
      growth =
          '${b.label} profit is ${g >= 0 ? 'up' : 'down'} ${Fmt.percent(g.abs())} on ${a.label}.';
    }
    if (best == null && growth == null) return const SizedBox.shrink();
    final text = [
      if (best != null)
        '${best.crop.name} gives your best margin at ${Fmt.percent(best.margin)}.',
      ?growth,
    ].join(' ');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.mint,
        borderRadius: AppRadius.brLg,
        border: Border.all(color: AppColors.lightGreen),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const IconBadge(
            icon: PhosphorIconsFill.lightbulb,
            size: 40,
            background: AppColors.white,
            color: AppColors.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Insight', style: AppTypography.subtitle),
                const SizedBox(height: 4),
                Text(
                  text,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.textPrimary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                const StatusChip(
                  label: 'Based on recorded data',
                  tone: ChipTone.positive,
                  icon: PhosphorIconsRegular.sealCheck,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
