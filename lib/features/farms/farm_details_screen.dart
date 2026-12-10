import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui.dart';
import '../../core/widgets/cards/activity_card.dart';
import '../../core/widgets/cards/crop_card.dart';
import '../../core/widgets/illustrations/farm_map.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import '../activities/activity_sheets.dart';
import '../dashboard/dashboard_sheets.dart';
import 'farm_widgets.dart';

/// One farm: photo header, key numbers, map preview, fields, crops and
/// recent work.
class FarmDetailsScreen extends ConsumerStatefulWidget {
  const FarmDetailsScreen({super.key, required this.farmId});

  final String farmId;

  @override
  ConsumerState<FarmDetailsScreen> createState() => _FarmDetailsScreenState();
}

class _FarmDetailsScreenState extends ConsumerState<FarmDetailsScreen> {
  final _scroll = ScrollController();
  bool _collapsed = false;
  int _filter = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final c = _scroll.offset > _expanded(context) - kToolbarHeight - 60;
      if (c != _collapsed) setState(() => _collapsed = c);
    });
  }

  double _expanded(BuildContext context) =>
      (MediaQuery.sizeOf(context).height * 0.36).clamp(240.0, 360.0);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  List<FieldPlot> _filtered(List<FieldPlot> all) => switch (_filter) {
    1 => all.where((f) => f.status == FieldStatus.growing).toList(),
    2 => all.where((f) => f.status == FieldStatus.harvesting).toList(),
    3 =>
      all
          .where(
            (f) =>
                f.status == FieldStatus.preparing ||
                f.status == FieldStatus.fallow,
          )
          .toList(),
    _ => all,
  };

  @override
  Widget build(BuildContext context) {
    final farm = ref.watch(farmByIdProvider(widget.farmId));
    if (farm == null) return const FarmUnavailablePage();
    final farms = ref.watch(farmsProvider);
    final isPrimary = farms.isNotEmpty && farms.first.id == farm.id;
    final fieldNames = farm.fields.map((f) => f.name).toSet();
    final crops = ref
        .watch(activeCropsProvider)
        .where((c) => c.farmId == farm.id || fieldNames.contains(c.field))
        .toList();
    final recent =
        ref.watch(activitiesProvider).where((a) => a.farm == farm.name).toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    final fields = _filtered(farm.fields);
    final counts = [
      farm.fields.length,
      farm.fields.where((f) => f.status == FieldStatus.growing).length,
      farm.fields.where((f) => f.status == FieldStatus.harvesting).length,
      farm.fields
          .where(
            (f) =>
                f.status == FieldStatus.preparing ||
                f.status == FieldStatus.fallow,
          )
          .length,
    ];
    final side = Responsive.sidePadding(context);
    final expanded = _expanded(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _collapsed ? AppTheme.darkStatusBar : AppTheme.lightStatusBar,
      child: Scaffold(
        body: CustomScrollView(
          controller: _scroll,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            SliverAppBar(
              pinned: true,
              stretch: true,
              expandedHeight: expanded,
              backgroundColor: AppColors.background,
              surfaceTintColor: Colors.transparent,
              automaticallyImplyLeading: false,
              toolbarHeight: 64,
              titleSpacing: 0,
              title: Padding(
                padding: EdgeInsets.symmetric(horizontal: side),
                child: Row(
                  children: [
                    CircleIconButton(
                      icon: PhosphorIconsBold.arrowLeft,
                      tooltip: 'Back',
                      size: 42,
                      dark: !_collapsed,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AnimatedOpacity(
                        opacity: _collapsed ? 1 : 0,
                        duration: AppMotion.fast,
                        child: Text(
                          farm.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.title.copyWith(fontSize: 17),
                        ),
                      ),
                    ),
                    CircleIconButton(
                      icon: PhosphorIconsRegular.pencilSimple,
                      tooltip: 'Edit farm',
                      size: 42,
                      dark: !_collapsed,
                      onPressed: () => context.open(Routes.editFarm(farm.id)),
                    ),
                    const SizedBox(width: 8),
                    CircleIconButton(
                      icon: PhosphorIconsRegular.dotsThreeOutline,
                      tooltip: 'Farm options',
                      size: 42,
                      dark: !_collapsed,
                      onPressed: () => _showOptions(context, farm),
                    ),
                  ],
                ),
              ),
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.parallax,
                stretchModes: const [StretchMode.zoomBackground],
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    AppImage(
                      farm.coverImage,
                      semanticLabel: '${farm.name} aerial view',
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x66000000),
                            Color(0x00000000),
                            Color(0xD90B2414),
                          ],
                          stops: [0, 0.35, 1],
                        ),
                      ),
                    ),
                    Positioned(
                      left: side,
                      right: side,
                      bottom: 26,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (isPrimary) ...[
                            const StatusChip(
                              label: 'Primary farm',
                              tone: ChipTone.dark,
                              icon: PhosphorIconsFill.star,
                            ),
                            const SizedBox(height: 10),
                          ],
                          Text(
                            farm.name,
                            maxLines: 2,
                            style: AppTypography.h1.copyWith(
                              color: Colors.white,
                              fontSize: Responsive.isCompact(context) ? 24 : 28,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                PhosphorIconsFill.mapPin,
                                size: 15,
                                color: AppColors.sprout,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  farm.location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.body.copyWith(
                                    color: Colors.white.withValues(alpha: 0.9),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, 16, side, 0),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  AppCard(
                    padding: const EdgeInsets.symmetric(
                      vertical: 16,
                      horizontal: 6,
                    ),
                    shadow: AppShadows.elevated,
                    child: Row(
                      children: [
                        _HeadStat(
                          value: Fmt.grouped(farm.acres),
                          label: 'Acres',
                        ),
                        const _VSep(),
                        _HeadStat(
                          value: '${farm.fields.length}',
                          label: 'Fields',
                        ),
                        const _VSep(),
                        _HeadStat(
                          value: '${farm.activeCrops}',
                          label: 'Active crops',
                        ),
                        const _VSep(),
                        _HeadStat(
                          value: Fmt.grouped(farm.mappedAcres),
                          label: 'Mapped ac',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  ResponsiveGrid(
                    minItemWidth: 150,
                    minColumns: 2,
                    maxColumns: 3,
                    children: [
                      _InfoTile(
                        icon: PhosphorIconsRegular.drop,
                        label: 'Irrigation',
                        value: farm.irrigation,
                        onTap: () => context.open(Routes.irrigation),
                      ),
                      _InfoTile(
                        icon: PhosphorIconsRegular.mountains,
                        label: 'Soil',
                        value: farm.soil,
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  ShortcutRow(
                    children: [
                      ShortcutButton(
                        icon: PhosphorIconsRegular.polygon,
                        label: 'Add field',
                        onTap: () => context.open(Routes.newField(farm.id)),
                      ),
                      ShortcutButton(
                        icon: PhosphorIconsRegular.clipboardText,
                        label: 'Record activity',
                        onTap: () => showAddActivitySheet(context),
                      ),
                      ShortcutButton(
                        icon: PhosphorIconsRegular.plant,
                        label: 'Add crop',
                        onTap: () => showAddCropSheet(context),
                      ),
                      ShortcutButton(
                        icon: PhosphorIconsRegular.receipt,
                        label: 'Add expense',
                        onTap: () => showAddExpenseSheet(context),
                      ),
                    ],
                  ),
                  Section(
                    title: 'Field map',
                    actionLabel: 'Open map',
                    onAction: () => context.open(Routes.farmMap(farm.id)),
                    child: Pressable(
                      onTap: () => context.open(Routes.farmMap(farm.id)),
                      scale: 0.985,
                      semanticLabel: 'Field map preview',
                      child: Container(
                        height: 210,
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.brXl,
                          border: Border.all(color: AppColors.border),
                          boxShadow: AppShadows.card,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: FarmMap(
                                labels: [for (final f in farm.fields) f.name],
                              ),
                            ),
                            Positioned(
                              right: 10,
                              bottom: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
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
                                      PhosphorIconsBold.arrowsOut,
                                      size: 13,
                                      color: AppColors.forest,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '${Fmt.grouped(farm.mappedAcres)} acres mapped',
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
                  ),
                  Section(
                    title: 'Fields',
                    subtitle:
                        '${farm.fields.length} fields · ${Fmt.acres(farm.mappedAcres)}',
                    actionLabel: 'View all',
                    onAction: () => context.open(Routes.fields(farm.id)),
                    child: SegmentedTabs(
                      labels: const ['All', 'Growing', 'Harvest', 'Idle'],
                      counts: counts,
                      index: _filter,
                      onChanged: (i) => setState(() => _filter = i),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (fields.isEmpty)
                    const EmptyStateWidget(
                      compact: true,
                      icon: PhosphorIconsRegular.mapTrifold,
                      title: 'No fields here',
                      message: 'No fields match this filter right now.',
                    )
                  else
                    for (var i = 0; i < fields.length; i++) ...[
                      EntranceFade(
                        key: ValueKey('${farm.id}-${fields[i].id}-$_filter'),
                        index: i,
                        child: FieldTile(
                          field: fields[i],
                          onTap: () =>
                              context.open(Routes.field(farm.id, fields[i].id)),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  if (crops.isNotEmpty)
                    Section(
                      title: 'Crops on this farm',
                      actionLabel: 'All crops',
                      onAction: () => context.open(Routes.myCrops),
                      top: 18,
                      child: const SizedBox(),
                    ),
                ]),
              ),
            ),
            if (crops.isNotEmpty)
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 292,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.fromLTRB(side, 0, side, 18),
                    clipBehavior: Clip.none,
                    itemCount: crops.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (context, i) => CropCard(
                      crop: crops[i],
                      onTap: () => context.open(Routes.crop(crops[i].id)),
                    ),
                  ),
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: side),
              sliver: SliverToBoxAdapter(
                child: Section(
                  title: 'Recent work',
                  actionLabel: 'Activities',
                  onAction: () => context.open(Routes.allActivities),
                  top: 6,
                  child: recent.isEmpty
                      ? AppCard(
                          child: EmptyStateWidget(
                            compact: true,
                            icon: PhosphorIconsRegular.clipboardText,
                            title: 'No activity yet',
                            message: 'Work you record on this farm shows here.',
                            actionLabel: 'Record activity',
                            onAction: () => showAddActivitySheet(context),
                          ),
                        )
                      : Column(
                          children: [
                            for (final a in recent.take(3)) ...[
                              ActivityCard(
                                activity: a,
                                onTap: () =>
                                    context.open(Routes.activity(a.id)),
                              ),
                              const SizedBox(height: 10),
                            ],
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

  void _showOptions(BuildContext context, Farm farm) {
    showAppBottomSheet<void>(
      context: context,
      title: farm.name,
      subtitle: farm.location,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetActionTile(
            icon: PhosphorIconsRegular.pencilSimple,
            title: 'Edit farm details',
            subtitle: 'Name, location, area, soil and irrigation',
            onTap: () {
              Navigator.pop(sheet);
              context.open(Routes.editFarm(farm.id));
            },
          ),
          SheetActionTile(
            icon: PhosphorIconsRegular.plusCircle,
            title: 'Add a field',
            subtitle: 'Map a new block or plot',
            onTap: () {
              Navigator.pop(sheet);
              context.open(Routes.newField(farm.id));
            },
          ),
          SheetActionTile(
            icon: PhosphorIconsRegular.usersThree,
            title: 'Farm members',
            subtitle: 'Choose who can see and edit your farms',
            onTap: () {
              Navigator.pop(sheet);
              context.open(Routes.members);
            },
          ),
          SheetActionTile(
            icon: PhosphorIconsRegular.star,
            title: 'Make this my working farm',
            subtitle: 'Dashboard and forms will use this farm',
            onTap: () {
              ref.read(selectedFarmIdProvider.notifier).select(farm.id);
              Navigator.pop(sheet);
              showToast(context, '${farm.name} is now your working farm.');
            },
          ),
        ],
      ),
    );
  }
}

class _HeadStat extends StatelessWidget {
  const _HeadStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: AppTypography.numberM),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.micro,
          ),
        ],
      ),
    );
  }
}

class _VSep extends StatelessWidget {
  const _VSep();

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 30, color: AppColors.divider);
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.mint,
          borderRadius: AppRadius.brMd,
          border: Border.all(color: AppColors.lightGreen),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppTypography.micro),
                  Text(
                    value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.subtitle.copyWith(fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
