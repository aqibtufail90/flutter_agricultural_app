import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../core/widgets/cards/activity_card.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import '../../state/modules_state.dart';
import '../activities/activity_sheets.dart';

(Color, Color) _attendanceColors(AttendanceStatus s) => switch (s) {
  AttendanceStatus.present => (AppColors.forest, AppColors.lightGreen),
  AttendanceStatus.halfDay => (AppColors.warningText, AppColors.warningSurface),
  AttendanceStatus.absent => (AppColors.error, AppColors.errorSurface),
  AttendanceStatus.leave => (AppColors.water, AppColors.waterSurface),
};

String _wage(Worker w) => '${Fmt.rs(w.wage)}/${w.wageUnit}';

/// Tasks assigned to a worker, matched on first name or "crew" labels.
List<FarmActivity> tasksFor(Worker w, List<FarmActivity> all) {
  final first = w.name.split(' ').first.toLowerCase();
  return all.where((a) {
    final who = a.assignee?.toLowerCase() ?? '';
    if (who.contains(first)) return true;
    if (w.role.contains('picker') && who.contains('picker')) return true;
    if (w.type == WorkerType.daily && who.contains('labour')) return true;
    return false;
  }).toList();
}

class WorkerTile extends StatelessWidget {
  const WorkerTile({
    super.key,
    required this.w,
    this.status,
    this.onTap,
    this.trailing,
  });

  final Worker w;
  final AttendanceStatus? status;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return PremiumListTile(
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          UserAvatar(name: w.name, size: 44),
          if (status != null)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(
                  color: _attendanceColors(status!).$1,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
        ],
      ),
      title: w.name,
      subtitle: '${w.role} · ${w.type.label}',
      value: trailing == null ? _wage(w) : null,
      caption: trailing == null ? w.field : null,
      trailing: trailing,
      onTap: onTap,
    );
  }
}

// -----------------------------------------------------------------------------
// Workforce overview
// -----------------------------------------------------------------------------
class WorkforceScreen extends ConsumerWidget {
  const WorkforceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workers = ref.watch(workersProvider);
    final att = ref.watch(attendanceProvider);
    final pay = ref.watch(laborPaymentsProvider);
    final present = workers
        .where((w) => att[w.id] == AttendanceStatus.present)
        .length;
    final half = workers
        .where((w) => att[w.id] == AttendanceStatus.halfDay)
        .length;
    final due = pay.where((p) => !p.paid).fold<int>(0, (a, p) => a + p.amount);
    final monthly = workers.fold<int>(
      0,
      (a, w) => a + (w.wageUnit == 'month' ? w.wage : w.wage * 26),
    );
    final byType = {
      for (final t in WorkerType.values)
        t: workers.where((w) => w.type == t).length,
    };

    return PremiumPage(
      eyebrow: 'Labour management',
      title: 'Workforce',
      subtitle: '${workers.length} people working on your farms',
      actions: [
        HeaderAction(
          icon: PhosphorIconsRegular.userPlus,
          tooltip: 'Add worker',
          onPressed: () => context.open(Routes.newWorker),
        ),
      ],
      children: [
        HeroSummaryCard(
          icon: PhosphorIconsFill.usersThree,
          label: 'On the farm today',
          value: '$present of ${workers.length}',
          caption: half > 0
              ? '$half on a half day · ${Fmt.dayMonth(Clock.now())}'
              : Fmt.fullDate(Clock.now()),
          metrics: [
            HeroMetric('Wages / month', Fmt.rsCompact(monthly)),
            HeroMetric('Due this week', Fmt.rsCompact(due)),
            HeroMetric(
              'Attendance',
              Fmt.percent(
                workers.fold<double>(0, (a, w) => a + w.attendanceRate) /
                    workers.length,
              ),
            ),
          ],
          onTap: () => context.open(Routes.attendance),
        ),
        const SizedBox(height: 22),
        ShortcutRow(
          children: [
            ShortcutButton(
              icon: PhosphorIconsRegular.userList,
              label: 'Workers',
              onTap: () => context.open(Routes.workers),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.checkSquare,
              label: 'Attendance',
              onTap: () => context.open(Routes.attendance),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.money,
              label: 'Payments',
              onTap: () => context.open(Routes.laborPayments),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.clipboardText,
              label: 'Assigned tasks',
              onTap: () => context.open(Routes.assignedTasks),
            ),
          ],
        ),
        if (due > 0) ...[
          const SizedBox(height: 20),
          InsightBanner(
            tone: BannerTone.warning,
            title: '${Fmt.rs(due)} in wages due on Saturday',
            message:
                '${pay.where((p) => !p.paid).length} weekly payments for seasonal and daily workers.',
            actionLabel: 'Review payments',
            onAction: () => context.open(Routes.laborPayments),
          ),
        ],
        Section(
          title: 'Team mix',
          child: AppCard(
            child: DistributionBars(
              items: [
                for (final e in byType.entries)
                  BarItem(
                    e.key.label,
                    e.value.toDouble(),
                    trailing: '${e.value} people',
                  ),
              ],
            ),
          ),
        ),
        Section(
          title: 'Today\'s roll call',
          actionLabel: 'Mark',
          onAction: () => context.open(Routes.attendance),
          child: ListCard(
            dividerIndent: 74,
            children: [
              for (final w in workers.take(5))
                WorkerTile(
                  w: w,
                  status: att[w.id],
                  trailing: StatusChip(
                    label: (att[w.id] ?? AttendanceStatus.absent).label,
                    tone: switch (att[w.id]) {
                      AttendanceStatus.present => ChipTone.positive,
                      AttendanceStatus.halfDay => ChipTone.warning,
                      AttendanceStatus.leave => ChipTone.info,
                      _ => ChipTone.danger,
                    },
                    dense: true,
                  ),
                  onTap: () => context.open(Routes.worker(w.id)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Workers list
// -----------------------------------------------------------------------------
class WorkersScreen extends ConsumerStatefulWidget {
  const WorkersScreen({super.key});

  @override
  ConsumerState<WorkersScreen> createState() => _WorkersState();
}

class _WorkersState extends ConsumerState<WorkersScreen> {
  int _filter = 0;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(workersProvider);
    final att = ref.watch(attendanceProvider);
    final q = _q.toLowerCase();
    final shown = all.where((w) {
      final t = _filter == 0 || w.type == WorkerType.values[_filter - 1];
      return t &&
          (q.isEmpty ||
              w.name.toLowerCase().contains(q) ||
              w.role.toLowerCase().contains(q) ||
              w.skills.any((s) => s.toLowerCase().contains(q)));
    }).toList();
    return PremiumPage(
      eyebrow: 'Workforce',
      title: 'Workers',
      subtitle: '${all.length} people',
      actions: [
        HeaderAction(
          icon: PhosphorIconsRegular.userPlus,
          tooltip: 'Add worker',
          onPressed: () => context.open(Routes.newWorker),
        ),
      ],
      header: PremiumSearchField(
        hint: 'Search name, role or skill',
        onChanged: (v) => setState(() => _q = v),
      ),
      filters: FilterBar(
        fullWidth: true,
        labels: ['All', for (final t in WorkerType.values) t.label],
        index: _filter,
        onChanged: (i) => setState(() => _filter = i),
      ),
      children: [
        if (shown.isEmpty)
          AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.usersThree,
              title: 'No workers found',
              message: 'Try another search or add a worker.',
              actionLabel: 'Add worker',
              onAction: () => context.open(Routes.newWorker),
            ),
          )
        else
          ListCard(
            dividerIndent: 74,
            children: [
              for (final w in shown)
                WorkerTile(
                  w: w,
                  status: att[w.id],
                  onTap: () => context.open(Routes.worker(w.id)),
                ),
            ],
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Worker details
// -----------------------------------------------------------------------------
class WorkerDetailsScreen extends ConsumerWidget {
  const WorkerDetailsScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(workersProvider).where((x) => x.id == id).firstOrNull;
    if (w == null) {
      return const PremiumPage(
        title: 'Worker not found',
        children: [
          EmptyStateWidget(
            icon: PhosphorIconsRegular.user,
            title: 'Worker not found',
            message: 'This person is no longer on your team.',
          ),
        ],
      );
    }
    final status =
        ref.watch(attendanceProvider)[w.id] ?? AttendanceStatus.absent;
    final tasks = tasksFor(
      w,
      ref.watch(activitiesProvider),
    ).where((a) => a.status != ActivityStatus.completed).toList();
    final payments = ref
        .watch(laborPaymentsProvider)
        .where((p) => p.workerId == w.id)
        .toList();
    final years = Clock.now().difference(w.joined).inDays / 365;
    return PremiumPage(
      eyebrow: w.type.label,
      title: w.name,
      subtitle: '${w.role} · ${w.field}',
      bottomBar: Row(
        children: [
          SquareIconButton(
            icon: PhosphorIconsRegular.phoneCall,
            tooltip: 'Copy phone number',
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: w.phone));
              if (context.mounted) {
                showToast(
                  context,
                  '${w.phone} copied.',
                  icon: PhosphorIconsFill.phoneCall,
                );
              }
            },
          ),
          const SizedBox(width: 12),
          Expanded(
            child: PrimaryButton(
              label: 'Assign a task',
              icon: PhosphorIconsBold.calendarPlus,
              onPressed: () => showAddActivitySheet(context),
            ),
          ),
        ],
      ),
      children: [
        AppCard(
          child: Row(
            children: [
              UserAvatar(name: w.name, size: 64, ring: true),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StatusChip(
                      label: 'Today: ${status.label}',
                      tone: switch (status) {
                        AttendanceStatus.present => ChipTone.positive,
                        AttendanceStatus.halfDay => ChipTone.warning,
                        AttendanceStatus.leave => ChipTone.info,
                        _ => ChipTone.danger,
                      },
                      dot: true,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      years >= 1
                          ? '${years.toStringAsFixed(1)} years with you'
                          : 'Joined ${Fmt.dayMonth(w.joined)}',
                      style: AppTypography.caption,
                    ),
                  ],
                ),
              ),
              ProgressRing(value: w.attendanceRate, size: 56, stroke: 6),
            ],
          ),
        ),
        const SizedBox(height: 12),
        InfoGrid(
          items: [
            InfoItem('Wage', _wage(w), icon: PhosphorIconsRegular.money),
            InfoItem('Phone', w.phone, icon: PhosphorIconsRegular.phone),
            InfoItem('Works on', w.field, icon: PhosphorIconsRegular.mapPin),
            InfoItem(
              'Village',
              w.village ?? '—',
              icon: PhosphorIconsRegular.houseLine,
            ),
            InfoItem(
              'Joined',
              '${Fmt.dayMonth(w.joined)} ${w.joined.year}',
              icon: PhosphorIconsRegular.calendarBlank,
            ),
            InfoItem(
              'CNIC',
              w.cnic ?? 'Not added',
              icon: PhosphorIconsRegular.identificationCard,
            ),
          ],
        ),
        Section(
          title: 'Skills',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in w.skills)
                StatusChip(
                  label: s,
                  tone: ChipTone.active,
                  icon: PhosphorIconsFill.sealCheck,
                ),
            ],
          ),
        ),
        Section(
          title: 'Assigned tasks',
          actionLabel: 'All',
          onAction: () => context.open(Routes.assignedTasks),
          child: tasks.isEmpty
              ? const AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.clipboardText,
                    title: 'No open tasks',
                    message: 'Assign work and it shows here.',
                  ),
                )
              : Column(
                  children: [
                    for (final a in tasks) ...[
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
          title: 'Payments',
          actionLabel: 'All',
          onAction: () => context.open(Routes.laborPayments),
          child: payments.isEmpty
              ? const AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.money,
                    title: 'No payments yet',
                    message: 'Wage payments appear here.',
                  ),
                )
              : ListCard(
                  children: [
                    for (final p in payments)
                      PremiumListTile(
                        icon: p.paid
                            ? PhosphorIconsRegular.checkCircle
                            : PhosphorIconsRegular.hourglass,
                        iconColor: p.paid
                            ? AppColors.forest
                            : AppColors.warningText,
                        iconBackground: p.paid
                            ? AppColors.mint
                            : AppColors.warningSurface,
                        title: p.period,
                        subtitle:
                            '${p.method} · ${p.paid ? 'Paid ${Fmt.dayMonth(p.date)}' : 'Due ${Fmt.dayMonth(p.date)}'}',
                        value: Fmt.rs(p.amount),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Add worker
// -----------------------------------------------------------------------------
class WorkerFormScreen extends ConsumerStatefulWidget {
  const WorkerFormScreen({super.key});

  @override
  ConsumerState<WorkerFormScreen> createState() => _WorkerFormState();
}

class _WorkerFormState extends ConsumerState<WorkerFormScreen> {
  // Kept for the whole form, so saving twice can't add the worker twice.
  final _id = newDocId();
  bool _saving = false;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _role = TextEditingController();
  final _wageCtl = TextEditingController();
  WorkerType _type = WorkerType.daily;
  String _field = 'All fields';
  final _skills = <String>{};
  bool _submitted = false;

  static const _skillOptions = [
    'Irrigation',
    'Spraying',
    'Tractor',
    'Picking',
    'Weeding',
    'Grading',
    'Maintenance',
  ];

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _role.dispose();
    _wageCtl.dispose();
    super.dispose();
  }

  String? get _nameError =>
      _name.text.trim().length < 3 ? 'Enter the worker\'s full name' : null;
  String? get _phoneError =>
      _phone.text.replaceAll(RegExp(r'\D'), '').length < 10
      ? 'Enter a valid phone number'
      : null;
  String? get _wageError =>
      (int.tryParse(_wageCtl.text) ?? 0) <= 0 ? 'Enter the wage' : null;

  Future<void> _save() async {
    setState(() => _submitted = true);
    if (_nameError != null || _phoneError != null || _wageError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() => _saving = true);
    final w = Worker(
      id: _id,
      name: _name.text.trim(),
      role: _role.text.trim().isEmpty ? 'Farm worker' : _role.text.trim(),
      phone: _phone.text.trim(),
      type: _type,
      wage: int.parse(_wageCtl.text),
      wageUnit: _type == WorkerType.permanent ? 'month' : 'day',
      joined: Clock.now(),
      field: _field,
      skills: _skills.toList(),
      attendanceRate: 1,
    );
    final outcome = await ref.read(workersWriter.notifier).add(w);
    if (!mounted) return;
    setState(() => _saving = false);
    if (outcome == null) return;
    final messenger = ScaffoldMessenger.of(context);
    context.closeOr(Routes.workers);
    messenger.showSnackBar(
      SnackBar(content: Text('${w.name} added to your workforce.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fields = [
      'All fields',
      ...ref.watch(farmsProvider).expand((f) => f.fields).map((f) => f.name),
    ];
    return FormPage(
      eyebrow: 'Workforce',
      title: 'Add a worker',
      subtitle: 'Track attendance, wages and assigned work.',
      submitLabel: 'Add worker',
      submitIcon: PhosphorIconsBold.userPlus,
      loading: _saving,
      onSubmit: _save,
      children: [
        FormSection(
          title: 'Person',
          children: [
            CustomTextField(
              label: 'Full name',
              hint: 'e.g. Muhammad Asif',
              controller: _name,
              prefixIcon: PhosphorIconsRegular.user,
              textCapitalization: TextCapitalization.words,
              errorText: _submitted ? _nameError : null,
              onChanged: (_) => setState(() {}),
            ),
            CustomTextField(
              label: 'Phone',
              hint: '+92 3xx xxxxxxx',
              controller: _phone,
              prefixIcon: PhosphorIconsRegular.phone,
              keyboardType: TextInputType.phone,
              errorText: _submitted ? _phoneError : null,
              onChanged: (_) => setState(() {}),
            ),
            CustomTextField(
              label: 'Role (optional)',
              hint: 'e.g. Tractor driver',
              controller: _role,
              prefixIcon: PhosphorIconsRegular.briefcase,
              textCapitalization: TextCapitalization.sentences,
            ),
          ],
        ),
        FormSection(
          title: 'Employment',
          children: [
            ChoiceWrap<WorkerType>(
              options: WorkerType.values,
              selected: _type,
              labelOf: (t) => t.label,
              onSelected: (t) => setState(() => _type = t),
            ),
            CustomTextField(
              label: _type == WorkerType.permanent
                  ? 'Monthly salary'
                  : 'Daily wage',
              hint: '0',
              controller: _wageCtl,
              prefixText: 'Rs ',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              errorText: _submitted ? _wageError : null,
              onChanged: (_) => setState(() {}),
            ),
            SelectField(
              label: 'Main field',
              value: _field,
              icon: PhosphorIconsRegular.mapPin,
              options: fields,
              onChanged: (v) => setState(() => _field = v),
            ),
          ],
        ),
        FormSection(
          title: 'Skills',
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in _skillOptions)
                  ChoicePill(
                    label: s,
                    selected: _skills.contains(s),
                    showCheck: true,
                    onTap: () => setState(
                      () => _skills.contains(s)
                          ? _skills.remove(s)
                          : _skills.add(s),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Attendance
// -----------------------------------------------------------------------------
class AttendanceScreen extends ConsumerWidget {
  const AttendanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workers = ref.watch(workersProvider);
    final att = ref.watch(attendanceProvider);
    final n = ref.read(attendanceProvider.notifier);
    int count(AttendanceStatus s) =>
        workers.where((w) => att[w.id] == s).length;
    return PremiumPage(
      eyebrow: 'Workforce',
      title: 'Attendance',
      subtitle: Fmt.fullDate(Clock.now()),
      actions: [
        HeaderAction(
          icon: PhosphorIconsRegular.checks,
          tooltip: 'Mark everyone present',
          onPressed: () {
            n.markAll(workers.map((w) => w.id), AttendanceStatus.present);
            showToast(context, 'Everyone marked present.');
          },
        ),
      ],
      children: [
        MetricGrid(
          minItemWidth: 120,
          children: [
            for (final s in AttendanceStatus.values)
              MetricTile(
                icon: switch (s) {
                  AttendanceStatus.present => PhosphorIconsRegular.checkCircle,
                  AttendanceStatus.halfDay => PhosphorIconsRegular.clock,
                  AttendanceStatus.absent => PhosphorIconsRegular.xCircle,
                  AttendanceStatus.leave => PhosphorIconsRegular.umbrella,
                },
                value: '${count(s)}',
                label: s.label,
                tone: switch (s) {
                  AttendanceStatus.present => ChipTone.positive,
                  AttendanceStatus.halfDay => ChipTone.warning,
                  AttendanceStatus.absent => ChipTone.danger,
                  AttendanceStatus.leave => ChipTone.info,
                },
              ),
          ],
        ),
        Section(
          title: 'Mark today',
          subtitle: 'Tap a status for each person',
          child: Column(
            children: [
              for (var i = 0; i < workers.length; i++) ...[
                EntranceFade(
                  index: i,
                  child: AppCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            UserAvatar(name: workers[i].name, size: 40),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    workers[i].name,
                                    style: AppTypography.subtitle,
                                  ),
                                  Text(
                                    '${workers[i].role} · ${Fmt.percent(workers[i].attendanceRate)} this month',
                                    style: AppTypography.caption,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _AttendancePicker(
                          value: att[workers[i].id],
                          onChanged: (s) => n.mark(workers[i].id, s),
                        ),
                      ],
                    ),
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

class _AttendancePicker extends StatelessWidget {
  const _AttendancePicker({required this.value, required this.onChanged});

  final AttendanceStatus? value;
  final ValueChanged<AttendanceStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final s in AttendanceStatus.values) ...[
          if (s.index > 0) const SizedBox(width: 6),
          Expanded(
            child: Pressable(
              onTap: () => onChanged(s),
              scale: 0.95,
              semanticLabel: s.label,
              child: AnimatedContainer(
                duration: AppMotion.fast,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: value == s ? _attendanceColors(s).$2 : Colors.white,
                  borderRadius: AppRadius.brSm,
                  border: Border.all(
                    color: value == s
                        ? _attendanceColors(s).$1
                        : AppColors.border,
                    width: value == s ? 1.5 : 1,
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      s.label,
                      style: AppTypography.micro.copyWith(
                        color: value == s
                            ? _attendanceColors(s).$1
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Labour payments
// -----------------------------------------------------------------------------
class LaborPaymentsScreen extends ConsumerWidget {
  const LaborPaymentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pay = ref.watch(laborPaymentsProvider);
    final workers = ref.watch(workersProvider);
    String nameOf(String id) =>
        workers.where((w) => w.id == id).firstOrNull?.name ?? 'Worker';
    final due = pay.where((p) => !p.paid).toList();
    final paid = pay.where((p) => p.paid).toList();
    final dueTotal = due.fold<int>(0, (a, p) => a + p.amount);

    void markPaid(LaborPayment p) {
      ref.read(laborPaymentsProvider.notifier).replace(p.markPaid(Clock.now()));
      ref
          .read(transactionsProvider.notifier)
          .add(
            Transaction(
              id: 'tx-${p.id}',
              title: 'Wages — ${nameOf(p.workerId)}',
              category: 'Labour',
              amount: -p.amount,
              date: Clock.now(),
              icon: PhosphorIconsRegular.usersThree,
              party: nameOf(p.workerId),
              method: p.method,
            ),
          );
    }

    return PremiumPage(
      eyebrow: 'Workforce',
      title: 'Labour payments',
      subtitle: 'Wages due and paid',
      children: [
        HeroSummaryCard(
          icon: PhosphorIconsFill.money,
          label: 'Due this week',
          value: Fmt.rs(dueTotal),
          caption:
              '${due.length} payments · Saturday ${Fmt.dayMonth(Clock.now().add(const Duration(days: 3)))}',
          metrics: [
            HeroMetric(
              'Paid in Dec',
              Fmt.rsCompact(paid.fold<int>(0, (a, p) => a + p.amount)),
            ),
            HeroMetric('People', '${{for (final p in pay) p.workerId}.length}'),
          ],
          footer: due.isEmpty
              ? null
              : AppButton(
                  label: 'Pay all ${Fmt.rsCompact(dueTotal)}',
                  icon: PhosphorIconsBold.checkCircle,
                  variant: AppButtonVariant.light,
                  size: AppButtonSize.medium,
                  onPressed: () async {
                    final ok = await confirmAction(
                      context,
                      title: 'Pay ${due.length} workers?',
                      message:
                          '${Fmt.rs(dueTotal)} will be recorded under Labour expenses.',
                      confirmLabel: 'Pay all',
                      icon: PhosphorIconsRegular.money,
                    );
                    if (!ok) return;
                    for (final p in due) {
                      markPaid(p);
                    }
                    if (context.mounted) {
                      showToast(context, 'All wages paid and recorded.');
                    }
                  },
                ),
        ),
        Section(
          title: 'Due',
          child: due.isEmpty
              ? const AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.sealCheck,
                    title: 'Everyone is paid',
                    message: 'No wages are due right now.',
                  ),
                )
              : ListCard(
                  dividerIndent: 74,
                  children: [
                    for (final p in due)
                      PremiumListTile(
                        leading: UserAvatar(name: nameOf(p.workerId), size: 44),
                        title: nameOf(p.workerId),
                        subtitle: '${p.period} · ${p.method}',
                        trailing: AppButton(
                          label: 'Pay ${Fmt.rsCompact(p.amount)}',
                          size: AppButtonSize.small,
                          variant: AppButtonVariant.tonal,
                          expand: false,
                          onPressed: () {
                            markPaid(p);
                            showToast(
                              context,
                              '${nameOf(p.workerId)} paid ${Fmt.rs(p.amount)}.',
                            );
                          },
                        ),
                      ),
                  ],
                ),
        ),
        Section(
          title: 'Paid',
          child: ListCard(
            dividerIndent: 74,
            children: [
              for (final p in paid)
                PremiumListTile(
                  leading: UserAvatar(name: nameOf(p.workerId), size: 44),
                  title: nameOf(p.workerId),
                  subtitle:
                      '${p.period} · ${p.method} · ${Fmt.dayMonth(p.date)}',
                  value: Fmt.rs(p.amount),
                  valueColor: AppColors.textSecondary,
                  onTap: () => context.open(Routes.worker(p.workerId)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Assigned tasks
// -----------------------------------------------------------------------------
class AssignedTasksScreen extends ConsumerWidget {
  const AssignedTasksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workers = ref.watch(workersProvider);
    final acts = ref
        .watch(activitiesProvider)
        .where((a) => a.status != ActivityStatus.completed)
        .toList();
    final unassigned = acts.where((a) => a.assignee == null).toList();
    return PremiumPage(
      eyebrow: 'Workforce',
      title: 'Assigned tasks',
      subtitle:
          '${acts.length - unassigned.length} assigned · ${unassigned.length} unassigned',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'New task',
          onPressed: () => showAddActivitySheet(context),
        ),
      ],
      children: [
        if (unassigned.isNotEmpty) ...[
          InsightBanner(
            tone: BannerTone.info,
            title: '${unassigned.length} open tasks have no one assigned',
            message: unassigned.map((a) => a.title).take(3).join(' · '),
          ),
          const SizedBox(height: 8),
        ],
        for (final w in workers)
          if (tasksFor(w, acts).isNotEmpty)
            Section(
              title: w.name,
              subtitle: '${w.role} · ${tasksFor(w, acts).length} open',
              actionLabel: 'Profile',
              onAction: () => context.open(Routes.worker(w.id)),
              top: 22,
              child: Column(
                children: [
                  for (final a in tasksFor(w, acts)) ...[
                    ActivityCard(
                      activity: a,
                      onTap: () => context.open(Routes.activity(a.id)),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
        if (unassigned.isNotEmpty)
          Section(
            title: 'Unassigned',
            top: 22,
            child: Column(
              children: [
                for (final a in unassigned) ...[
                  ActivityCard(
                    activity: a,
                    onTap: () => context.open(Routes.activity(a.id)),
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
