import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../core/widgets/cards/activity_card.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import 'activity_sheets.dart';

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

enum ActivityListKind { all, upcoming, completed }

// -----------------------------------------------------------------------------
// Lists: all / upcoming / completed
// -----------------------------------------------------------------------------
class ActivityListScreen extends ConsumerStatefulWidget {
  const ActivityListScreen({super.key, required this.kind});

  final ActivityListKind kind;

  @override
  ConsumerState<ActivityListScreen> createState() => _ActivityListState();
}

class _ActivityListState extends ConsumerState<ActivityListScreen> {
  int _cat = 0;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(activitiesProvider);
    final kind = widget.kind;
    final base = switch (kind) {
      ActivityListKind.all => all,
      ActivityListKind.upcoming =>
        all.where((a) => a.status != ActivityStatus.completed).toList(),
      ActivityListKind.completed =>
        all.where((a) => a.status == ActivityStatus.completed).toList(),
    };
    final cats = ActivityCategory.values;
    final q = _q.toLowerCase();
    final shown =
        base.where((a) {
          final catOk = _cat == 0 || a.category == cats[_cat - 1];
          final qOk =
              q.isEmpty ||
              a.title.toLowerCase().contains(q) ||
              a.field.toLowerCase().contains(q) ||
              (a.assignee?.toLowerCase().contains(q) ?? false);
          return catOk && qOk;
        }).toList()..sort(
          (a, b) => kind == ActivityListKind.completed
              ? b.date.compareTo(a.date)
              : a.date.compareTo(b.date),
        );
    final groups = <DateTime, List<FarmActivity>>{};
    for (final a in shown) {
      groups.putIfAbsent(_dayOf(a.date), () => []).add(a);
    }
    final cost = shown.fold<int>(0, (a, x) => a + (x.cost ?? 0));
    final overdue = base
        .where(
          (a) =>
              a.status != ActivityStatus.completed &&
              a.date.isBefore(_dayOf(Clock.now())),
        )
        .length;

    final (title, eyebrow, subtitle) = switch (kind) {
      ActivityListKind.all => (
        'All activities',
        'Farm activities',
        '${base.length} tasks across your farms',
      ),
      ActivityListKind.upcoming => (
        'Upcoming tasks',
        'To do',
        '${base.length} open · ${overdue > 0 ? '$overdue overdue' : 'nothing overdue'}',
      ),
      ActivityListKind.completed => (
        'Completed tasks',
        'Done',
        '${base.length} tasks finished',
      ),
    };

    return PremiumPage(
      eyebrow: eyebrow,
      title: title,
      subtitle: subtitle,
      actions: [
        HeaderAction(
          icon: PhosphorIconsRegular.calendarDots,
          tooltip: 'Calendar',
          onPressed: () => context.open(Routes.taskCalendar),
        ),
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Add activity',
          onPressed: () => showAddActivitySheet(context),
        ),
      ],
      header: PremiumSearchField(
        hint: 'Search task, field or person',
        onChanged: (v) => setState(() => _q = v),
      ),
      filters: FilterBar(
        fullWidth: true,
        labels: ['All', for (final c in cats) c.label],
        icons: [
          PhosphorIconsRegular.squaresFour,
          for (final c in cats) activityIcon(c),
        ],
        index: _cat,
        onChanged: (i) => setState(() => _cat = i),
      ),
      children: [
        MetricGrid(
          children: [
            MetricTile(
              icon: PhosphorIconsRegular.listChecks,
              value: '${shown.length}',
              label: 'Tasks shown',
            ),
            MetricTile(
              icon: PhosphorIconsRegular.wallet,
              value: Fmt.rsCompact(cost),
              label: kind == ActivityListKind.completed ? 'Spent' : 'Budgeted',
            ),
            if (kind == ActivityListKind.upcoming)
              MetricTile(
                icon: PhosphorIconsRegular.warningCircle,
                value: '$overdue',
                label: 'Overdue',
                tone: overdue > 0 ? ChipTone.danger : ChipTone.positive,
              )
            else
              MetricTile(
                icon: PhosphorIconsRegular.usersThree,
                value:
                    '${{for (final a in shown)
                      if (a.assignee != null) a.assignee}.length}',
                label: 'People involved',
              ),
          ],
        ),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: AppCard(
              child: EmptyStateWidget(
                compact: true,
                icon: kind == ActivityListKind.completed
                    ? PhosphorIconsRegular.checkCircle
                    : PhosphorIconsRegular.calendarCheck,
                title: q.isNotEmpty ? 'No matches' : 'Nothing here yet',
                message: q.isNotEmpty
                    ? 'Try another search or category.'
                    : 'Plan a task and it will appear here.',
                actionLabel: 'Add activity',
                onAction: () => showAddActivitySheet(context),
              ),
            ),
          )
        else
          for (final g in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 22, bottom: 10),
              child: Row(
                children: [
                  Text(
                    Fmt.relativeDay(g.key, Clock.now()),
                    style: AppTypography.title,
                  ),
                  const SizedBox(width: 8),
                  Text(Fmt.dayMonth(g.key), style: AppTypography.caption),
                  const Spacer(),
                  Text(
                    '${g.value.length} ${g.value.length == 1 ? 'task' : 'tasks'}',
                    style: AppTypography.caption,
                  ),
                ],
              ),
            ),
            for (var i = 0; i < g.value.length; i++) ...[
              EntranceFade(
                index: i,
                child: ActivityCard(
                  activity: g.value[i],
                  showDate: false,
                  onTap: () => context.open(Routes.activity(g.value[i].id)),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Task calendar
// -----------------------------------------------------------------------------
class TaskCalendarScreen extends ConsumerStatefulWidget {
  const TaskCalendarScreen({super.key});

  @override
  ConsumerState<TaskCalendarScreen> createState() => _TaskCalendarState();
}

class _TaskCalendarState extends ConsumerState<TaskCalendarScreen> {
  late DateTime _month = DateTime(Clock.now().year, Clock.now().month);
  late DateTime _selected = _dayOf(Clock.now());

  void _shift(int months) => setState(() {
    _month = DateTime(_month.year, _month.month + months);
  });

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(activitiesProvider);
    final first = _month;
    final daysInMonth = DateTime(first.year, first.month + 1, 0).day;
    final lead = first.weekday - 1; // Monday-first grid
    final cells = lead + daysInMonth;
    final rows = (cells / 7).ceil();
    final dayTasks = all.where((a) => _sameDay(a.date, _selected)).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final monthTasks = all
        .where((a) => a.date.year == first.year && a.date.month == first.month)
        .toList();

    return PremiumPage(
      eyebrow: 'Planner',
      title: 'Task calendar',
      subtitle:
          '${monthTasks.length} tasks in ${Fmt.monthLong(first.month)} ${first.year}',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Add activity',
          onPressed: () => showAddActivitySheet(context),
        ),
      ],
      children: [
        AppCard(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
          child: Column(
            children: [
              Row(
                children: [
                  CircleIconButton(
                    icon: PhosphorIconsBold.caretLeft,
                    tooltip: 'Previous month',
                    size: 38,
                    onPressed: () => _shift(-1),
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: AppMotion.fast,
                      child: Text(
                        '${Fmt.monthLong(first.month)} ${first.year}',
                        key: ValueKey(first),
                        textAlign: TextAlign.center,
                        style: AppTypography.title,
                      ),
                    ),
                  ),
                  CircleIconButton(
                    icon: PhosphorIconsBold.caretRight,
                    tooltip: 'Next month',
                    size: 38,
                    onPressed: () => _shift(1),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                    Expanded(
                      child: Text(
                        d,
                        textAlign: TextAlign.center,
                        style: AppTypography.micro,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              for (var r = 0; r < rows; r++)
                Row(
                  children: [
                    for (var c = 0; c < 7; c++)
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            final n = r * 7 + c - lead + 1;
                            if (n < 1 || n > daysInMonth) {
                              return const AspectRatio(
                                aspectRatio: 1,
                                child: SizedBox(),
                              );
                            }
                            final date = DateTime(first.year, first.month, n);
                            final tasks = all.where(
                              (a) => _sameDay(a.date, date),
                            );
                            return _CalendarDay(
                              day: n,
                              selected: _sameDay(date, _selected),
                              today: _sameDay(date, Clock.now()),
                              open: tasks
                                  .where(
                                    (a) => a.status != ActivityStatus.completed,
                                  )
                                  .length,
                              done: tasks
                                  .where(
                                    (a) => a.status == ActivityStatus.completed,
                                  )
                                  .length,
                              onTap: () => setState(() => _selected = date),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const _Dot(color: AppColors.primary),
                  const SizedBox(width: 5),
                  Text('Open', style: AppTypography.caption),
                  const SizedBox(width: 16),
                  const _Dot(color: AppColors.borderStrong),
                  const SizedBox(width: 5),
                  Text('Done', style: AppTypography.caption),
                ],
              ),
            ],
          ),
        ),
        Section(
          title: Fmt.relativeDay(_selected, Clock.now()),
          subtitle: Fmt.fullDate(_selected),
          actionLabel: 'Add task',
          onAction: () => showAddActivitySheet(context),
          child: dayTasks.isEmpty
              ? const AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.calendarBlank,
                    title: 'A free day',
                    message: 'No tasks planned for this date.',
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < dayTasks.length; i++) ...[
                      EntranceFade(
                        key: ValueKey('${_selected.day}-$i'),
                        index: i,
                        child: ActivityCard(
                          activity: dayTasks[i],
                          showDate: false,
                          onTap: () =>
                              context.open(Routes.activity(dayTasks[i].id)),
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

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 7,
    height: 7,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class _CalendarDay extends StatelessWidget {
  const _CalendarDay({
    required this.day,
    required this.selected,
    required this.today,
    required this.open,
    required this.done,
    required this.onTap,
  });

  final int day;
  final bool selected;
  final bool today;
  final int open;
  final int done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Pressable(
        onTap: onTap,
        scale: 0.9,
        semanticLabel: 'Day $day, $open open tasks',
        child: AnimatedContainer(
          duration: AppMotion.fast,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.forest
                : (today ? AppColors.lightGreen : Colors.transparent),
            borderRadius: AppRadius.brSm,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$day',
                style: AppTypography.label.copyWith(
                  color: selected ? Colors.white : AppColors.textPrimary,
                  fontWeight: today || selected
                      ? FontWeight.w800
                      : FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                height: 5,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < open.clamp(0, 3); i++)
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.sprout
                              : AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    for (
                      var i = 0;
                      i < done.clamp(0, 3 - open.clamp(0, 3));
                      i++
                    )
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: selected
                              ? Colors.white.withValues(alpha: 0.5)
                              : AppColors.borderStrong,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Activity / task details
// -----------------------------------------------------------------------------
List<String> _checklistFor(ActivityCategory c) => switch (c) {
  ActivityCategory.irrigation => [
    'Confirm canal turn or start tubewell',
    'Open field gates and check bunds',
    'Walk the field for even spread',
    'Close gates and log water used',
  ],
  ActivityCategory.fertilizer => [
    'Collect bags from store and record stock out',
    'Check soil moisture before applying',
    'Broadcast evenly across the field',
    'Irrigate lightly if no rain is due',
  ],
  ActivityCategory.spraying => [
    'Check wind is under 12 km/h',
    'Calibrate sprayer nozzles',
    'Mix chemical at label rate',
    'Wash equipment and log usage',
  ],
  ActivityCategory.harvesting => [
    'Arrange labour and transport',
    'Prepare crates, bags or trolley',
    'Harvest and grade produce',
    'Record quantity and buyer',
  ],
  ActivityCategory.sowing => [
    'Check seed rate and variety',
    'Prepare seed drill',
    'Sow in good soil moisture',
    'Record seed used',
  ],
  ActivityCategory.tillage => [
    'Check tractor fuel and oil',
    'Attach implement',
    'Complete passes across the field',
    'Level and mark beds',
  ],
  ActivityCategory.labor => [
    'Confirm workers and wages',
    'Assign rows or blocks',
    'Inspect finished work',
    'Record attendance and payment',
  ],
  ActivityCategory.maintenance => [
    'Book service slot',
    'Drain and replace oil',
    'Replace filters and grease points',
    'Log engine hours',
  ],
};

class ActivityDetailsScreen extends ConsumerStatefulWidget {
  const ActivityDetailsScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ActivityDetailsScreen> createState() => _ActivityDetailsState();
}

class _ActivityDetailsState extends ConsumerState<ActivityDetailsScreen> {
  final _checked = <int>{};

  @override
  Widget build(BuildContext context) {
    final a = ref
        .watch(activitiesProvider)
        .where((x) => x.id == widget.id)
        .firstOrNull;
    if (a == null) {
      return PremiumPage(
        title: 'Activity not found',
        children: [
          EmptyStateWidget(
            icon: PhosphorIconsRegular.clipboardText,
            title: 'This activity was removed',
            message: 'It may have been deleted.',
            actionLabel: 'All activities',
            onAction: () => context.open(Routes.allActivities),
          ),
        ],
      );
    }
    final n = ref.read(activitiesProvider.notifier);
    final done = a.status == ActivityStatus.completed;
    final steps = _checklistFor(a.category);
    if (done) _checked.addAll(List.generate(steps.length, (i) => i));
    final days = _dayOf(a.date).difference(_dayOf(Clock.now())).inDays;
    final when = done
        ? 'Completed'
        : (days < 0
              ? '${-days} days overdue'
              : (days == 0 ? 'Due today' : 'Due in $days days'));

    return PremiumPage(
      eyebrow: a.category.label,
      title: a.title,
      subtitle: '${a.field} · ${a.farm}',
      actions: [
        HeaderAction(
          icon: PhosphorIconsRegular.pencilSimple,
          tooltip: 'Edit activity',
          onPressed: () => context.open(Routes.editActivity(a.id)),
        ),
      ],
      bottomBar: done
          ? SecondaryButton(
              label: 'Reopen activity',
              icon: PhosphorIconsRegular.arrowCounterClockwise,
              onPressed: () {
                n.setStatus(a.id, ActivityStatus.scheduled);
                setState(_checked.clear);
              },
            )
          : Row(
              children: [
                if (a.status != ActivityStatus.inProgress) ...[
                  Expanded(
                    child: AppButton(
                      label: 'Start',
                      icon: PhosphorIconsRegular.play,
                      variant: AppButtonVariant.secondary,
                      onPressed: () {
                        n.setStatus(a.id, ActivityStatus.inProgress);
                        showToast(context, 'Marked as in progress.');
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  flex: 2,
                  child: PrimaryButton(
                    label: 'Mark complete',
                    icon: PhosphorIconsBold.checkCircle,
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      n.setStatus(a.id, ActivityStatus.completed);
                      showToast(context, '“${a.title}” completed.');
                    },
                  ),
                ),
              ],
            ),
      children: [
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: done ? AppColors.surfaceMuted : AppColors.forest,
                  borderRadius: AppRadius.brMd,
                ),
                child: Icon(
                  activityIcon(a.category),
                  color: done ? AppColors.textSecondary : Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedSwitcher(
                      duration: AppMotion.medium,
                      child: StatusChip.activity(a.status, dense: false),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$when · ${Fmt.weekday(a.date)} ${Fmt.dayMonth(a.date)}, ${Fmt.time(a.date)}',
                      style: AppTypography.caption.copyWith(
                        color: days < 0 && !done
                            ? AppColors.error
                            : AppColors.textSecondary,
                      ),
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
            InfoItem('Field', a.field, icon: PhosphorIconsRegular.mapPin),
            InfoItem('Farm', a.farm, icon: PhosphorIconsRegular.barn),
            InfoItem(
              'Date',
              Fmt.fullDate(a.date),
              icon: PhosphorIconsRegular.calendarBlank,
            ),
            InfoItem(
              'Time',
              Fmt.time(a.date),
              icon: PhosphorIconsRegular.clock,
            ),
            InfoItem(
              'Assigned to',
              a.assignee ?? 'Unassigned',
              icon: PhosphorIconsRegular.usersThree,
            ),
            InfoItem(
              'Estimated cost',
              a.cost == null ? '—' : Fmt.rs(a.cost!),
              icon: PhosphorIconsRegular.wallet,
            ),
          ],
        ),
        Section(
          title: 'Checklist',
          subtitle: '${_checked.length} of ${steps.length} done',
          child: AppCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                  child: AnimatedProgressBar(
                    value: steps.isEmpty ? 0 : _checked.length / steps.length,
                    height: 6,
                    duration: AppMotion.slow,
                  ),
                ),
                for (var i = 0; i < steps.length; i++)
                  Pressable(
                    onTap: done
                        ? null
                        : () => setState(
                            () => _checked.contains(i)
                                ? _checked.remove(i)
                                : _checked.add(i),
                          ),
                    scale: 0.99,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          SelectionIndicator(
                            selected: _checked.contains(i),
                            style: SelectionCheck.check,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: AnimatedDefaultTextStyle(
                              duration: AppMotion.fast,
                              style: AppTypography.body.copyWith(
                                color: _checked.contains(i)
                                    ? AppColors.textSecondary
                                    : AppColors.textPrimary,
                                decoration: _checked.contains(i)
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                              child: Text(steps[i]),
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
        if (a.notes != null)
          Section(
            title: 'Notes',
            child: AppCard(child: Text(a.notes!, style: AppTypography.body)),
          ),
        Section(
          title: 'Activity log',
          child: AppCard(
            padding: const EdgeInsets.fromLTRB(12, 14, 14, 8),
            child: Column(
              children: [
                TimelineTile(
                  title: 'Planned',
                  subtitle: 'Added to the ${a.farm} schedule',
                  meta: Fmt.dayMonth(a.date.subtract(const Duration(days: 3))),
                  isFirst: true,
                ),
                TimelineTile(
                  title: a.status == ActivityStatus.scheduled
                      ? 'Not started'
                      : 'Started',
                  subtitle: a.assignee == null ? null : 'By ${a.assignee}',
                  meta: a.status == ActivityStatus.scheduled
                      ? null
                      : Fmt.time(a.date),
                  state: a.status == ActivityStatus.scheduled
                      ? TimelineState.upcoming
                      : TimelineState.done,
                ),
                TimelineTile(
                  title: done ? 'Completed' : 'Completion',
                  subtitle: done ? 'Checked off' : 'Waiting',
                  state: done ? TimelineState.done : TimelineState.upcoming,
                  isLast: true,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        AppButton(
          label: 'Delete activity',
          icon: PhosphorIconsRegular.trash,
          variant: AppButtonVariant.ghost,
          onPressed: () async {
            final ok = await confirmAction(
              context,
              title: 'Delete this activity?',
              message: '“${a.title}” will be removed from your schedule.',
              confirmLabel: 'Delete',
              destructive: true,
            );
            if (!ok || !context.mounted) return;
            n.remove(a.id);
            context.pop();
            showToast(context, 'Activity deleted.');
          },
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Edit activity
// -----------------------------------------------------------------------------
class ActivityFormScreen extends ConsumerStatefulWidget {
  const ActivityFormScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ActivityFormScreen> createState() => _ActivityFormState();
}

class _ActivityFormState extends ConsumerState<ActivityFormScreen> {
  late final FarmActivity? _a = ref
      .read(activitiesProvider)
      .where((x) => x.id == widget.id)
      .firstOrNull;
  late final _title = TextEditingController(text: _a?.title);
  late final _assignee = TextEditingController(text: _a?.assignee);
  late final _cost = TextEditingController(
    text: _a?.cost == null ? '' : '${_a!.cost}',
  );
  late final _notes = TextEditingController(text: _a?.notes);
  late ActivityCategory _cat = _a?.category ?? ActivityCategory.irrigation;
  late String _field = _a?.field ?? '';
  late DateTime _date = _a?.date ?? Clock.now();
  late TimeOfDay _time = TimeOfDay.fromDateTime(_a?.date ?? Clock.now());
  bool _submitted = false;

  @override
  void dispose() {
    _title.dispose();
    _assignee.dispose();
    _cost.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    setState(() => _submitted = true);
    if (_a == null || _title.text.trim().length < 3) {
      HapticFeedback.mediumImpact();
      return;
    }
    final date = DateTime(
      _date.year,
      _date.month,
      _date.day,
      _time.hour,
      _time.minute,
    );
    ref
        .read(activitiesProvider.notifier)
        .update(
          _a.copyWith(
            title: _title.text.trim(),
            category: _cat,
            field: _field,
            date: date,
            assignee: _assignee.text.trim().isEmpty
                ? null
                : _assignee.text.trim(),
            cost: int.tryParse(_cost.text.trim()),
            notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          ),
        );
    final messenger = ScaffoldMessenger.of(context);
    context.pop();
    messenger.showSnackBar(const SnackBar(content: Text('Activity updated.')));
  }

  @override
  Widget build(BuildContext context) {
    if (_a == null) {
      return const Scaffold(body: Center(child: Text('Activity not found')));
    }
    final fields = ref
        .watch(farmsProvider)
        .expand((f) => f.fields)
        .map((f) => f.name)
        .toSet()
        .toList();
    if (!fields.contains(_field)) fields.insert(0, _field);
    return FormPage(
      eyebrow: 'Edit activity',
      title: _a.title,
      submitLabel: 'Save changes',
      onSubmit: _save,
      children: [
        FormSection(
          title: 'What',
          children: [
            CustomTextField(
              label: 'Activity',
              controller: _title,
              prefixIcon: activityIcon(_cat),
              textCapitalization: TextCapitalization.sentences,
              errorText: _submitted && _title.text.trim().length < 3
                  ? 'Give the activity a short title'
                  : null,
              onChanged: (_) => setState(() {}),
            ),
            const FieldLabel('Category'),
            ChoiceWrap<ActivityCategory>(
              options: ActivityCategory.values,
              selected: _cat,
              labelOf: (c) => c.label,
              iconOf: activityIcon,
              onSelected: (c) => setState(() => _cat = c),
            ),
          ],
        ),
        FormSection(
          title: 'Where & when',
          children: [
            SelectField(
              label: 'Field',
              value: _field,
              icon: PhosphorIconsRegular.mapPin,
              options: fields,
              onChanged: (v) => setState(() => _field = v),
            ),
            DateField(
              label: 'Date',
              value: _date,
              onChanged: (d) => setState(() => _date = d),
            ),
            TimeField(
              label: 'Time',
              value: _time,
              onChanged: (t) => setState(() => _time = t),
            ),
          ],
        ),
        FormSection(
          title: 'Who & cost',
          children: [
            CustomTextField(
              label: 'Assigned to (optional)',
              hint: 'e.g. Rashid',
              controller: _assignee,
              prefixIcon: PhosphorIconsRegular.user,
              textCapitalization: TextCapitalization.words,
            ),
            CustomTextField(
              label: 'Estimated cost (optional)',
              hint: '0',
              controller: _cost,
              prefixText: 'Rs ',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            CustomTextField(
              label: 'Notes (optional)',
              controller: _notes,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
            ),
          ],
        ),
      ],
    );
  }
}
