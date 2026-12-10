import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../core/widgets/cards/activity_card.dart';
import '../../core/widgets/illustrations/farm_map.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import '../../state/modules_state.dart';
import '../activities/activity_sheets.dart';
import 'farm_widgets.dart';

// -----------------------------------------------------------------------------
// Farm location & map
// -----------------------------------------------------------------------------

/// Copies a map link to the farm's GPS position, if one was captured.
Future<void> _shareLocation(BuildContext context, Farm farm) async {
  if (!farm.hasPosition) {
    showToast(
      context,
      'No GPS position saved for ${farm.name}. Add it from Edit farm.',
      icon: PhosphorIconsRegular.mapPin,
    );
    return;
  }
  final lat = farm.lat!.toStringAsFixed(6), lng = farm.lng!.toStringAsFixed(6);
  await Clipboard.setData(
    ClipboardData(
      text: 'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
    ),
  );
  if (context.mounted) {
    showToast(
      context,
      'Map link for ${farm.name} copied.',
      icon: PhosphorIconsFill.link,
    );
  }
}

class FarmMapScreen extends ConsumerStatefulWidget {
  const FarmMapScreen({super.key, required this.farmId});

  final String farmId;

  @override
  ConsumerState<FarmMapScreen> createState() => _FarmMapScreenState();
}

class _FarmMapScreenState extends ConsumerState<FarmMapScreen> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final farm = ref.watch(farmByIdProvider(widget.farmId));
    if (farm == null) return const FarmUnavailablePage();
    final sel = _selected == null || _selected! >= farm.fields.length
        ? null
        : farm.fields[_selected!];
    final wide = Responsive.isTablet(context);
    return PremiumPage(
      eyebrow: 'Location & map',
      title: farm.name,
      subtitle: '${farm.location} · ${Fmt.acres(farm.acres)}',
      actions: [
        HeaderAction(
          icon: PhosphorIconsRegular.shareNetwork,
          tooltip: 'Share location',
          onPressed: () => _shareLocation(context, farm),
        ),
      ],
      children: [
        AspectRatio(
          aspectRatio: wide ? 1.6 : 0.95,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: AppRadius.brXl,
              boxShadow: AppShadows.card,
              border: Border.all(color: AppColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedSwitcher(
                    duration: AppMotion.medium,
                    child: FarmMap(
                      key: ValueKey(_selected),
                      labels: [for (final f in farm.fields) f.name],
                      highlight: _selected,
                      showPin: _selected == null,
                      pinLabel: farm.name,
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  top: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: AppRadius.brPill,
                      boxShadow: AppShadows.card,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          PhosphorIconsRegular.compass,
                          size: 14,
                          color: AppColors.forest,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '30.66° N, 73.10° E',
                          style: AppTypography.micro.copyWith(
                            color: AppColors.forest,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const MapLegend(),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: AppMotion.medium,
          child: sel == null
              ? Row(
                  key: const ValueKey('actions'),
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Copy map link',
                        icon: PhosphorIconsRegular.navigationArrow,
                        size: AppButtonSize.medium,
                        onPressed: () => _shareLocation(context, farm),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppButton(
                        label: 'Add field',
                        icon: PhosphorIconsBold.plus,
                        variant: AppButtonVariant.secondary,
                        size: AppButtonSize.medium,
                        onPressed: () => context.open(Routes.newField(farm.id)),
                      ),
                    ),
                  ],
                )
              : AppCard(
                  key: ValueKey(sel.id),
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      FieldThumb(field: sel, size: 48),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(sel.name, style: AppTypography.subtitle),
                            Text(
                              '${Fmt.acres(sel.acres)} · ${sel.crop?.name ?? fieldStatusLabel(sel.status)}',
                              style: AppTypography.caption,
                            ),
                          ],
                        ),
                      ),
                      AppButton(
                        label: 'Open',
                        size: AppButtonSize.small,
                        expand: false,
                        variant: AppButtonVariant.tonal,
                        trailingIcon: PhosphorIconsBold.arrowRight,
                        onPressed: () =>
                            context.open(Routes.field(farm.id, sel.id)),
                      ),
                    ],
                  ),
                ),
        ),
        Section(
          title: 'Fields on the map',
          subtitle: 'Tap a field to highlight it',
          child: ListCard(
            dividerIndent: 46,
            children: [
              for (var i = 0; i < farm.fields.length; i++)
                PremiumListTile(
                  leading: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: kFieldColors[farm.fields[i].status],
                      borderRadius: BorderRadius.circular(5),
                      border: _selected == i
                          ? Border.all(color: AppColors.forest, width: 2)
                          : null,
                    ),
                  ),
                  title: farm.fields[i].name,
                  subtitle:
                      farm.fields[i].crop?.name ??
                      fieldStatusLabel(farm.fields[i].status),
                  value: Fmt.acres(farm.fields[i].acres),
                  onTap: () =>
                      setState(() => _selected = _selected == i ? null : i),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Illustrated parcel map. Field boundaries come from the areas you enter for each field.',
          style: AppTypography.caption,
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Fields overview
// -----------------------------------------------------------------------------
class FieldsScreen extends ConsumerStatefulWidget {
  const FieldsScreen({super.key, required this.farmId});

  final String farmId;

  @override
  ConsumerState<FieldsScreen> createState() => _FieldsScreenState();
}

class _FieldsScreenState extends ConsumerState<FieldsScreen> {
  int _filter = 0;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final farm = ref.watch(farmByIdProvider(widget.farmId));
    if (farm == null) return const FarmUnavailablePage();
    final all = farm.fields;
    bool match(FieldPlot f) => switch (_filter) {
      1 => f.status == FieldStatus.growing,
      2 => f.status == FieldStatus.harvesting,
      3 => f.status == FieldStatus.preparing || f.status == FieldStatus.fallow,
      _ => true,
    };
    final q = _query.toLowerCase();
    final shown = all
        .where(match)
        .where(
          (f) =>
              q.isEmpty ||
              f.name.toLowerCase().contains(q) ||
              (f.crop?.name.toLowerCase().contains(q) ?? false),
        )
        .toList();
    final unmapped = farm.acres - farm.mappedAcres;
    return PremiumPage(
      eyebrow: farm.name,
      title: 'Fields',
      subtitle: '${all.length} fields · ${Fmt.acres(farm.mappedAcres)} mapped',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Add field',
          onPressed: () => context.open(Routes.newField(farm.id)),
        ),
      ],
      header: PremiumSearchField(
        hint: 'Search fields or crops',
        onChanged: (v) => setState(() => _query = v),
      ),
      filters: FilterBar(
        fullWidth: true,
        labels: const ['All', 'Growing', 'Harvesting', 'Idle'],
        index: _filter,
        onChanged: (i) => setState(() => _filter = i),
      ),
      children: [
        MetricGrid(
          children: [
            MetricTile(
              icon: PhosphorIconsRegular.plant,
              value:
                  '${all.where((f) => f.status == FieldStatus.growing).length}',
              label: 'Growing',
            ),
            MetricTile(
              icon: PhosphorIconsRegular.basket,
              value:
                  '${all.where((f) => f.status == FieldStatus.harvesting).length}',
              label: 'Harvesting',
              tone: ChipTone.warning,
            ),
            MetricTile(
              icon: PhosphorIconsRegular.polygon,
              value: Fmt.acres(unmapped < 0 ? 0 : unmapped),
              label: 'Not yet mapped',
              tone: ChipTone.info,
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (shown.isEmpty)
          AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.mapTrifold,
              title: q.isEmpty ? 'No fields here' : 'No matching fields',
              message: q.isEmpty
                  ? 'No fields match this filter right now.'
                  : 'Try another name or crop.',
              actionLabel: 'Add field',
              onAction: () => context.open(Routes.newField(farm.id)),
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
                  key: ValueKey('${shown[i].id}-$_filter-$q'),
                  index: i,
                  child: FieldTile(
                    field: shown[i],
                    onTap: () =>
                        context.open(Routes.field(farm.id, shown[i].id)),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Field details
// -----------------------------------------------------------------------------
class FieldDetailsScreen extends ConsumerWidget {
  const FieldDetailsScreen({
    super.key,
    required this.farmId,
    required this.fieldId,
  });

  final String farmId;
  final String fieldId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farm = ref.watch(farmByIdProvider(farmId));
    if (farm == null) return const FarmUnavailablePage(what: 'field');
    final field = farm.fields.where((f) => f.id == fieldId).firstOrNull;
    if (field == null) {
      return PremiumPage(
        title: 'Field not found',
        children: [
          EmptyStateWidget(
            icon: PhosphorIconsRegular.mapTrifold,
            title: 'This field was removed',
            message: 'It may have been deleted from ${farm.name}.',
            actionLabel: 'Back to farm',
            onAction: () => context.open(Routes.farm(farm.id)),
          ),
        ],
      );
    }
    final crop = ref
        .watch(activeCropsProvider)
        .where((c) => c.field == field.name)
        .firstOrNull;
    final activities = ref
        .watch(activitiesProvider)
        .where((a) => a.field == field.name)
        .toList();
    final upcoming = activities
        .where((a) => a.status != ActivityStatus.completed)
        .toList();
    final water = ref
        .watch(irrigationProvider)
        .where((e) => e.field == field.name)
        .toList();
    final index = farm.fields.indexOf(field);

    return PremiumPage(
      eyebrow: farm.name,
      title: field.name,
      subtitle:
          '${Fmt.acres(field.acres)} · ${field.crop?.name ?? 'No crop'}${field.stage != null ? ' · ${field.stage}' : ''}',
      actions: [
        HeaderAction(
          icon: PhosphorIconsRegular.pencilSimple,
          tooltip: 'Edit field',
          onPressed: () => context.open(Routes.editField(farm.id, field.id)),
        ),
      ],
      children: [
        ClipRRect(
          borderRadius: AppRadius.brXl,
          child: SizedBox(
            height: 180,
            child: Stack(
              fit: StackFit.expand,
              children: [
                FarmMap(
                  labels: [for (final f in farm.fields) f.name],
                  highlight: index,
                ),
                Positioned(
                  left: 12,
                  top: 12,
                  child: StatusChip.field(field.status),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        InfoGrid(
          items: [
            InfoItem(
              'Area',
              Fmt.acres(field.acres),
              icon: PhosphorIconsRegular.ruler,
            ),
            InfoItem(
              'Crop',
              field.crop?.name ?? 'None',
              icon: PhosphorIconsRegular.plant,
            ),
            InfoItem(
              'Stage',
              field.stage ?? '—',
              icon: PhosphorIconsRegular.leaf,
            ),
            InfoItem('Soil', farm.soil, icon: PhosphorIconsRegular.mountains),
            InfoItem('Water', farm.irrigation, icon: PhosphorIconsRegular.drop),
            InfoItem(
              'Open tasks',
              '${upcoming.length}',
              icon: PhosphorIconsRegular.calendarCheck,
            ),
          ],
        ),
        if (field.crop != null) ...[
          const SizedBox(height: 12),
          AppCard(
            onTap: crop == null
                ? null
                : () => context.open(Routes.crop(crop.id)),
            child: Row(
              children: [
                ProgressRing(value: field.progress, size: 58, stroke: 6),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${field.crop!.name} · ${field.stage ?? 'Growing'}',
                        style: AppTypography.subtitle,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        crop == null
                            ? 'Season progress'
                            : '${crop.variety} · ${crop.daysToHarvest} days to harvest',
                        style: AppTypography.caption,
                      ),
                    ],
                  ),
                ),
                if (crop != null)
                  const Icon(
                    PhosphorIconsRegular.caretRight,
                    size: 16,
                    color: AppColors.textTertiary,
                  ),
              ],
            ),
          ),
        ] else ...[
          const SizedBox(height: 12),
          InsightBanner(
            tone: BannerTone.info,
            title: field.status == FieldStatus.preparing
                ? 'Being prepared for sowing'
                : 'Resting this season',
            message: field.status == FieldStatus.preparing
                ? 'Plan tillage and levelling so the field is ready on time.'
                : 'A green-manure crop can rebuild organic matter while it rests.',
            actionLabel: 'Plan land preparation',
            onAction: () => showAddActivitySheet(
              context,
              category: ActivityCategory.tillage,
            ),
          ),
        ],
        Section(
          title: 'Upcoming work',
          actionLabel: 'Add',
          onAction: () => showAddActivitySheet(context),
          child: upcoming.isEmpty
              ? AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.calendarCheck,
                    title: 'Nothing planned',
                    message: 'Schedule the next task for ${field.name}.',
                    actionLabel: 'Plan activity',
                    onAction: () => showAddActivitySheet(context),
                  ),
                )
              : Column(
                  children: [
                    for (final a in upcoming.take(4)) ...[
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
          title: 'Field history',
          subtitle: '${activities.length + water.length} records',
          actionLabel: 'Full history',
          onAction: () => context.open(Routes.fieldHistory(farm.id, field.id)),
          child: ListCard(
            children: [
              PremiumListTile(
                icon: PhosphorIconsRegular.clipboardText,
                title: 'Activities',
                subtitle:
                    '${activities.where((a) => a.status == ActivityStatus.completed).length} completed',
                onTap: () =>
                    context.open(Routes.fieldHistory(farm.id, field.id)),
              ),
              PremiumListTile(
                icon: PhosphorIconsRegular.drop,
                iconColor: AppColors.water,
                iconBackground: AppColors.waterSurface,
                title: 'Irrigation',
                subtitle: water.isEmpty
                    ? 'No irrigation logged'
                    : '${water.length} waterings · last ${Fmt.dayMonth(water.first.date)}',
                onTap: () => context.open(Routes.irrigationHistory),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Field activity history
// -----------------------------------------------------------------------------
class FieldHistoryScreen extends ConsumerStatefulWidget {
  const FieldHistoryScreen({
    super.key,
    required this.farmId,
    required this.fieldId,
  });

  final String farmId;
  final String fieldId;

  @override
  ConsumerState<FieldHistoryScreen> createState() => _FieldHistoryState();
}

class _HistoryEntry {
  const _HistoryEntry(
    this.date,
    this.title,
    this.subtitle,
    this.icon,
    this.kind,
    this.done, {
    this.route,
  });

  final DateTime date;
  final String title;
  final String subtitle;
  final IconData icon;
  final int kind; // 1 activity, 2 irrigation, 3 harvest
  final bool done;
  final String? route;
}

class _FieldHistoryState extends ConsumerState<FieldHistoryScreen> {
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    final farm = ref.watch(farmByIdProvider(widget.farmId));
    if (farm == null) return const FarmUnavailablePage(what: 'field');
    final field = farm.fields.where((f) => f.id == widget.fieldId).firstOrNull;
    final name = field?.name ?? '';
    final entries = <_HistoryEntry>[
      for (final a
          in ref.watch(activitiesProvider).where((a) => a.field == name))
        _HistoryEntry(
          a.date,
          a.title,
          '${a.category.label} · ${a.status.label}${a.cost != null ? ' · ${Fmt.rs(a.cost!)}' : ''}',
          activityIcon(a.category),
          1,
          a.status == ActivityStatus.completed,
          route: Routes.activity(a.id),
        ),
      for (final e
          in ref.watch(irrigationProvider).where((e) => e.field == name))
        _HistoryEntry(
          e.date,
          '${e.method} irrigation',
          '${e.source} · ${e.durationMin ~/ 60} h ${e.durationMin % 60} min · ${e.status.label}',
          PhosphorIconsRegular.drop,
          2,
          e.status != IrrigationStatus.scheduled,
        ),
      for (final h
          in ref.watch(harvestsProvider).where((h) => h.field.startsWith(name)))
        _HistoryEntry(
          h.date,
          '${h.crop.name} harvested',
          '${Fmt.grouped(h.quantity)} ${h.unit} · ${Fmt.rs(h.value)}',
          PhosphorIconsRegular.basket,
          3,
          true,
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));
    final shown = _filter == 0
        ? entries
        : entries.where((e) => e.kind == _filter).toList();

    // Group by month.
    final groups = <String, List<_HistoryEntry>>{};
    for (final e in shown) {
      groups
          .putIfAbsent(
            '${Fmt.monthLong(e.date.month)} ${e.date.year}',
            () => [],
          )
          .add(e);
    }

    return PremiumPage(
      eyebrow: farm.name,
      title: '$name history',
      subtitle: 'Everything done on this field, newest first',
      filters: FilterBar(
        fullWidth: true,
        labels: const ['All', 'Activities', 'Irrigation', 'Harvests'],
        index: _filter,
        onChanged: (i) => setState(() => _filter = i),
      ),
      children: [
        if (shown.isEmpty)
          const AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.clockCounterClockwise,
              title: 'No records yet',
              message: 'Activities, irrigation and harvests appear here.',
            ),
          )
        else
          for (final g in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10, top: 4),
              child: Text(g.key.toUpperCase(), style: AppTypography.overline),
            ),
            AppCard(
              padding: const EdgeInsets.fromLTRB(12, 14, 14, 10),
              child: Column(
                children: [
                  for (var i = 0; i < g.value.length; i++)
                    TimelineTile(
                      title: g.value[i].title,
                      subtitle: g.value[i].subtitle,
                      meta: Fmt.dayMonth(g.value[i].date),
                      icon: g.value[i].icon,
                      state: g.value[i].done
                          ? TimelineState.done
                          : TimelineState.current,
                      isFirst: i == 0,
                      isLast: i == g.value.length - 1,
                      onTap: g.value[i].route == null
                          ? null
                          : () => context.open(g.value[i].route!),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
          ],
      ],
    );
  }
}
