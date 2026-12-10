import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../core/widgets/cards/activity_card.dart';
import '../../data/catalog/categories.dart';
import '../../data/catalog/crop_stages.dart';
import '../../state/analytics_state.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import '../../state/modules_state.dart';
import '../activities/activity_sheets.dart';
import '../dashboard/dashboard_sheets.dart';
import 'crop_widgets.dart';

ActiveCrop? _findCrop(WidgetRef ref, String id) =>
    ref.watch(activeCropsProvider).where((c) => c.id == id).firstOrNull;

Widget _missingCrop(BuildContext context) => PremiumPage(
  title: 'Crop not found',
  children: [
    EmptyStateWidget(
      icon: PhosphorIconsRegular.plant,
      title: 'This crop is no longer active',
      message: 'It may have been harvested and closed.',
      actionLabel: 'All crops',
      onAction: () => context.open(Routes.myCrops),
    ),
  ],
);

// -----------------------------------------------------------------------------
// Crop overview
// -----------------------------------------------------------------------------
class CropOverviewScreen extends ConsumerWidget {
  const CropOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crops = ref.watch(activeCropsProvider);
    final harvests = ref.watch(harvestsProvider);
    final acres = crops.fold<double>(0, (a, c) => a + c.acres);
    final soonest = [...crops]
      ..sort((a, b) => a.daysToHarvest.compareTo(b.daysToHarvest));
    final avg = crops.isEmpty
        ? 0.0
        : crops.fold<double>(0, (a, c) => a + c.progress) / crops.length;
    final ready = crops.where((c) => c.daysToHarvest <= 30).length;
    final byCrop = <String, double>{};
    for (final c in crops) {
      byCrop[c.crop.name] = (byCrop[c.crop.name] ?? 0) + c.acres;
    }

    return PremiumPage(
      eyebrow: 'Crop management',
      title: 'Crops',
      subtitle: '${crops.length} crops on ${Fmt.acres(acres)} this season',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Add crop',
          onPressed: () => showAddCropSheet(context),
        ),
      ],
      children: [
        HeroSummaryCard(
          icon: PhosphorIconsFill.plant,
          label: 'Season progress',
          value: Fmt.percent(avg),
          caption: soonest.isEmpty
              ? 'Add a crop to start tracking'
              : 'Next harvest: ${soonest.first.crop.name} in ${soonest.first.daysToHarvest} days',
          metrics: [
            HeroMetric('Planted', Fmt.acres(acres)),
            HeroMetric('Active', '${crops.length}'),
            HeroMetric('Due in 30d', '$ready'),
          ],
        ),
        const SizedBox(height: 22),
        ShortcutRow(
          children: [
            ShortcutButton(
              icon: PhosphorIconsRegular.listBullets,
              label: 'My crops',
              onTap: () => context.open(Routes.myCrops),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.basket,
              label: 'Harvests',
              onTap: () => context.open(Routes.harvests),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.chartLineUp,
              label: 'Performance',
              onTap: () => context.open(Routes.cropPerformanceReport),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.plusCircle,
              label: 'Add crop',
              onTap: () => showAddCropSheet(context),
            ),
          ],
        ),
        Section(
          title: 'Closest to harvest',
          actionLabel: 'All crops',
          onAction: () => context.open(Routes.myCrops),
          child: crops.isEmpty
              ? AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    title: 'No crops yet',
                    message: 'Add your first crop to track its stages.',
                    actionLabel: 'Add crop',
                    onAction: () => showAddCropSheet(context),
                  ),
                )
              : Column(
                  children: [
                    for (final c in soonest.take(3)) ...[
                      CropListTile(
                        crop: c,
                        onTap: () => context.open(Routes.crop(c.id)),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
        ),
        Section(
          title: 'Area by crop',
          top: 18,
          child: AppCard(
            child: DistributionBars(
              items: [
                for (final e in byCrop.entries)
                  BarItem(e.key, e.value, trailing: Fmt.acres(e.value)),
              ],
            ),
          ),
        ),
        Section(
          title: 'Recent harvests',
          actionLabel: 'Records',
          onAction: () => context.open(Routes.harvests),
          child: ListCard(
            children: [
              for (final h in harvests.take(3))
                HarvestTile(
                  harvest: h,
                  onTap: () => context.open(Routes.harvests),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// My crops
// -----------------------------------------------------------------------------
class MyCropsScreen extends ConsumerStatefulWidget {
  const MyCropsScreen({super.key});

  @override
  ConsumerState<MyCropsScreen> createState() => _MyCropsScreenState();
}

class _MyCropsScreenState extends ConsumerState<MyCropsScreen> {
  int _filter = 0;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(activeCropsProvider);
    final q = _q.toLowerCase();
    final shown = all.where((c) {
      final f = switch (_filter) {
        1 => c.daysToHarvest > 30,
        2 => c.daysToHarvest <= 30 && c.progress < 0.85,
        3 => c.progress >= 0.85,
        _ => true,
      };
      return f &&
          (q.isEmpty ||
              c.crop.name.toLowerCase().contains(q) ||
              c.field.toLowerCase().contains(q) ||
              c.variety.toLowerCase().contains(q));
    }).toList();
    return PremiumPage(
      eyebrow: 'Crops',
      title: 'My Crops',
      subtitle: '${all.length} crops currently in the ground',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Add crop',
          onPressed: () => showAddCropSheet(context),
        ),
      ],
      header: PremiumSearchField(
        hint: 'Search crop, field or variety',
        onChanged: (v) => setState(() => _q = v),
      ),
      filters: FilterBar(
        fullWidth: true,
        labels: const ['All', 'Growing', 'Near harvest', 'Harvesting'],
        index: _filter,
        onChanged: (i) => setState(() => _filter = i),
      ),
      children: [
        if (shown.isEmpty)
          AppCard(
            child: EmptyStateWidget(
              compact: true,
              title: 'No crops match',
              message: 'Try a different filter or search.',
              actionLabel: 'Add crop',
              onAction: () => showAddCropSheet(context),
            ),
          )
        else
          ResponsiveGrid(
            minItemWidth: 330,
            maxColumns: 2,
            spacing: 10,
            children: [
              for (var i = 0; i < shown.length; i++)
                EntranceFade(
                  key: ValueKey('${shown[i].id}-$_filter'),
                  index: i,
                  child: CropListTile(
                    crop: shown[i],
                    onTap: () => context.open(Routes.crop(shown[i].id)),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Crop details
// -----------------------------------------------------------------------------
class CropDetailsScreen extends ConsumerWidget {
  const CropDetailsScreen({super.key, required this.cropId});

  final String cropId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = _findCrop(ref, cropId);
    if (c == null) return _missingCrop(context);
    final stages = CropStages.stagesFor(c.crop.id);
    final stage = stages[CropStages.currentStage(c)];
    final tasks = ref
        .watch(activitiesProvider)
        .where(
          (a) => a.field == c.field && a.status != ActivityStatus.completed,
        )
        .toList();
    final revenue = projectedRevenue(ref, c);
    final profit = revenue == null ? null : revenue - c.costToDate;

    return PremiumPage(
      eyebrow: '${c.field} · ${Fmt.acres(c.acres)}',
      title: c.crop.name,
      subtitle:
          '${c.variety} · sown ${Fmt.dayMonth(c.sownOn)} ${c.sownOn.year}',
      actions: [
        HeaderAction(
          icon: PhosphorIconsRegular.calendarPlus,
          tooltip: 'Plan activity',
          onPressed: () => showAddActivitySheet(context),
        ),
      ],
      bottomBar: Row(
        children: [
          SquareIconButton(
            icon: PhosphorIconsRegular.calendarPlus,
            tooltip: 'Plan a task',
            onPressed: () => showAddActivitySheet(context),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: PrimaryButton(
              label: 'Record harvest',
              icon: PhosphorIconsBold.basket,
              onPressed: () => showRecordHarvestSheet(context, crop: c),
            ),
          ),
        ],
      ),
      children: [
        AspectRatio(
          aspectRatio: Responsive.isTablet(context) ? 2.4 : 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CropImage(crop: c.crop, borderRadius: AppRadius.brXl),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: AppRadius.brXl,
                  gradient: AppColors.photoScrim,
                ),
              ),
              Positioned(
                left: 14,
                top: 14,
                child: StatusChip(
                  label: c.stage,
                  tone: ChipTone.active,
                  dot: true,
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Day ${c.daysSinceSowing} of ${c.totalDays}',
                            style: AppTypography.h3.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            '${c.daysToHarvest} days to harvest',
                            style: AppTypography.caption.copyWith(
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ProgressRing(
                      value: c.progress,
                      size: 54,
                      stroke: 5,
                      color: AppColors.sprout,
                      track: Colors.white.withValues(alpha: 0.25),
                      labelStyle: AppTypography.numberS.copyWith(
                        color: Colors.white,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Section(
          title: 'Growth stage',
          actionLabel: 'Stage guide',
          onAction: () => context.open(Routes.cropStages(c.id)),
          top: 22,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StageStepper(crop: c),
                const Divider(height: 22),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconBadge(icon: stage.icon, size: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Now: ${stage.name}',
                            style: AppTypography.subtitle,
                          ),
                          Text(stage.description, style: AppTypography.caption),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        InfoGrid(
          items: [
            InfoItem('Field', c.field, icon: PhosphorIconsRegular.mapPin),
            InfoItem(
              'Area',
              Fmt.acres(c.acres),
              icon: PhosphorIconsRegular.ruler,
            ),
            InfoItem('Variety', c.variety, icon: PhosphorIconsRegular.tag),
            InfoItem(
              'Sown',
              Fmt.dayMonth(c.sownOn),
              icon: PhosphorIconsRegular.calendarBlank,
            ),
            InfoItem(
              'Expected yield',
              c.expectedYield <= 0
                  ? 'Not set'
                  : '${Fmt.grouped(c.expectedYield)} ${c.yieldUnit}',
              icon: PhosphorIconsRegular.grains,
            ),
            InfoItem('Season', c.crop.season, icon: PhosphorIconsRegular.sun),
          ],
        ),
        Section(
          title: 'Economics',
          actionLabel: 'Details',
          onAction: () => context.open(Routes.cropPerformance(c.id)),
          child: AppCard(
            onTap: () => context.open(Routes.cropPerformance(c.id)),
            child: Row(
              children: [
                Expanded(
                  child: MiniStat(
                    label: 'Spent',
                    value: Fmt.rsCompact(c.costToDate),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MiniStat(
                    label: 'Sales (est.)',
                    value: revenue == null ? '—' : Fmt.rsCompact(revenue),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MiniStat(
                    label: 'Profit (est.)',
                    value: profit == null ? '—' : Fmt.rsCompact(profit),
                    background: AppColors.mint,
                  ),
                ),
              ],
            ),
          ),
        ),
        Section(
          title: 'Open tasks',
          subtitle: '${tasks.length} on ${c.field}',
          actionLabel: 'History',
          onAction: () => context.open(Routes.cropActivities(c.id)),
          child: tasks.isEmpty
              ? AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.calendarCheck,
                    title: 'Nothing scheduled',
                    message: 'Plan the next task for this crop.',
                    actionLabel: 'Plan task',
                    onAction: () => showAddActivitySheet(context),
                  ),
                )
              : Column(
                  children: [
                    for (final a in tasks.take(3)) ...[
                      ActivityCard(
                        activity: a,
                        onTap: () => context.open(Routes.activity(a.id)),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
        ),
        Section(
          title: 'More about this crop',
          top: 18,
          child: ListCard(
            children: [
              PremiumListTile(
                icon: PhosphorIconsRegular.path,
                title: 'Crop cycle timeline',
                subtitle: 'Dates for every stage this season',
                onTap: () => context.open(Routes.cropTimeline(c.id)),
              ),
              PremiumListTile(
                icon: PhosphorIconsRegular.leaf,
                title: 'Growth stages',
                subtitle: 'What to do at each stage',
                onTap: () => context.open(Routes.cropStages(c.id)),
              ),
              PremiumListTile(
                icon: PhosphorIconsRegular.clockCounterClockwise,
                title: 'Activity history',
                subtitle: 'Work done and money spent',
                onTap: () => context.open(Routes.cropActivities(c.id)),
              ),
              PremiumListTile(
                icon: PhosphorIconsRegular.chartLineUp,
                title: 'Performance',
                subtitle: 'Yield, costs and break-even',
                onTap: () => context.open(Routes.cropPerformance(c.id)),
              ),
              PremiumListTile(
                icon: PhosphorIconsRegular.basket,
                title: 'Harvest records',
                subtitle: 'Quantities, buyers and prices',
                onTap: () => context.open(Routes.harvests),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Crop cycle timeline
// -----------------------------------------------------------------------------
class CropTimelineScreen extends ConsumerWidget {
  const CropTimelineScreen({super.key, required this.cropId});

  final String cropId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = _findCrop(ref, cropId);
    if (c == null) return _missingCrop(context);
    final stages = CropStages.stagesFor(c.crop.id);
    final current = CropStages.currentStage(c);
    final span = c.totalDays / stages.last.startDay;
    DateTime dateOf(int i) =>
        c.sownOn.add(Duration(days: (stages[i].startDay * span).round()));
    return PremiumPage(
      eyebrow: '${c.crop.name} · ${c.field}',
      title: 'Crop cycle',
      subtitle:
          '${Fmt.dayMonth(c.sownOn)} ${c.sownOn.year} – ${Fmt.dayMonth(dateOf(stages.length - 1))} ${dateOf(stages.length - 1).year}',
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text('Season progress', style: AppTypography.label),
                  const Spacer(),
                  Text(
                    Fmt.percent(c.progress),
                    style: AppTypography.numberS.copyWith(
                      color: AppColors.forest,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              AnimatedProgressBar(value: c.progress, height: 8),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    'Day ${c.daysSinceSowing}',
                    style: AppTypography.caption,
                  ),
                  const Spacer(),
                  Text(
                    '${c.daysToHarvest} days left',
                    style: AppTypography.caption,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AppCard(
          padding: const EdgeInsets.fromLTRB(12, 16, 14, 10),
          child: Column(
            children: [
              for (var i = 0; i < stages.length; i++)
                TimelineTile(
                  title: stages[i].name,
                  subtitle: i == current
                      ? 'In progress · ${stages[i].description}'
                      : stages[i].description,
                  meta: Fmt.dayMonth(dateOf(i)),
                  icon: i < current ? null : stages[i].icon,
                  state: i < current
                      ? TimelineState.done
                      : (i == current
                            ? TimelineState.current
                            : TimelineState.upcoming),
                  isFirst: i == 0,
                  isLast: i == stages.length - 1,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Growth stages guide
// -----------------------------------------------------------------------------
class CropStagesScreen extends ConsumerWidget {
  const CropStagesScreen({super.key, required this.cropId});

  final String cropId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = _findCrop(ref, cropId);
    if (c == null) return _missingCrop(context);
    final stages = CropStages.stagesFor(c.crop.id);
    final current = CropStages.currentStage(c);
    return PremiumPage(
      eyebrow: c.crop.name,
      title: 'Growth stages',
      subtitle: 'What each stage needs, and where ${c.field} is now.',
      children: [
        for (var i = 0; i < stages.length; i++) ...[
          EntranceFade(
            index: i,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: i == current ? AppColors.mint : Colors.white,
                borderRadius: AppRadius.brLg,
                border: Border.all(
                  color: i == current
                      ? AppColors.primary
                      : AppColors.border.withValues(alpha: 0.7),
                  width: i == current ? 1.5 : 1,
                ),
                boxShadow: i == current ? AppShadows.card : AppShadows.xs,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconBadge(
                    icon: stages[i].icon,
                    size: 44,
                    color: i < current ? Colors.white : AppColors.forest,
                    background: i < current
                        ? AppColors.forest
                        : (i == current ? Colors.white : AppColors.mint),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                stages[i].name,
                                style: AppTypography.title,
                              ),
                            ),
                            if (i == current)
                              const StatusChip(
                                label: 'Current',
                                tone: ChipTone.active,
                                dot: true,
                                dense: true,
                              )
                            else if (i < current)
                              const StatusChip(
                                label: 'Done',
                                tone: ChipTone.positive,
                                dense: true,
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          i == stages.length - 1
                              ? 'From day ${stages[i].startDay}'
                              : 'Day ${stages[i].startDay}–${stages[i + 1].startDay - 1}',
                          style: AppTypography.micro,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          stages[i].description,
                          style: AppTypography.bodyMuted,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Crop activity history
// -----------------------------------------------------------------------------
class CropActivityScreen extends ConsumerWidget {
  const CropActivityScreen({super.key, required this.cropId});

  final String cropId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = _findCrop(ref, cropId);
    if (c == null) return _missingCrop(context);
    final list =
        ref.watch(activitiesProvider).where((a) => a.field == c.field).toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    final spent = list.fold<int>(0, (a, x) => a + (x.cost ?? 0));
    final done = list.where((a) => a.status == ActivityStatus.completed).length;
    return PremiumPage(
      eyebrow: '${c.crop.name} · ${c.field}',
      title: 'Activity history',
      subtitle: 'Every task recorded for this crop',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Record activity',
          onPressed: () => showAddActivitySheet(context),
        ),
      ],
      children: [
        MetricGrid(
          children: [
            MetricTile(
              icon: PhosphorIconsRegular.clipboardText,
              value: '${list.length}',
              label: 'Tasks logged',
            ),
            MetricTile(
              icon: PhosphorIconsRegular.checkCircle,
              value: '$done',
              label: 'Completed',
            ),
            MetricTile(
              icon: PhosphorIconsRegular.wallet,
              value: Fmt.rsCompact(spent),
              label: 'Task costs',
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (list.isEmpty)
          AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.clipboardText,
              title: 'No activity yet',
              message: 'Record work done on ${c.field}.',
              actionLabel: 'Record activity',
              onAction: () => showAddActivitySheet(context),
            ),
          )
        else
          for (var i = 0; i < list.length; i++) ...[
            EntranceFade(
              index: i,
              child: ActivityCard(
                activity: list[i],
                onTap: () => context.open(Routes.activity(list[i].id)),
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Crop performance
// -----------------------------------------------------------------------------
class CropPerformanceScreen extends ConsumerWidget {
  const CropPerformanceScreen({super.key, required this.cropId});

  final String cropId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = _findCrop(ref, cropId);
    if (c == null) return _missingCrop(context);
    final revenue = projectedRevenue(ref, c);
    final unitsTotal = c.expectedYield * c.acres;
    final breakEven = unitsTotal <= 0
        ? null
        : (c.costToDate / unitsTotal).round();
    final lastSale = ref.watch(lastSaleProvider(c.crop.id));
    final price = lastSale?.pricePerUnit;
    final history = ref
        .watch(yieldStatsProvider)
        .where((y) => y.crop.id == c.crop.id)
        .toList();
    final spent = <String, int>{};
    for (final t in ref.watch(cropTransactionsProvider(c.id))) {
      if (t.isIncome) continue;
      spent.update(t.category, (v) => v - t.amount, ifAbsent: () => -t.amount);
    }
    final split = spent.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final profit = revenue == null ? null : revenue - c.costToDate;
    return PremiumPage(
      eyebrow: '${c.crop.name} · ${c.field}',
      title: 'Performance',
      subtitle: revenue == null
          ? 'Costs so far. Add an expected yield and record a sale to see projections.'
          : 'Projected from your expected yield and your last sale price.',
      children: [
        HeroSummaryCard(
          icon: PhosphorIconsFill.chartLineUp,
          label: profit == null ? 'Spent so far' : 'Projected profit',
          value: Fmt.rs(profit ?? c.costToDate),
          caption: revenue == null
              ? '${c.daysToHarvest} days to harvest'
              : '${Fmt.percent(revenue == 0 ? 0 : profit! / revenue)} margin on ${Fmt.rsCompact(revenue)} projected sales',
          badge: revenue == null || revenue == 0
              ? null
              : TrendBadge(label: Fmt.percent(profit! / revenue), onDark: true),
          metrics: [
            HeroMetric(
              'Cost / acre',
              Fmt.rsCompact(c.acres == 0 ? 0 : c.costToDate / c.acres),
            ),
            HeroMetric(
              'Break-even',
              breakEven == null ? '—' : 'Rs ${Fmt.grouped(breakEven)}',
            ),
            HeroMetric(
              'Last sale',
              price == null ? '—' : 'Rs ${Fmt.grouped(price)}',
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (price != null && breakEven != null)
          InsightBanner(
            tone: price > breakEven ? BannerTone.positive : BannerTone.warning,
            title: price > breakEven
                ? 'Your last price is ${Fmt.percent((price - breakEven) / (breakEven == 0 ? 1 : breakEven))} above break-even'
                : 'Your last price is below break-even',
            message: price > breakEven
                ? 'At that price, sales cover every rupee spent so far.'
                : 'Consider holding stock or finding a better buyer.',
          )
        else
          InsightBanner(
            tone: BannerTone.info,
            title: c.expectedYield <= 0
                ? 'No expected yield set'
                : 'No sale recorded for ${c.crop.name} yet',
            message: c.expectedYield <= 0
                ? 'Projections need the yield you expect per acre.'
                : 'Record a harvest sale to compare your price with break-even.',
            actionLabel: 'Record harvest',
            onAction: () => showRecordHarvestSheet(context, crop: c),
          ),
        if (history.isNotEmpty)
          Section(
            title: 'Your yield per acre',
            subtitle: 'From recorded harvests',
            child: AppCard(
              child: GroupedBarChart(
                height: 160,
                colors: const [AppColors.primary],
                groups: [
                  for (final y in history) BarGroup(y.season, [y.perAcre]),
                ],
                valueFormatter: (v) => Fmt.grouped(v),
              ),
            ),
          ),
        Section(
          title: 'Where the money went',
          subtitle: '${Fmt.rs(c.costToDate)} spent so far',
          child: AppCard(
            child: split.isEmpty
                ? const EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.receipt,
                    title: 'No costs recorded',
                    message:
                        'Expenses recorded for this crop or its field show up here.',
                  )
                : DistributionBars(
                    items: [
                      for (final e in split)
                        BarItem(
                          e.key,
                          e.value.toDouble(),
                          icon: Categories.iconFor(e.key),
                          trailing: Fmt.rsCompact(e.value),
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 18),
        AppButton(
          label: 'Open full crop report',
          icon: PhosphorIconsRegular.chartBar,
          variant: AppButtonVariant.secondary,
          onPressed: () => context.open(Routes.cropPerformanceReport),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Harvest records
// -----------------------------------------------------------------------------
class HarvestRecordsScreen extends ConsumerStatefulWidget {
  const HarvestRecordsScreen({super.key});

  @override
  ConsumerState<HarvestRecordsScreen> createState() => _HarvestRecordsState();
}

class _HarvestRecordsState extends ConsumerState<HarvestRecordsScreen> {
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(harvestsProvider);
    final cropNames = {for (final h in all) h.crop.name}.toList();
    final labels = ['All', ...cropNames];
    final shown = _filter == 0
        ? all
        : all.where((h) => h.crop.name == labels[_filter]).toList();
    final total = shown.fold<int>(0, (a, h) => a + h.value);
    return PremiumPage(
      eyebrow: 'Crops',
      title: 'Harvest records',
      subtitle: '${all.length} harvests recorded',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Record harvest',
          onPressed: () => showRecordHarvestSheet(context),
        ),
      ],
      filters: FilterBar(
        fullWidth: true,
        labels: labels,
        index: _filter.clamp(0, labels.length - 1),
        onChanged: (i) => setState(() => _filter = i),
      ),
      children: [
        HeroSummaryCard(
          icon: PhosphorIconsFill.basket,
          label: _filter == 0 ? 'Harvest sales' : '${labels[_filter]} sales',
          value: Fmt.rs(total),
          caption: '${shown.length} harvests',
          metrics: [
            HeroMetric(
              'Best price',
              shown.isEmpty
                  ? '—'
                  : Fmt.rsCompact(
                      shown.map((h) => h.value).reduce((a, b) => a > b ? a : b),
                    ),
            ),
            HeroMetric('Buyers', '${{for (final h in shown) h.buyer}.length}'),
          ],
        ),
        const SizedBox(height: 20),
        if (shown.isEmpty)
          AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.basket,
              title: 'No harvests yet',
              message: 'Record what you harvest to see sales here.',
              actionLabel: 'Record harvest',
              onAction: () => showRecordHarvestSheet(context),
            ),
          )
        else
          ListCard(
            dividerIndent: 72,
            children: [
              for (final h in shown)
                HarvestTile(harvest: h, onTap: () => _details(context, h)),
            ],
          ),
      ],
    );
  }

  void _details(BuildContext context, HarvestRecord h) {
    showAppBottomSheet<void>(
      context: context,
      title: '${h.crop.name} harvest',
      subtitle: '${h.field} · ${Fmt.fullDate(h.date)}',
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 140,
            child: CropImage(crop: h.crop, borderRadius: AppRadius.brLg),
          ),
          const SizedBox(height: 14),
          InfoGrid(
            items: [
              InfoItem('Quantity', '${Fmt.grouped(h.quantity)} ${h.unit}'),
              InfoItem('Price', '${Fmt.rs(h.pricePerUnit)} / ${h.unit}'),
              InfoItem('Sale value', Fmt.rs(h.value)),
              InfoItem('Buyer', h.buyer),
              InfoItem('Grade', h.grade),
              InfoItem('Field', h.field),
            ],
          ),
        ],
      ),
    );
  }
}
