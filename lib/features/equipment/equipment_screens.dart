import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import '../../state/modules_state.dart';

ChipTone _tone(EquipmentStatus s) => switch (s) {
  EquipmentStatus.active => ChipTone.positive,
  EquipmentStatus.maintenance => ChipTone.warning,
  EquipmentStatus.idle => ChipTone.neutral,
};

IconData _kindIcon(MaintenanceKind k) => switch (k) {
  MaintenanceKind.service => PhosphorIconsRegular.wrench,
  MaintenanceKind.repair => PhosphorIconsRegular.hammer,
  MaintenanceKind.inspection => PhosphorIconsRegular.magnifyingGlass,
};

/// Card for a machine: photo or icon, status, service countdown.
class EquipmentCard extends StatelessWidget {
  const EquipmentCard({super.key, required this.e, this.onTap});

  final Equipment e;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final due = e.serviceDue;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            height: 72,
            child: e.image != null
                ? AppImage(
                    e.image!,
                    borderRadius: AppRadius.brMd,
                    decodeWidth: 72,
                  )
                : Container(
                    decoration: BoxDecoration(
                      color: AppColors.mint,
                      borderRadius: AppRadius.brMd,
                    ),
                    child: Icon(e.icon, size: 30, color: AppColors.forest),
                  ),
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
                        e.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.subtitle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    StatusChip(
                      label: e.status.label,
                      tone: _tone(e.status),
                      dot: true,
                      dense: true,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${e.type} · ${e.model} · ${e.year}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption,
                ),
                const SizedBox(height: 10),
                if (e.hours > 0) ...[
                  AnimatedProgressBar(
                    value: e.serviceProgress,
                    height: 5,
                    color: due ? AppColors.warning : AppColors.primary,
                    track: due
                        ? AppColors.warningSurface
                        : AppColors.lightGreen,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    e.hoursToService <= 0
                        ? 'Service overdue by ${-e.hoursToService} h'
                        : 'Service in ${e.hoursToService} h · ${Fmt.grouped(e.hours)} h on meter',
                    style: AppTypography.micro.copyWith(
                      color: due
                          ? AppColors.warningText
                          : AppColors.textSecondary,
                    ),
                  ),
                ] else
                  Text(
                    'No engine · checked yearly',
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

class _MaintenanceTile extends StatelessWidget {
  const _MaintenanceTile({
    required this.m,
    required this.equipment,
    this.trailing,
  });

  final MaintenanceRecord m;
  final Equipment? equipment;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return PremiumListTile(
      icon: _kindIcon(m.kind),
      iconColor: m.done ? AppColors.forest : AppColors.warningText,
      iconBackground: m.done ? AppColors.mint : AppColors.warningSurface,
      title: m.title,
      subtitle:
          '${equipment?.name ?? ''} · ${m.done ? Fmt.fullDate(m.date) : '${Fmt.relativeDay(m.date, Clock.now())}, ${Fmt.time(m.date)}'}',
      value: m.cost == null || trailing != null ? null : Fmt.rs(m.cost!),
      caption: trailing != null ? null : m.kind.label,
      trailing: trailing,
      onTap: equipment == null
          ? null
          : () => context.open(Routes.equipmentItem(equipment!.id)),
    );
  }
}

// -----------------------------------------------------------------------------
// Equipment overview
// -----------------------------------------------------------------------------
class EquipmentOverviewScreen extends ConsumerWidget {
  const EquipmentOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(equipmentProvider);
    final maint = ref.watch(maintenanceProvider);
    Equipment? eq(String id) => list.where((e) => e.id == id).firstOrNull;
    final value = list.fold<int>(0, (a, e) => a + e.value);
    final upcoming = maint.where((m) => !m.done).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final spentYear = maint
        .where((m) => m.done)
        .fold<int>(0, (a, m) => a + (m.cost ?? 0));
    final due = list.where((e) => e.serviceDue && e.hours > 0).toList();

    return PremiumPage(
      eyebrow: 'Equipment',
      title: 'Machinery',
      subtitle:
          '${list.length} machines · ${list.where((e) => e.status == EquipmentStatus.active).length} working today',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Add equipment',
          onPressed: () => context.open(Routes.newEquipment),
        ),
      ],
      children: [
        HeroSummaryCard(
          icon: PhosphorIconsFill.tractor,
          label: 'Fleet value',
          value: Fmt.rs(value),
          caption: 'Estimated current value of all machinery',
          metrics: [
            HeroMetric(
              'Active',
              '${list.where((e) => e.status == EquipmentStatus.active).length}',
            ),
            HeroMetric(
              'In service',
              '${list.where((e) => e.status == EquipmentStatus.maintenance).length}',
            ),
            HeroMetric('Upkeep 2026', Fmt.rsCompact(spentYear)),
          ],
        ),
        if (due.isNotEmpty) ...[
          const SizedBox(height: 12),
          InsightBanner(
            tone: BannerTone.warning,
            title:
                '${due.map((e) => e.name).join(', ')} ${due.length == 1 ? 'is' : 'are'} due for service',
            message: 'Servicing on time prevents breakdowns during harvest.',
            actionLabel: 'See schedule',
            onAction: () => context.open(Routes.maintenanceSchedule),
          ),
        ],
        const SizedBox(height: 22),
        ShortcutRow(
          children: [
            ShortcutButton(
              icon: PhosphorIconsRegular.listBullets,
              label: 'All equipment',
              onTap: () => context.open(Routes.equipmentList),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.calendarDots,
              label: 'Schedule',
              onTap: () => context.open(Routes.maintenanceSchedule),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.clockCounterClockwise,
              label: 'History',
              onTap: () => context.open(Routes.maintenanceHistory),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.plusCircle,
              label: 'Add machine',
              onTap: () => context.open(Routes.newEquipment),
            ),
          ],
        ),
        Section(
          title: 'Coming up',
          actionLabel: 'Schedule',
          onAction: () => context.open(Routes.maintenanceSchedule),
          child: ListCard(
            children: [
              for (final m in upcoming.take(3))
                _MaintenanceTile(m: m, equipment: eq(m.equipmentId)),
            ],
          ),
        ),
        Section(
          title: 'Your machines',
          actionLabel: 'See all',
          onAction: () => context.open(Routes.equipmentList),
          child: ResponsiveGrid(
            minItemWidth: 320,
            maxColumns: 2,
            spacing: 10,
            children: [
              for (final e in list.take(4))
                EquipmentCard(
                  e: e,
                  onTap: () => context.open(Routes.equipmentItem(e.id)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Equipment list
// -----------------------------------------------------------------------------
class EquipmentListScreen extends ConsumerStatefulWidget {
  const EquipmentListScreen({super.key});

  @override
  ConsumerState<EquipmentListScreen> createState() => _EquipmentListState();
}

class _EquipmentListState extends ConsumerState<EquipmentListScreen> {
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(equipmentProvider);
    final shown = _filter == 0
        ? all
        : all
              .where((e) => e.status == EquipmentStatus.values[_filter - 1])
              .toList();
    return PremiumPage(
      eyebrow: 'Equipment',
      title: 'Equipment list',
      subtitle: '${all.length} machines and implements',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Add equipment',
          onPressed: () => context.open(Routes.newEquipment),
        ),
      ],
      filters: FilterBar(
        fullWidth: true,
        labels: ['All', for (final s in EquipmentStatus.values) s.label],
        index: _filter,
        onChanged: (i) => setState(() => _filter = i),
      ),
      children: [
        if (shown.isEmpty)
          AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.tractor,
              title: 'Nothing here',
              message: 'No machines with this status.',
              actionLabel: 'Add equipment',
              onAction: () => context.open(Routes.newEquipment),
            ),
          )
        else
          ResponsiveGrid(
            minItemWidth: 320,
            maxColumns: 2,
            spacing: 10,
            children: [
              for (var i = 0; i < shown.length; i++)
                EntranceFade(
                  key: ValueKey('${shown[i].id}-$_filter'),
                  index: i,
                  child: EquipmentCard(
                    e: shown[i],
                    onTap: () =>
                        context.open(Routes.equipmentItem(shown[i].id)),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Equipment details
// -----------------------------------------------------------------------------
class EquipmentDetailsScreen extends ConsumerWidget {
  const EquipmentDetailsScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(equipmentProvider).where((x) => x.id == id).firstOrNull;
    if (e == null) {
      return const PremiumPage(
        title: 'Equipment not found',
        children: [
          EmptyStateWidget(
            icon: PhosphorIconsRegular.tractor,
            title: 'Not found',
            message: 'This machine was removed.',
          ),
        ],
      );
    }
    final records =
        ref
            .watch(maintenanceProvider)
            .where((m) => m.equipmentId == id)
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    final next = records.where((m) => !m.done).toList();
    final spent = records
        .where((m) => m.done)
        .fold<int>(0, (a, m) => a + (m.cost ?? 0));

    void setStatus(EquipmentStatus s) {
      ref.read(equipmentProvider.notifier).replace(e.copyWith(status: s));
      showToast(context, '${e.name} marked ${s.label.toLowerCase()}.');
    }

    return PremiumPage(
      eyebrow: e.type,
      title: e.name,
      subtitle:
          '${e.model} · ${e.year}${e.registration != null ? ' · ${e.registration}' : ''}',
      bottomBar: Row(
        children: [
          Expanded(
            child: AppButton(
              label: e.status == EquipmentStatus.active
                  ? 'Mark idle'
                  : 'Mark active',
              icon: e.status == EquipmentStatus.active
                  ? PhosphorIconsRegular.pause
                  : PhosphorIconsRegular.play,
              variant: AppButtonVariant.secondary,
              onPressed: () => setStatus(
                e.status == EquipmentStatus.active
                    ? EquipmentStatus.idle
                    : EquipmentStatus.active,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: PrimaryButton(
              label: 'Log service',
              icon: PhosphorIconsBold.wrench,
              onPressed: () => _logService(context, ref, e),
            ),
          ),
        ],
      ),
      children: [
        if (e.image != null)
          AspectRatio(
            aspectRatio: Responsive.isTablet(context) ? 2.4 : 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AppImage(e.image!, borderRadius: AppRadius.brXl),
                Positioned(
                  left: 12,
                  top: 12,
                  child: StatusChip(
                    label: e.status.label,
                    tone: _tone(e.status),
                    dot: true,
                  ),
                ),
              ],
            ),
          )
        else
          AppCard(
            child: Row(
              children: [
                IconBadge(icon: e.icon, size: 56, iconSize: 28),
                const SizedBox(width: 14),
                StatusChip(
                  label: e.status.label,
                  tone: _tone(e.status),
                  dot: true,
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        if (e.hours > 0)
          AppCard(
            child: Row(
              children: [
                ProgressRing(
                  value: e.serviceProgress,
                  size: 70,
                  stroke: 7,
                  color: e.serviceDue ? AppColors.warning : AppColors.primary,
                  track: e.serviceDue
                      ? AppColors.warningSurface
                      : AppColors.lightGreen,
                  label: '${e.hoursToService}h',
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Next service', style: AppTypography.caption),
                      Text(
                        e.hoursToService <= 0
                            ? 'Overdue'
                            : 'In ${e.hoursToService} engine hours',
                        style: AppTypography.subtitle,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Every ${e.serviceInterval} h · last at ${Fmt.grouped(e.lastServiceHours)} h',
                        style: AppTypography.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        InfoGrid(
          items: [
            InfoItem(
              'Engine hours',
              e.hours == 0 ? '—' : Fmt.grouped(e.hours),
              icon: PhosphorIconsRegular.gauge,
            ),
            InfoItem('Fuel', e.fuel, icon: PhosphorIconsRegular.gasPump),
            InfoItem(
              'Operator',
              e.operator ?? 'Any',
              icon: PhosphorIconsRegular.user,
            ),
            InfoItem(
              'Value',
              Fmt.rsCompact(e.value),
              icon: PhosphorIconsRegular.coins,
            ),
            InfoItem(
              'Upkeep spent',
              Fmt.rsCompact(spent),
              icon: PhosphorIconsRegular.wrench,
            ),
            InfoItem(
              'Year',
              '${e.year}',
              icon: PhosphorIconsRegular.calendarBlank,
            ),
          ],
        ),
        if (next.isNotEmpty)
          Section(
            title: 'Scheduled',
            child: ListCard(
              children: [
                for (final m in next)
                  _MaintenanceTile(
                    m: m,
                    equipment: null,
                    trailing: AppButton(
                      label: 'Done',
                      size: AppButtonSize.small,
                      variant: AppButtonVariant.tonal,
                      expand: false,
                      onPressed: () {
                        ref
                            .read(maintenanceProvider.notifier)
                            .replace(m.complete(Clock.now()));
                        if (m.kind == MaintenanceKind.service) {
                          ref
                              .read(equipmentProvider.notifier)
                              .replace(
                                e.copyWith(
                                  lastServiceHours: e.hours,
                                  status: EquipmentStatus.active,
                                ),
                              );
                        }
                        showToast(context, '${m.title} completed.');
                      },
                    ),
                  ),
              ],
            ),
          ),
        Section(
          title: 'Maintenance history',
          actionLabel: 'All',
          onAction: () => context.open(Routes.maintenanceHistory),
          child: records.where((m) => m.done).isEmpty
              ? const AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.wrench,
                    title: 'No history yet',
                    message: 'Services and repairs appear here.',
                  ),
                )
              : AppCard(
                  padding: const EdgeInsets.fromLTRB(12, 14, 14, 8),
                  child: Column(
                    children: [
                      for (final (i, m) in records.where((m) => m.done).indexed)
                        TimelineTile(
                          title: m.title,
                          subtitle:
                              '${m.kind.label}${m.vendor != null ? ' · ${m.vendor}' : ''}${m.cost != null ? ' · ${Fmt.rs(m.cost!)}' : ''}',
                          meta: Fmt.dayMonth(m.date),
                          icon: _kindIcon(m.kind),
                          isFirst: i == 0,
                          isLast: i == records.where((m) => m.done).length - 1,
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  void _logService(BuildContext context, WidgetRef ref, Equipment e) {
    final cost = TextEditingController();
    var kind = MaintenanceKind.service;
    showAppBottomSheet<void>(
      context: context,
      title: 'Log maintenance',
      subtitle: e.name,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ChoiceWrap<MaintenanceKind>(
              options: MaintenanceKind.values,
              selected: kind,
              labelOf: (k) => k.label,
              iconOf: _kindIcon,
              onSelected: (k) => setState(() => kind = k),
            ),
            const SizedBox(height: 16),
            CustomTextField(
              label: 'Cost',
              hint: '0',
              controller: cost,
              prefixText: 'Rs ',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            const SizedBox(height: 22),
            PrimaryButton(
              label: 'Save',
              icon: PhosphorIconsBold.check,
              onPressed: () {
                final c = int.tryParse(cost.text);
                final id = newDocId();
                ref
                    .read(maintenanceProvider.notifier)
                    .add(
                      MaintenanceRecord(
                        id: id,
                        equipmentId: e.id,
                        title: '${kind.label} at ${Fmt.grouped(e.hours)} h',
                        date: Clock.now(),
                        kind: kind,
                        done: true,
                        cost: c,
                      ),
                    );
                if (kind == MaintenanceKind.service) {
                  ref
                      .read(equipmentProvider.notifier)
                      .replace(e.copyWith(lastServiceHours: e.hours));
                }
                if (c != null && c > 0) {
                  ref
                      .read(transactionsProvider.notifier)
                      .add(
                        Transaction(
                          id: 'tx-$id',
                          title: '${e.name} — ${kind.label.toLowerCase()}',
                          category: 'Equipment',
                          amount: -c,
                          date: Clock.now(),
                          icon: PhosphorIconsRegular.wrench,
                        ),
                      );
                }
                Navigator.pop(sheet);
                showToast(context, '${kind.label} logged for ${e.name}.');
              },
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Add equipment
// -----------------------------------------------------------------------------
class EquipmentFormScreen extends ConsumerStatefulWidget {
  const EquipmentFormScreen({super.key});

  @override
  ConsumerState<EquipmentFormScreen> createState() => _EquipmentFormState();
}

class _EquipmentFormState extends ConsumerState<EquipmentFormScreen> {
  final _name = TextEditingController();
  final _model = TextEditingController();
  final _value = TextEditingController();
  final _hours = TextEditingController(text: '0');
  String _type = 'Tractor';
  String _fuel = 'Diesel';
  int _interval = 250;
  int _year = 2024;
  bool _submitted = false;

  static const _types = {
    'Tractor': PhosphorIconsRegular.tractor,
    'Sprayer': PhosphorIconsRegular.sprayBottle,
    'Tillage': PhosphorIconsRegular.gear,
    'Irrigation': PhosphorIconsRegular.drop,
    'Transport': PhosphorIconsRegular.truck,
    'Harvester': PhosphorIconsRegular.grains,
  };

  @override
  void dispose() {
    _name.dispose();
    _model.dispose();
    _value.dispose();
    _hours.dispose();
    super.dispose();
  }

  void _save() {
    setState(() => _submitted = true);
    if (_name.text.trim().length < 2) {
      HapticFeedback.mediumImpact();
      return;
    }
    final hours = int.tryParse(_hours.text) ?? 0;
    ref
        .read(equipmentProvider.notifier)
        .add(
          Equipment(
            id: newDocId(),
            name: _name.text.trim(),
            type: _type,
            model: _model.text.trim().isEmpty ? _type : _model.text.trim(),
            year: _year,
            status: EquipmentStatus.active,
            hours: hours,
            serviceInterval: _interval,
            lastServiceHours: hours,
            icon: _types[_type]!,
            value: int.tryParse(_value.text) ?? 0,
            fuel: _fuel,
          ),
        );
    final messenger = ScaffoldMessenger.of(context);
    context.pop();
    messenger.showSnackBar(
      SnackBar(content: Text('${_name.text.trim()} added to equipment.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FormPage(
      eyebrow: 'Equipment',
      title: 'Add equipment',
      subtitle: 'Track engine hours, services and repair costs.',
      submitLabel: 'Add equipment',
      onSubmit: _save,
      children: [
        FormSection(
          title: 'Machine',
          children: [
            CustomTextField(
              label: 'Name',
              hint: 'e.g. Fiat 480',
              controller: _name,
              prefixIcon: PhosphorIconsRegular.tractor,
              textCapitalization: TextCapitalization.words,
              errorText: _submitted && _name.text.trim().length < 2
                  ? 'Give the machine a name'
                  : null,
              onChanged: (_) => setState(() {}),
            ),
            const FieldLabel('Type'),
            ChoiceWrap<String>(
              options: _types.keys.toList(),
              selected: _type,
              labelOf: (s) => s,
              iconOf: (s) => _types[s],
              onSelected: (s) => setState(() => _type = s),
            ),
            const SizedBox(height: 4),
            CustomTextField(
              label: 'Model (optional)',
              controller: _model,
              prefixIcon: PhosphorIconsRegular.tag,
            ),
            SelectField(
              label: 'Year',
              value: '$_year',
              icon: PhosphorIconsRegular.calendarBlank,
              options: [for (var y = 2026; y >= 2000; y--) '$y'],
              onChanged: (v) => setState(() => _year = int.parse(v)),
            ),
          ],
        ),
        FormSection(
          title: 'Running & service',
          children: [
            const FieldLabel('Fuel'),
            ChoiceWrap<String>(
              options: const [
                'Diesel',
                'Petrol',
                'Electric',
                'PTO driven',
                'Towed',
              ],
              selected: _fuel,
              labelOf: (s) => s,
              onSelected: (s) => setState(() => _fuel = s),
            ),
            const SizedBox(height: 4),
            CustomTextField(
              label: 'Engine hours now',
              controller: _hours,
              prefixIcon: PhosphorIconsRegular.gauge,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            const FieldLabel('Service every'),
            ChoiceWrap<int>(
              options: const [100, 150, 250, 500, 1000],
              selected: _interval,
              labelOf: (v) => '$v h',
              onSelected: (v) => setState(() => _interval = v),
            ),
            const SizedBox(height: 4),
            CustomTextField(
              label: 'Current value (optional)',
              controller: _value,
              prefixText: 'Rs ',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
          ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Maintenance history
// -----------------------------------------------------------------------------
class MaintenanceHistoryScreen extends ConsumerStatefulWidget {
  const MaintenanceHistoryScreen({super.key});

  @override
  ConsumerState<MaintenanceHistoryScreen> createState() => _MaintHistoryState();
}

class _MaintHistoryState extends ConsumerState<MaintenanceHistoryScreen> {
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    final eqs = ref.watch(equipmentProvider);
    final done = ref.watch(maintenanceProvider).where((m) => m.done).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final shown = _filter == 0
        ? done
        : done
              .where((m) => m.kind == MaintenanceKind.values[_filter - 1])
              .toList();
    final total = shown.fold<int>(0, (a, m) => a + (m.cost ?? 0));
    final byMachine = <String, double>{};
    for (final m in done) {
      final name =
          eqs.where((e) => e.id == m.equipmentId).firstOrNull?.name ?? 'Other';
      byMachine[name] = (byMachine[name] ?? 0) + (m.cost ?? 0);
    }
    return PremiumPage(
      eyebrow: 'Equipment',
      title: 'Maintenance history',
      subtitle:
          '${done.length} records · ${Fmt.rsCompact(done.fold<int>(0, (a, m) => a + (m.cost ?? 0)))} spent',
      filters: FilterBar(
        fullWidth: true,
        labels: ['All', for (final k in MaintenanceKind.values) k.label],
        index: _filter,
        onChanged: (i) => setState(() => _filter = i),
      ),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Upkeep by machine', style: AppTypography.subtitle),
              const SizedBox(height: 14),
              DistributionBars(
                items: [
                  for (final e in byMachine.entries)
                    BarItem(e.key, e.value, trailing: Fmt.rsCompact(e.value)),
                ],
              ),
            ],
          ),
        ),
        Section(
          title: 'Records',
          subtitle: '${shown.length} · ${Fmt.rs(total)}',
          child: ListCard(
            children: [
              for (final m in shown)
                _MaintenanceTile(
                  m: m,
                  equipment: eqs
                      .where((e) => e.id == m.equipmentId)
                      .firstOrNull,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Maintenance schedule
// -----------------------------------------------------------------------------
class MaintenanceScheduleScreen extends ConsumerWidget {
  const MaintenanceScheduleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eqs = ref.watch(equipmentProvider);
    final upcoming =
        ref.watch(maintenanceProvider).where((m) => !m.done).toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    final byHours = eqs.where((e) => e.hours > 0).toList()
      ..sort((a, b) => a.hoursToService.compareTo(b.hoursToService));
    return PremiumPage(
      eyebrow: 'Equipment',
      title: 'Maintenance schedule',
      subtitle:
          '${upcoming.length} booked · ${byHours.where((e) => e.serviceDue).length} due by hours',
      children: [
        Section(
          title: 'Booked',
          top: 0,
          child: upcoming.isEmpty
              ? const AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.calendarCheck,
                    title: 'Nothing booked',
                    message: 'Book services from a machine\'s page.',
                  ),
                )
              : AppCard(
                  padding: const EdgeInsets.fromLTRB(12, 14, 14, 8),
                  child: Column(
                    children: [
                      for (final (i, m) in upcoming.indexed)
                        TimelineTile(
                          title: m.title,
                          subtitle:
                              '${eqs.where((e) => e.id == m.equipmentId).firstOrNull?.name ?? ''}${m.vendor != null ? ' · ${m.vendor}' : ''}${m.cost != null ? ' · est. ${Fmt.rs(m.cost!)}' : ''}',
                          meta:
                              '${Fmt.relativeDay(m.date, Clock.now())}\n${Fmt.time(m.date)}',
                          icon: _kindIcon(m.kind),
                          state: i == 0
                              ? TimelineState.current
                              : TimelineState.upcoming,
                          isFirst: i == 0,
                          isLast: i == upcoming.length - 1,
                          onTap: () =>
                              context.open(Routes.equipmentItem(m.equipmentId)),
                        ),
                    ],
                  ),
                ),
        ),
        Section(
          title: 'By engine hours',
          subtitle: 'Next service countdown per machine',
          child: AppCard(
            child: Column(
              children: [
                for (final (i, e) in byHours.indexed) ...[
                  if (i > 0) const Divider(height: 24),
                  Pressable(
                    onTap: () => context.open(Routes.equipmentItem(e.id)),
                    scale: 0.99,
                    child: Row(
                      children: [
                        IconBadge(icon: e.icon, size: 38),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e.name, style: AppTypography.subtitle),
                              const SizedBox(height: 6),
                              AnimatedProgressBar(
                                value: e.serviceProgress,
                                height: 6,
                                color: e.serviceDue
                                    ? AppColors.warning
                                    : AppColors.primary,
                                track: e.serviceDue
                                    ? AppColors.warningSurface
                                    : AppColors.lightGreen,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          e.hoursToService <= 0
                              ? 'Due'
                              : '${e.hoursToService} h',
                          style: AppTypography.numberS.copyWith(
                            color: e.serviceDue
                                ? AppColors.warningText
                                : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
