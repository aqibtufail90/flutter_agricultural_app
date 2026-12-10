import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../core/widgets/cards/activity_card.dart';
import '../../core/widgets/cards/crop_card.dart';
import '../../core/widgets/cards/financial_summary_card.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import '../../state/modules_state.dart';
import '../../state/account_state.dart';
import '../../state/alerts_state.dart';
import '../../state/analytics_state.dart';
import '../../state/weather_state.dart';
import '../activities/activity_sheets.dart';
import '../finance/finance_screens.dart';
import '../weather/weather_panel.dart';
import 'dashboard_sheets.dart';

/// Home: a calm, information-rich overview that leads into every module.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider);
    final farm = ref.watch(selectedFarmProvider);
    final crops = ref.watch(activeCropsProvider);
    final upcoming = ref.watch(upcomingActivitiesProvider);
    final transactions = ref.watch(transactionsProvider);
    final unread = ref.watch(unreadAlertsProvider) > 0;
    final lowStock = ref.watch(inventoryProvider).where((i) => i.isLow).length;
    final wagesDue = ref
        .watch(laborPaymentsProvider)
        .where((p) => !p.paid)
        .length;
    final serviceDue = ref
        .watch(equipmentProvider)
        .where((e) => e.serviceDue && e.hours > 0)
        .length;
    final today = upcoming
        .where(
          (a) =>
              a.date.year == Clock.now().year &&
              a.date.month == Clock.now().month &&
              a.date.day == Clock.now().day,
        )
        .length;
    final season = ref.watch(seasonSummaryProvider);
    final sixMonths = ref.watch(sixMonthSummaryProvider);
    final side = Responsive.sidePadding(context);
    final page = EdgeInsets.symmetric(horizontal: side);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.forest,
          backgroundColor: Colors.white,
          // Farm records update live; pulling refreshes the weather.
          onRefresh: () =>
              ref.read(weatherProvider.notifier).refresh(force: true),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              // Header ---------------------------------------------------------
              SliverPadding(
                padding: EdgeInsets.fromLTRB(side, 12, side, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Pressable(
                            onTap: () => context.open(Routes.profile),
                            semanticLabel: 'Open profile',
                            child: UserAvatar(
                              name: profile.fullName,
                              photo: profile.photo,
                              size: 48,
                              ring: true,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${Fmt.greeting(DateTime.now())}, ${Fmt.firstName(profile.fullName)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.h3,
                                ),
                                Text(
                                  '${Fmt.weekdayLong(Clock.now())}, ${Fmt.dayMonth(Clock.now())}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.caption,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          HeaderAction(
                            icon: PhosphorIconsRegular.bell,
                            tooltip: 'Notifications',
                            badge: unread,
                            onPressed: () => context.open(Routes.notifications),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (farm != null) _FarmSwitcher(farm: farm),
                    ],
                  ),
                ),
              ),
              // Weather --------------------------------------------------------
              SliverPadding(
                padding: EdgeInsets.fromLTRB(side, 18, side, 0),
                sliver: SliverToBoxAdapter(child: const WeatherPanel()),
              ),
              // Today ----------------------------------------------------------
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: SizedBox(
                    height: 64,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: page,
                      clipBehavior: Clip.none,
                      children: [
                        _TodayChip(
                          icon: PhosphorIconsFill.calendarCheck,
                          value: '$today',
                          label: 'tasks today',
                          onTap: () => context.open(Routes.activities),
                        ),
                        if (lowStock > 0)
                          _TodayChip(
                            icon: PhosphorIconsFill.package,
                            value: '$lowStock',
                            label: 'items low',
                            tone: AppColors.warning,
                            onTap: () => context.open(Routes.lowStock),
                          ),
                        if (wagesDue > 0)
                          _TodayChip(
                            icon: PhosphorIconsFill.money,
                            value: '$wagesDue',
                            label: 'wages due',
                            onTap: () => context.open(Routes.laborPayments),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: page,
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Farm statistics ------------------------------------------
                    if (farm == null)
                      Section(
                        title: 'Farm overview',
                        top: 24,
                        child: AppCard(
                          child: EmptyStateWidget(
                            compact: true,
                            icon: PhosphorIconsRegular.barn,
                            title: 'No farm yet',
                            message:
                                'Add your farm to see its land, fields and work here.',
                            actionLabel: 'Add farm',
                            onAction: () => context.open(Routes.newFarm),
                          ),
                        ),
                      )
                    else
                      Section(
                        title: 'Farm overview',
                        subtitle: farm.name,
                        actionLabel: 'Details',
                        onAction: () => context.open(Routes.farm(farm.id)),
                        top: 24,
                        child: MetricGrid(
                          children: [
                            MetricTile(
                              icon: PhosphorIconsRegular.ruler,
                              value: Fmt.acres(farm.acres),
                              label:
                                  'Total land · ${farm.fields.length} fields',
                              onTap: () => context.open(Routes.fields(farm.id)),
                            ),
                            MetricTile(
                              icon: PhosphorIconsRegular.plant,
                              value: '${crops.length} crops',
                              label: 'Active this season',
                              onTap: () => context.open(Routes.crops),
                            ),
                            MetricTile(
                              icon: PhosphorIconsRegular.wallet,
                              value: Fmt.rsCompact(season.expenses),
                              label: 'Expenses · ${season.period.label}',
                              onTap: () => context.open(Routes.expenses),
                            ),
                            MetricTile(
                              icon: PhosphorIconsRegular.calendarCheck,
                              value: '${upcoming.length} tasks',
                              label: 'Upcoming activities',
                              onTap: () => context.open(Routes.upcomingTasks),
                            ),
                          ],
                        ),
                      ),
                    // Quick actions --------------------------------------------
                    Section(
                      title: 'Quick actions',
                      child: ShortcutRow(
                        children: [
                          ShortcutButton(
                            icon: PhosphorIconsRegular.plant,
                            label: 'Add Crop',
                            onTap: () => showAddCropSheet(context),
                          ),
                          ShortcutButton(
                            icon: PhosphorIconsRegular.receipt,
                            label: 'Add Expense',
                            onTap: () => showAddExpenseSheet(context),
                          ),
                          ShortcutButton(
                            icon: PhosphorIconsRegular.clipboardText,
                            label: 'Record Activity',
                            onTap: () => showAddActivitySheet(context),
                          ),
                          ShortcutButton(
                            icon: PhosphorIconsRegular.handCoins,
                            label: 'Add Income',
                            onTap: () => showAddIncomeSheet(context),
                          ),
                        ],
                      ),
                    ),
                    // Modules --------------------------------------------------
                    Section(
                      title: 'Manage your farm',
                      child: ResponsiveGrid(
                        minItemWidth: 72,
                        spacing: 10,
                        runSpacing: 14,
                        minColumns: 4,
                        maxColumns: 8,
                        children: [
                          _ModuleIcon(
                            icon: PhosphorIconsRegular.wallet,
                            label: 'Finance',
                            onTap: () => context.open(Routes.finance),
                          ),
                          _ModuleIcon(
                            icon: PhosphorIconsRegular.plant,
                            label: 'Crops',
                            onTap: () => context.open(Routes.crops),
                          ),
                          _ModuleIcon(
                            icon: PhosphorIconsRegular.package,
                            label: 'Inventory',
                            badge: lowStock,
                            onTap: () => context.open(Routes.inventory),
                          ),
                          _ModuleIcon(
                            icon: PhosphorIconsRegular.usersThree,
                            label: 'Workforce',
                            onTap: () => context.open(Routes.workforce),
                          ),
                          _ModuleIcon(
                            icon: PhosphorIconsRegular.tractor,
                            label: 'Equipment',
                            badge: serviceDue,
                            onTap: () => context.open(Routes.equipment),
                          ),
                          _ModuleIcon(
                            icon: PhosphorIconsRegular.drop,
                            label: 'Irrigation',
                            onTap: () => context.open(Routes.irrigation),
                          ),
                          _ModuleIcon(
                            icon: PhosphorIconsRegular.storefront,
                            label: 'Market',
                            onTap: () => context.open(Routes.marketplace),
                          ),
                          _ModuleIcon(
                            icon: PhosphorIconsRegular.chartLineUp,
                            label: 'Prices',
                            onTap: () => context.open(Routes.prices),
                          ),
                        ],
                      ),
                    ),
                    Section(
                      title: 'Active crops',
                      subtitle:
                          '${crops.length} crops across ${farm?.activeCrops ?? 0} fields',
                      actionLabel: 'See all',
                      onAction: () => context.open(Routes.myCrops),
                      child: const SizedBox(),
                    ),
                  ]),
                ),
              ),
              // Crops carousel --------------------------------------------------
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 292,
                  child: crops.isEmpty
                      ? EmptyStateWidget(
                          compact: true,
                          title: 'No crops yet',
                          message: 'Add your first crop to track its stages.',
                          actionLabel: 'Add crop',
                          onAction: () => showAddCropSheet(context),
                        )
                      : ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.fromLTRB(side, 2, side, 18),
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
                padding: page,
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Upcoming activities ---------------------------------------
                    Section(
                      title: 'Upcoming activities',
                      actionLabel: 'See all',
                      onAction: () => context.open(Routes.activities),
                      top: 6,
                      child: upcoming.isEmpty
                          ? AppCard(
                              child: EmptyStateWidget(
                                compact: true,
                                icon: PhosphorIconsRegular.calendarCheck,
                                title: 'You\'re all caught up',
                                message:
                                    'No upcoming tasks. Plan the next one now.',
                                actionLabel: 'Record activity',
                                onAction: () => showAddActivitySheet(context),
                              ),
                            )
                          : Column(
                              children: [
                                for (final a in upcoming.take(3)) ...[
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
                    // Financial overview -----------------------------------------
                    Section(
                      title: 'Financial overview',
                      actionLabel: 'Finance',
                      onAction: () => context.open(Routes.finance),
                      child: Column(
                        children: [
                          if (sixMonths.isEmpty)
                            AppCard(
                              child: EmptyStateWidget(
                                compact: true,
                                icon: PhosphorIconsRegular.wallet,
                                title: 'No money recorded yet',
                                message:
                                    'Record what you spend and earn to see your profit here.',
                                actionLabel: 'Add expense',
                                onAction: () => showAddExpenseSheet(context),
                              ),
                            )
                          else
                            FinancialSummaryCard(
                              months: sixMonths.months,
                              periodLabel: sixMonths.period.label,
                              changeVsLast: sixMonths.changeVsLast,
                              onTap: () => context.open(Routes.finance),
                            ),
                          if (transactions.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            ListCard(
                              children: [
                                for (final t in transactions.take(3))
                                  TransactionTile(
                                    t: t,
                                    onTap: () =>
                                        context.open(Routes.transaction(t.id)),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const NavClearance(),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FarmSwitcher extends StatelessWidget {
  const _FarmSwitcher({required this.farm});

  final Farm farm;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          flex: 4,
          child: Pressable(
            onTap: () => showFarmSelector(context),
            scale: 0.97,
            semanticLabel: 'Current farm: ${farm.name}. Tap to switch.',
            child: Container(
              height: 40,
              padding: const EdgeInsets.only(left: 6, right: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: AppRadius.brPill,
                border: Border.all(color: AppColors.border),
                boxShadow: AppShadows.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      color: AppColors.lightGreen,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      PhosphorIconsFill.barn,
                      size: 14,
                      color: AppColors.forest,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: AnimatedSwitcher(
                      duration: AppMotion.medium,
                      child: Text(
                        farm.name,
                        key: ValueKey(farm.id),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    PhosphorIconsBold.caretDown,
                    size: 13,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            '${Fmt.acres(farm.acres)} · ${farm.fields.length} fields',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption,
          ),
        ),
      ],
    );
  }
}

class _TodayChip extends StatelessWidget {
  const _TodayChip({
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
    this.tone = AppColors.primary,
  });

  final IconData icon;
  final String value;
  final String label;
  final VoidCallback onTap;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Pressable(
        onTap: onTap,
        scale: 0.96,
        semanticLabel: '$value $label',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 16, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: AppRadius.brLg,
            border: Border.all(color: AppColors.border.withValues(alpha: 0.8)),
            boxShadow: AppShadows.xs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: 0.12),
                  borderRadius: AppRadius.brSm,
                ),
                child: Icon(icon, size: 17, color: tone),
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: AppTypography.numberS),
                  Text(label, style: AppTypography.micro),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// App-launcher style module entry.
class _ModuleIcon extends StatelessWidget {
  const _ModuleIcon({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.92,
      semanticLabel: badge > 0 ? '$label, $badge alerts' : label,
      excludeSemantics: true,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.border.withValues(alpha: 0.8),
                  ),
                  boxShadow: AppShadows.card,
                ),
                child: Center(
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.mint,
                      borderRadius: AppRadius.brSm,
                    ),
                    child: Icon(icon, size: 21, color: AppColors.forest),
                  ),
                ),
              ),
              if (badge > 0)
                Positioned(
                  right: -4,
                  top: -4,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 20),
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.warning,
                      borderRadius: AppRadius.brPill,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Text(
                      '$badge',
                      style: AppTypography.micro.copyWith(
                        color: Colors.white,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTypography.micro.copyWith(
              color: AppColors.textPrimary,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}
