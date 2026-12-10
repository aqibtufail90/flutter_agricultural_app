import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../core/widgets/cards/activity_card.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import 'activity_sheets.dart';

class ActivitiesScreen extends ConsumerStatefulWidget {
  const ActivitiesScreen({super.key});

  @override
  ConsumerState<ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends ConsumerState<ActivitiesScreen> {
  int _tab = 0;
  ActivityCategory? _category;
  DateTime? _day;

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<FarmActivity> _visible(List<FarmActivity> all) {
    final today = Clock.now();
    Iterable<FarmActivity> list;
    if (_day != null) {
      list = all.where((a) => _sameDay(a.date, _day!));
    } else {
      list = switch (_tab) {
        0 => all.where((a) => _sameDay(a.date, today)),
        1 => all.where(
          (a) =>
              a.status != ActivityStatus.completed &&
              a.date.isAfter(DateTime(today.year, today.month, today.day + 1)),
        ),
        _ => all.where((a) => a.status == ActivityStatus.completed),
      };
    }
    if (_category != null) list = list.where((a) => a.category == _category);
    final sorted = list.toList()..sort((a, b) => a.date.compareTo(b.date));
    if (_tab == 2 && _day == null) return sorted.reversed.toList();
    return sorted;
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(activitiesProvider);
    final today = Clock.now();
    final weekStart = DateTime(
      today.year,
      today.month,
      today.day - (today.weekday - 1),
    );
    final week = [for (var i = 0; i < 7; i++) weekStart.add(Duration(days: i))];
    final weekItems = all
        .where(
          (a) =>
              !a.date.isBefore(weekStart) &&
              a.date.isBefore(weekStart.add(const Duration(days: 7))),
        )
        .toList();
    final weekDone = weekItems
        .where((a) => a.status == ActivityStatus.completed)
        .length;
    final counts = [
      all.where((a) => _sameDay(a.date, today)).length,
      all
          .where(
            (a) =>
                a.status != ActivityStatus.completed &&
                a.date.isAfter(
                  DateTime(today.year, today.month, today.day + 1),
                ),
          )
          .length,
      all.where((a) => a.status == ActivityStatus.completed).length,
    ];
    final visible = _visible(all);

    // Group by day
    final groups = <DateTime, List<FarmActivity>>{};
    for (final a in visible) {
      groups
          .putIfAbsent(
            DateTime(a.date.year, a.date.month, a.date.day),
            () => [],
          )
          .add(a);
    }

    final side = Responsive.sidePadding(context);
    final page = EdgeInsets.symmetric(horizontal: side);
    return Scaffold(
      floatingActionButton: Padding(
        padding: EdgeInsets.only(
          bottom: ShellScope.maybeOf(context)?.usesRail == false
              ? ShellScope.clearanceOf(context) - 24
              : 0,
        ),
        child: _AddButton(
          onTap: () => showAddActivitySheet(context, category: _category),
        ),
      ),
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: PageTitle(
                            eyebrow: 'Farm activities',
                            title: 'Activities',
                            subtitle: Fmt.fullDate(today),
                            compact: Responsive.isCompact(context),
                          ),
                        ),
                        HeaderAction(
                          icon: PhosphorIconsRegular.calendarDots,
                          tooltip: 'Task calendar',
                          onPressed: () => context.open(Routes.taskCalendar),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    // Week summary
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              _Ring(
                                value: weekItems.isEmpty
                                    ? 0
                                    : weekDone / weekItems.length,
                                label: '$weekDone/${weekItems.length}',
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'This week',
                                      style: AppTypography.subtitle.copyWith(
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '$weekDone of ${weekItems.length} tasks done · ${weekItems.where((a) => a.status == ActivityStatus.inProgress).length} in progress',
                                      style: AppTypography.caption,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              for (final d in week)
                                Expanded(
                                  child: _DayCell(
                                    date: d,
                                    isToday: _sameDay(d, today),
                                    selected:
                                        _day != null && _sameDay(d, _day!),
                                    count: all
                                        .where((a) => _sameDay(a.date, d))
                                        .length,
                                    onTap: () => setState(
                                      () => _day =
                                          _day != null && _sameDay(_day!, d)
                                          ? null
                                          : d,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    ShortcutRow(
                      children: [
                        ShortcutButton(
                          icon: PhosphorIconsRegular.hourglass,
                          label: 'Upcoming',
                          onTap: () => context.open(Routes.upcomingTasks),
                        ),
                        ShortcutButton(
                          icon: PhosphorIconsRegular.checks,
                          label: 'Completed',
                          onTap: () => context.open(Routes.completedTasks),
                        ),
                        ShortcutButton(
                          icon: PhosphorIconsRegular.calendarDots,
                          label: 'Calendar',
                          onTap: () => context.open(Routes.taskCalendar),
                        ),
                        ShortcutButton(
                          icon: PhosphorIconsRegular.listChecks,
                          label: 'All tasks',
                          onTap: () => context.open(Routes.allActivities),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    AnimatedOpacity(
                      opacity: _day == null ? 1 : 0.45,
                      duration: const Duration(milliseconds: 200),
                      child: SegmentedTabs(
                        labels: const ['Today', 'Upcoming', 'Completed'],
                        counts: counts,
                        index: _tab,
                        onChanged: (i) => setState(() {
                          _tab = i;
                          _day = null;
                        }),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: page,
                  children: [
                    ChoicePill(
                      label: 'All',
                      selected: _category == null,
                      onTap: () => setState(() => _category = null),
                    ),
                    for (final c in ActivityCategory.values) ...[
                      const SizedBox(width: 8),
                      ChoicePill(
                        label: c.label,
                        icon: activityIcon(c),
                        selected: _category == c,
                        onTap: () => setState(
                          () => _category = _category == c ? null : c,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (_day != null)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(side, 14, side, 0),
                sliver: SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                    decoration: BoxDecoration(
                      color: AppColors.lightGreen,
                      borderRadius: AppRadius.brMd,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          PhosphorIconsRegular.calendarBlank,
                          size: 16,
                          color: AppColors.forest,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Showing ${Fmt.fullDate(_day!)}',
                            style: AppTypography.label.copyWith(
                              color: AppColors.forest,
                            ),
                          ),
                        ),
                        Pressable(
                          onTap: () => setState(() => _day = null),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Text(
                              'Clear',
                              style: AppTypography.label.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (visible.isEmpty)
              SliverToBoxAdapter(
                child: EmptyStateWidget(
                  icon: _tab == 2
                      ? PhosphorIconsRegular.checkCircle
                      : PhosphorIconsRegular.calendarCheck,
                  title: _tab == 2 && _day == null
                      ? 'Nothing completed yet'
                      : 'No activities here',
                  message: _category != null
                      ? 'No ${_category!.label.toLowerCase()} activities in this view.'
                      : 'Plan your next field task and it will appear here.',
                  actionLabel: 'Add activity',
                  onAction: () =>
                      showAddActivitySheet(context, category: _category),
                ),
              )
            else
              for (final entry in groups.entries) ...[
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side, 22, side, 10),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: [
                        Text(
                          Fmt.relativeDay(entry.key, today),
                          style: AppTypography.title,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _sameDay(entry.key, today) ||
                                  (entry.key
                                              .difference(
                                                DateTime(
                                                  today.year,
                                                  today.month,
                                                  today.day,
                                                ),
                                              )
                                              .inDays)
                                          .abs() ==
                                      1
                              ? Fmt.dayMonth(entry.key)
                              : '',
                          style: AppTypography.caption,
                        ),
                        const Spacer(),
                        Text(
                          '${entry.value.length} ${entry.value.length == 1 ? 'task' : 'tasks'}',
                          style: AppTypography.caption,
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: page,
                  sliver: SliverList.builder(
                    itemCount: entry.value.length,
                    itemBuilder: (context, i) => _TimelineRow(
                      activity: entry.value[i],
                      first: i == 0,
                      last: i == entry.value.length - 1,
                      onTap: () =>
                          context.open(Routes.activity(entry.value[i].id)),
                    ),
                  ),
                ),
              ],
            const SliverToBoxAdapter(child: NavClearance(extra: 70)),
          ],
        ),
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.activity,
    required this.first,
    required this.last,
    required this.onTap,
  });

  final FarmActivity activity;
  final bool first;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = activity.status == ActivityStatus.completed;
    final active = activity.status == ActivityStatus.inProgress;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 20,
            child: Column(
              children: [
                Container(
                  width: 2,
                  height: 26,
                  color: first ? Colors.transparent : AppColors.border,
                ),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done
                        ? AppColors.primary
                        : (active ? AppColors.forest : Colors.white),
                    border: Border.all(
                      color: done || active
                          ? AppColors.primary
                          : AppColors.borderStrong,
                      width: 2.5,
                    ),
                    boxShadow: active
                        ? AppShadows.focusRing(AppColors.fresh)
                        : null,
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: last ? Colors.transparent : AppColors.border,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ActivityCard(
                activity: activity,
                onTap: onTap,
                showDate: false,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.isToday,
    required this.selected,
    required this.count,
    required this.onTap,
  });

  final DateTime date;
  final bool isToday;
  final bool selected;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final highlight = selected || (isToday && !selected);
    return Pressable(
      onTap: onTap,
      scale: 0.92,
      semanticLabel: '${Fmt.fullDate(date)}, $count tasks',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.forest
              : (isToday ? AppColors.lightGreen : Colors.transparent),
          borderRadius: AppRadius.brSm,
        ),
        child: Column(
          children: [
            Text(
              Fmt.weekday(date).substring(0, 1),
              style: AppTypography.micro.copyWith(
                color: selected ? AppColors.sprout : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${date.day}',
              style: AppTypography.numberS.copyWith(
                color: selected
                    ? Colors.white
                    : (highlight ? AppColors.forest : AppColors.textPrimary),
              ),
            ),
            const SizedBox(height: 5),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < math.min(count, 3); i++)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? AppColors.sprout : AppColors.primary,
                    ),
                  ),
                if (count == 0) const SizedBox(height: 4),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.value, required this.label});

  final double value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 54,
      height: 54,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value),
        duration: const Duration(milliseconds: 1000),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: v,
              strokeWidth: 6,
              strokeCap: StrokeCap.round,
              color: AppColors.primary,
              backgroundColor: AppColors.lightGreen,
            ),
            Center(
              child: Text(
                label,
                style: AppTypography.micro.copyWith(
                  color: AppColors.forest,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.94,
      semanticLabel: 'Add activity',
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: AppColors.forest,
          borderRadius: AppRadius.brPill,
          boxShadow: AppShadows.button,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(PhosphorIconsBold.plus, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(
              'Add Activity',
              style: AppTypography.button.copyWith(
                color: Colors.white,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
