import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../data/catalog/categories.dart';
import '../../state/analytics_state.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import '../dashboard/dashboard_sheets.dart';

/// One money movement in a list.
class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.t, this.onTap});

  final Transaction t;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return PremiumListTile(
      icon: t.icon,
      iconColor: t.isIncome ? AppColors.forest : AppColors.textSecondary,
      iconBackground: t.isIncome
          ? AppColors.lightGreen
          : AppColors.surfaceMuted,
      title: t.title,
      subtitle: '${t.category} · ${Fmt.relativeDay(t.date, Clock.now())}',
      value: '${t.isIncome ? '+' : '−'}${Fmt.rs(t.amount.abs())}',
      valueColor: t.isIncome ? AppColors.primary : AppColors.textPrimary,
      caption: t.method,
      onTap: onTap,
    );
  }
}

// -----------------------------------------------------------------------------
// Financial dashboard
// -----------------------------------------------------------------------------
class FinanceDashboardScreen extends ConsumerWidget {
  const FinanceDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final season = ref.watch(seasonSummaryProvider);
    final six = ref.watch(sixMonthSummaryProvider);
    final months = six.months;
    final revenue = season.revenue;
    final expenses = season.expenses;
    final net = season.profit;
    final tx = ref.watch(transactionsProvider);
    final loading = ref.watch(transactionsData.stream).isLoading;
    final budgets = ref
        .watch(categoryBudgetsProvider)
        .where((b) => b.hasBudget)
        .toList();
    final change = season.changeVsLast;

    return PremiumPage(
      eyebrow: 'Farm finance',
      title: 'Finance',
      subtitle: '${season.period.label} · all farms',
      actions: [
        HeaderAction(
          icon: PhosphorIconsRegular.fileText,
          tooltip: 'Financial reports',
          onPressed: () => context.open(Routes.financialReports),
        ),
      ],
      children: [
        HeroSummaryCard(
          icon: PhosphorIconsFill.wallet,
          label: 'Net profit this season',
          value: loading ? '…' : Fmt.rs(net),
          caption: season.isEmpty
              ? 'Nothing recorded in ${season.period.label} yet'
              : change == null
              ? '${season.count} transactions this season'
              : '${change >= 0 ? 'Up' : 'Down'} ${Fmt.percent(change.abs(), decimals: 1)} on the season before',
          badge: change == null
              ? null
              : TrendBadge(
                  label: Fmt.percent(change.abs(), decimals: 1),
                  up: change >= 0,
                  onDark: true,
                ),
          metrics: [
            HeroMetric('Income', Fmt.rsCompact(revenue)),
            HeroMetric('Expenses', Fmt.rsCompact(expenses)),
            HeroMetric(
              'Margin',
              revenue == 0 ? '—' : Fmt.percent(net / revenue),
            ),
          ],
          onTap: () => context.open(Routes.profitability),
        ),
        const SizedBox(height: 22),
        ShortcutRow(
          children: [
            ShortcutButton(
              icon: PhosphorIconsRegular.receipt,
              label: 'Add expense',
              onTap: () => showAddExpenseSheet(context),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.handCoins,
              label: 'Add income',
              onTap: () => showAddIncomeSheet(context),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.arrowsDownUp,
              label: 'Transactions',
              onTap: () => context.open(Routes.transactions),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.squaresFour,
              label: 'Categories',
              onTap: () => context.open(Routes.expenseCategories),
            ),
          ],
        ),
        Section(
          title: 'Cash flow',
          subtitle: 'Money in vs money out, last 6 months',
          child: AppCard(
            child: six.isEmpty
                ? EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.chartBar,
                    title: 'No money recorded yet',
                    message:
                        'Your monthly income and expenses appear here as you record them.',
                    actionLabel: 'Add expense',
                    onAction: () => showAddExpenseSheet(context),
                  )
                : GroupedBarChart(
                    colors: const [AppColors.primary, AppColors.sprout],
                    seriesNames: const ['Income', 'Expenses'],
                    initialSelection: months.length - 1,
                    valueFormatter: (v) => Fmt.rsCompact(v),
                    groups: [
                      for (final m in months)
                        BarGroup(m.month, [
                          m.revenue.toDouble(),
                          m.expenses.toDouble(),
                        ]),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 12),
        ResponsiveGrid(
          minItemWidth: 150,
          minColumns: 2,
          children: [
            ModuleTile(
              icon: PhosphorIconsRegular.trendDown,
              title: 'Expenses',
              subtitle: Fmt.rsCompact(expenses),
              onTap: () => context.open(Routes.expenses),
            ),
            ModuleTile(
              icon: PhosphorIconsRegular.trendUp,
              title: 'Income',
              subtitle: Fmt.rsCompact(revenue),
              onTap: () => context.open(Routes.income),
            ),
          ],
        ),
        Section(
          title: 'Budget health',
          subtitle: 'Season budget used per category',
          actionLabel: 'All',
          onAction: () => context.open(Routes.expenseCategories),
          child: AppCard(
            child: budgets.isEmpty
                ? EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.target,
                    title: 'No budgets set',
                    message:
                        'Set a season budget per category to track spending against it.',
                    actionLabel: 'Set budgets',
                    onAction: () => context.open(Routes.expenseCategories),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < budgets.length && i < 4; i++) ...[
                        if (i > 0) const SizedBox(height: 14),
                        _BudgetRow(b: budgets[i]),
                      ],
                    ],
                  ),
          ),
        ),
        Section(
          title: 'Recent transactions',
          actionLabel: 'See all',
          onAction: () => context.open(Routes.transactions),
          child: loading && tx.isEmpty
              ? const LoadingStateWidget(cards: 2)
              : tx.isEmpty
              ? const AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.receipt,
                    title: 'No transactions yet',
                    message:
                        'Everything you spend and earn will be listed here.',
                  ),
                )
              : ListCard(
                  children: [
                    for (final t in tx.take(5))
                      TransactionTile(
                        t: t,
                        onTap: () => context.open(Routes.transaction(t.id)),
                      ),
                  ],
                ),
        ),
        Section(
          title: 'Analyse',
          child: ListCard(
            children: [
              PremiumListTile(
                icon: PhosphorIconsRegular.chartLineUp,
                title: 'Profitability',
                subtitle: 'Margins and profit per acre',
                onTap: () => context.open(Routes.profitability),
              ),
              PremiumListTile(
                icon: PhosphorIconsRegular.plant,
                title: 'Crop-wise profitability',
                subtitle: 'Which crops earn the most',
                onTap: () => context.open(Routes.cropProfitability),
              ),
              PremiumListTile(
                icon: PhosphorIconsRegular.fileText,
                title: 'Financial reports',
                subtitle: 'P&L, cash flow and ledgers',
                onTap: () => context.open(Routes.financialReports),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BudgetRow extends StatelessWidget {
  const _BudgetRow({required this.b, this.showLabel = true});

  final CategoryBudget b;

  /// Off when the surrounding card already names the category.
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final color = b.over
        ? AppColors.error
        : (b.used > 0.9 ? AppColors.warning : AppColors.primary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (showLabel) ...[
              Icon(b.icon, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                showLabel ? b.label : 'Spent of budget',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: showLabel
                    ? AppTypography.label.copyWith(fontWeight: FontWeight.w600)
                    : AppTypography.caption,
              ),
            ),
            Text(
              '${Fmt.rsCompact(b.spent)} / ${Fmt.rsCompact(b.budget)}',
              style: AppTypography.numberS.copyWith(fontSize: 12.5),
            ),
          ],
        ),
        const SizedBox(height: 7),
        AnimatedProgressBar(
          value: b.used.clamp(0, 1),
          height: 7,
          color: color,
          track: b.over ? AppColors.errorSurface : AppColors.surfaceMuted,
        ),
        if (b.over) ...[
          const SizedBox(height: 4),
          Text(
            'Over budget by ${Fmt.rsCompact(b.spent - b.budget)}',
            style: AppTypography.micro.copyWith(color: AppColors.error),
          ),
        ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Expenses / income overview
// -----------------------------------------------------------------------------
class CashflowScreen extends ConsumerStatefulWidget {
  const CashflowScreen({super.key, required this.income});

  final bool income;

  @override
  ConsumerState<CashflowScreen> createState() => _CashflowScreenState();
}

class _CashflowScreenState extends ConsumerState<CashflowScreen> {
  int? _slice;

  @override
  Widget build(BuildContext context) {
    final income = widget.income;
    final six = ref.watch(sixMonthSummaryProvider);
    final months = six.months;
    final values = [
      for (final m in months) (income ? m.revenue : m.expenses).toDouble(),
    ];
    final total = values.fold<double>(0, (a, b) => a + b);
    final tx = ref
        .watch(transactionsProvider)
        .where((t) => t.isIncome == income)
        .toList();
    final map = <String, int>{};
    for (final t in tx.where((t) => six.period.contains(t.date))) {
      map[t.category] = (map[t.category] ?? 0) + t.amount.abs();
    }
    final slices = [
      for (final e in map.entries)
        ExpenseSlice(e.key, e.value, Categories.iconFor(e.key)),
    ]..sort((a, b) => b.amount.compareTo(a.amount));
    final sliceTotal = slices.fold<int>(0, (a, s) => a + s.amount);
    final prev = values.length < 2 ? 0.0 : values[values.length - 2];
    final change = prev == 0 ? null : (values.last - prev) / prev;
    final prevMonth = months.length < 2 ? '' : months[months.length - 2].month;

    return PremiumPage(
      eyebrow: 'Finance',
      title: income ? 'Income' : 'Expenses',
      subtitle: income
          ? 'Sales, subsidies and other money received'
          : 'Where your farm money is going',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: income ? 'Add income' : 'Add expense',
          onPressed: () => income
              ? showAddIncomeSheet(context)
              : showAddExpenseSheet(context),
        ),
      ],
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Total · ${six.period.label}',
                      style: AppTypography.caption,
                    ),
                  ),
                  if (change != null)
                    TrendBadge(
                      label: '${Fmt.percent(change.abs())} vs $prevMonth',
                      up: change >= 0,
                      goodWhenUp: income,
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(Fmt.rs(total), style: AppTypography.numberL),
              const SizedBox(height: 16),
              GroupedBarChart(
                height: 150,
                colors: [income ? AppColors.primary : AppColors.forest],
                initialSelection: months.length - 1,
                valueFormatter: (v) => Fmt.rsCompact(v),
                groups: [
                  for (var i = 0; i < months.length; i++)
                    BarGroup(months[i].month, [values[i]]),
                ],
              ),
            ],
          ),
        ),
        if (slices.isNotEmpty)
          Section(
            title: 'By category',
            subtitle: 'Tap a category to highlight it',
            child: AppCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  DonutChart(
                    size: 172,
                    thickness: 22,
                    highlight: _slice,
                    segments: [
                      for (var i = 0; i < slices.length; i++)
                        DonutSegment(
                          slices[i].amount.toDouble(),
                          AppColors.chartRamp[i % AppColors.chartRamp.length],
                        ),
                    ],
                    center: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _slice == null ? 'Total' : slices[_slice!].label,
                          style: AppTypography.micro,
                          textAlign: TextAlign.center,
                        ),
                        Text(
                          Fmt.rsCompact(
                            _slice == null
                                ? sliceTotal
                                : slices[_slice!].amount,
                          ),
                          style: AppTypography.numberM,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  DistributionBars(
                    items: [
                      for (var i = 0; i < slices.length; i++)
                        BarItem(
                          slices[i].label,
                          slices[i].amount.toDouble(),
                          icon: slices[i].icon,
                          color: AppColors
                              .chartRamp[i % AppColors.chartRamp.length],
                          trailing:
                              '${Fmt.percent(slices[i].amount / sliceTotal)} · ${Fmt.rsCompact(slices[i].amount)}',
                        ),
                    ],
                    onTap: (i) =>
                        setState(() => _slice = _slice == i ? null : i),
                  ),
                ],
              ),
            ),
          ),
        Section(
          title: income ? 'Recent income' : 'Recent expenses',
          actionLabel: 'All transactions',
          onAction: () => context.open(Routes.transactions),
          child: tx.isEmpty
              ? AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.receipt,
                    title: 'Nothing recorded yet',
                    message: 'Add your first ${income ? 'income' : 'expense'}.',
                    actionLabel: income ? 'Add income' : 'Add expense',
                    onAction: () => income
                        ? showAddIncomeSheet(context)
                        : showAddExpenseSheet(context),
                  ),
                )
              : ListCard(
                  children: [
                    for (final t in tx.take(8))
                      TransactionTile(
                        t: t,
                        onTap: () => context.open(Routes.transaction(t.id)),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Transactions history
// -----------------------------------------------------------------------------
class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key, this.category});

  final String? category;

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsState();
}

class _TransactionsState extends ConsumerState<TransactionsScreen> {
  int _filter = 0;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(transactionsProvider);
    final q = _q.toLowerCase();
    final shown = all.where((t) {
      if (widget.category != null && t.category != widget.category) {
        return false;
      }
      final f = switch (_filter) {
        1 => t.isIncome,
        2 => !t.isIncome,
        _ => true,
      };
      return f &&
          (q.isEmpty ||
              t.title.toLowerCase().contains(q) ||
              t.category.toLowerCase().contains(q) ||
              (t.party?.toLowerCase().contains(q) ?? false));
    }).toList();
    final inflow = shown
        .where((t) => t.isIncome)
        .fold<int>(0, (a, t) => a + t.amount);
    final outflow = shown
        .where((t) => !t.isIncome)
        .fold<int>(0, (a, t) => a - t.amount);
    final groups = <String, List<Transaction>>{};
    for (final t in shown) {
      groups
          .putIfAbsent(
            '${Fmt.monthLong(t.date.month)} ${t.date.year}',
            () => [],
          )
          .add(t);
    }

    return PremiumPage(
      eyebrow: 'Finance',
      title: widget.category ?? 'Transactions',
      subtitle: '${shown.length} records',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Add transaction',
          onPressed: () => showAppBottomSheet<void>(
            context: context,
            title: 'Add transaction',
            builder: (sheet) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SheetActionTile(
                  icon: PhosphorIconsRegular.receipt,
                  title: 'Expense',
                  subtitle: 'Money spent on the farm',
                  onTap: () {
                    Navigator.pop(sheet);
                    showAddExpenseSheet(context);
                  },
                ),
                SheetActionTile(
                  icon: PhosphorIconsRegular.handCoins,
                  title: 'Income',
                  subtitle: 'Sales, subsidies, rentals',
                  onTap: () {
                    Navigator.pop(sheet);
                    showAddIncomeSheet(context);
                  },
                ),
              ],
            ),
          ),
        ),
      ],
      header: PremiumSearchField(
        hint: 'Search title, category or party',
        onChanged: (v) => setState(() => _q = v),
      ),
      filters: FilterBar(
        fullWidth: true,
        labels: const ['All', 'Money in', 'Money out'],
        index: _filter,
        onChanged: (i) => setState(() => _filter = i),
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: MiniStat(
                label: 'Money in',
                value: '+${Fmt.rsCompact(inflow)}',
                icon: PhosphorIconsRegular.arrowDownLeft,
                background: AppColors.mint,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MiniStat(
                label: 'Money out',
                value: '−${Fmt.rsCompact(outflow)}',
                icon: PhosphorIconsRegular.arrowUpRight,
                background: Colors.white,
              ),
            ),
          ],
        ),
        if (shown.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 20),
            child: AppCard(
              child: EmptyStateWidget(
                compact: true,
                icon: PhosphorIconsRegular.listMagnifyingGlass,
                title: 'No transactions found',
                message: 'Try another search or filter.',
              ),
            ),
          )
        else
          for (final g in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 22, bottom: 10),
              child: Text(g.key.toUpperCase(), style: AppTypography.overline),
            ),
            ListCard(
              children: [
                for (final t in g.value)
                  TransactionTile(
                    t: t,
                    onTap: () => context.open(Routes.transaction(t.id)),
                  ),
              ],
            ),
          ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Transaction / expense details
// -----------------------------------------------------------------------------
class TransactionDetailsScreen extends ConsumerWidget {
  const TransactionDetailsScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref
        .watch(transactionsProvider)
        .where((x) => x.id == id)
        .firstOrNull;
    if (t == null) {
      return PremiumPage(
        title: 'Transaction not found',
        children: [
          EmptyStateWidget(
            icon: PhosphorIconsRegular.receipt,
            title: 'This record was removed',
            message: 'It may have been deleted.',
            actionLabel: 'All transactions',
            onAction: () => context.open(Routes.transactions),
          ),
        ],
      );
    }
    final color = t.isIncome ? AppColors.primary : AppColors.textPrimary;
    return PremiumPage(
      eyebrow: t.isIncome ? 'Income' : 'Expense',
      title: t.title,
      subtitle: Fmt.fullDate(t.date),
      actions: [
        HeaderAction(
          icon: PhosphorIconsRegular.shareNetwork,
          tooltip: 'Copy receipt',
          onPressed: () async {
            await Clipboard.setData(
              ClipboardData(
                text: [
                  t.title,
                  '${t.isIncome ? 'Income' : 'Expense'}: ${Fmt.rs(t.amount.abs())}',
                  'Date: ${Fmt.fullDate(t.date)}',
                  'Category: ${t.category}',
                  if (t.party != null) 'Party: ${t.party}',
                  'Paid by: ${t.method}',
                  if (t.reference != null) 'Reference: ${t.reference}',
                  if (t.note != null) 'Note: ${t.note}',
                ].join('\n'),
              ),
            );
            if (context.mounted) {
              showToast(
                context,
                'Receipt copied. Paste it into a message.',
                icon: PhosphorIconsFill.copy,
              );
            }
          },
        ),
      ],
      children: [
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
          child: Column(
            children: [
              IconBadge(
                icon: t.icon,
                size: 58,
                iconSize: 28,
                color: t.isIncome ? AppColors.forest : AppColors.textSecondary,
                background: t.isIncome
                    ? AppColors.lightGreen
                    : AppColors.surfaceMuted,
              ),
              const SizedBox(height: 14),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${t.isIncome ? '+' : '−'}${Fmt.rs(t.amount.abs())}',
                  style: AppTypography.numberXL.copyWith(color: color),
                ),
              ),
              const SizedBox(height: 6),
              StatusChip(
                label: t.isIncome ? 'Money in' : 'Money out',
                tone: t.isIncome ? ChipTone.positive : ChipTone.neutral,
                icon: t.isIncome
                    ? PhosphorIconsBold.arrowDownLeft
                    : PhosphorIconsBold.arrowUpRight,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        InfoGrid(
          items: [
            InfoItem('Category', t.category, icon: PhosphorIconsRegular.tag),
            InfoItem(
              'Date',
              Fmt.fullDate(t.date),
              icon: PhosphorIconsRegular.calendarBlank,
            ),
            InfoItem(
              t.isIncome ? 'Received from' : 'Paid to',
              t.party ?? '—',
              icon: PhosphorIconsRegular.storefront,
            ),
            InfoItem('Method', t.method, icon: PhosphorIconsRegular.creditCard),
            InfoItem(
              'Field',
              t.field ?? 'Whole farm',
              icon: PhosphorIconsRegular.mapPin,
            ),
            InfoItem(
              'Reference',
              t.reference ?? '—',
              icon: PhosphorIconsRegular.hash,
            ),
          ],
        ),
        if (t.note != null)
          Section(
            title: 'Note',
            child: AppCard(child: Text(t.note!, style: AppTypography.body)),
          ),
        Section(
          title: 'Related',
          child: ListCard(
            children: [
              PremiumListTile(
                icon: PhosphorIconsRegular.squaresFour,
                title: 'More in ${t.category}',
                subtitle: 'See every ${t.category.toLowerCase()} record',
                onTap: () => context.open(
                  '${Routes.transactions}?category=${Uri.encodeComponent(t.category)}',
                ),
              ),
              PremiumListTile(
                icon: t.isIncome
                    ? PhosphorIconsRegular.trendUp
                    : PhosphorIconsRegular.trendDown,
                title: t.isIncome ? 'Income overview' : 'Expenses overview',
                onTap: () =>
                    context.open(t.isIncome ? Routes.income : Routes.expenses),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AppButton(
          label: 'Delete record',
          icon: PhosphorIconsRegular.trash,
          variant: AppButtonVariant.ghost,
          onPressed: () async {
            final ok = await confirmAction(
              context,
              title: 'Delete this record?',
              message: 'Totals and reports will update immediately.',
              confirmLabel: 'Delete',
              destructive: true,
            );
            if (!ok || !context.mounted) return;
            ref.read(transactionsProvider.notifier).remove(t.id);
            context.pop();
            showToast(context, 'Record deleted.');
          },
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Expense categories & budgets
// -----------------------------------------------------------------------------
class ExpenseCategoriesScreen extends ConsumerWidget {
  const ExpenseCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracked = ref.watch(categoryBudgetsProvider);
    final byLabel = {for (final b in tracked) b.label: b};
    // Every category the user can spend on, plus any they used that this
    // version doesn't list.
    final budgets = [
      for (final b in tracked) b,
      for (final (l, icon) in Categories.expense)
        if (!byLabel.containsKey(l)) CategoryBudget(l, icon, 0, 0),
    ];
    final withBudget = budgets.where((b) => b.hasBudget).toList();
    final budget = withBudget.fold<int>(0, (a, b) => a + b.budget);
    final spent = withBudget.fold<int>(0, (a, b) => a + b.spent);
    final over = budgets.where((b) => b.over).toList();
    final season = CropSeason.of(Clock.today);
    return PremiumPage(
      eyebrow: 'Finance',
      title: 'Expense categories',
      subtitle: 'Season budgets and spending, ${season.label}',
      children: [
        AppCard(
          child: withBudget.isEmpty
              ? const EmptyStateWidget(
                  compact: true,
                  icon: PhosphorIconsRegular.target,
                  title: 'No budgets yet',
                  message:
                      'Tap a category below to set how much you plan to spend on it this season.',
                )
              : Row(
                  children: [
                    ProgressRing(
                      value: budget == 0 ? 0 : (spent / budget).clamp(0, 1),
                      size: 72,
                      stroke: 8,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Budget used', style: AppTypography.caption),
                          Text(
                            '${Fmt.rsCompact(spent)} of ${Fmt.rsCompact(budget)}',
                            style: AppTypography.numberM,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            spent > budget
                                ? '${Fmt.rsCompact(spent - budget)} over for the season'
                                : '${Fmt.rsCompact(budget - spent)} left for the season',
                            style: AppTypography.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
        if (over.isNotEmpty) ...[
          const SizedBox(height: 12),
          InsightBanner(
            tone: BannerTone.warning,
            title: over.length == 1
                ? '${over.first.label} is over budget'
                : '${over.length} categories are over budget',
            message:
                'Spent ${Fmt.rsCompact(over.first.spent)} on ${over.first.label} against a budget of ${Fmt.rsCompact(over.first.budget)}.',
          ),
        ],
        const SizedBox(height: 20),
        ResponsiveGrid(
          minItemWidth: 300,
          maxColumns: 2,
          spacing: 12,
          children: [
            for (var i = 0; i < budgets.length; i++)
              EntranceFade(
                index: i,
                child: AppCard(
                  onTap: () => context.open(
                    '${Routes.transactions}?category=${Uri.encodeComponent(budgets[i].label)}',
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          IconBadge(icon: budgets[i].icon, size: 40),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  budgets[i].label,
                                  style: AppTypography.subtitle,
                                ),
                                Text(
                                  budgets[i].hasBudget
                                      ? '${Fmt.percent(budgets[i].used)} of budget'
                                      : '${Fmt.rsCompact(budgets[i].spent)} spent · no budget',
                                  style: AppTypography.caption,
                                ),
                              ],
                            ),
                          ),
                          TextAction(
                            label: budgets[i].hasBudget ? 'Edit' : 'Set',
                            onPressed: () =>
                                showBudgetSheet(context, budgets[i]),
                          ),
                        ],
                      ),
                      if (budgets[i].hasBudget) ...[
                        const SizedBox(height: 14),
                        _BudgetRow(b: budgets[i], showLabel: false),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Sets, changes or removes the season budget of one category.
Future<void> showBudgetSheet(BuildContext context, CategoryBudget b) {
  return showAppBottomSheet<void>(
    context: context,
    title: '${b.label} budget',
    subtitle: 'How much you plan to spend this crop season.',
    builder: (context) => _BudgetForm(b: b),
  );
}

class _BudgetForm extends ConsumerStatefulWidget {
  const _BudgetForm({required this.b});

  final CategoryBudget b;

  @override
  ConsumerState<_BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends ConsumerState<_BudgetForm> {
  late final _amount = TextEditingController(
    text: widget.b.hasBudget ? '${widget.b.budget}' : '',
  );
  bool _submitted = false;

  int get _value => int.tryParse(_amount.text.trim()) ?? 0;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save(int amount) async {
    setState(() => _submitted = true);
    if (amount < 0) return;
    final nav = Navigator.of(context);
    await setBudget(ref, widget.b.label, amount);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomTextField(
          label: 'Budget (Rs)',
          hint: 'e.g. 150000',
          controller: _amount,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          prefixIcon: PhosphorIconsRegular.wallet,
          errorText: _submitted && _value <= 0 ? 'Enter an amount' : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        Text(
          '${Fmt.rs(widget.b.spent)} spent on ${widget.b.label} so far this season.',
          style: AppTypography.caption,
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          label: 'Save budget',
          icon: PhosphorIconsBold.check,
          onPressed: () =>
              _value <= 0 ? setState(() => _submitted = true) : _save(_value),
        ),
        if (widget.b.hasBudget) ...[
          const SizedBox(height: 8),
          TextAction(label: 'Remove budget', onPressed: () => _save(0)),
        ],
      ],
    );
  }
}

/// Reads `?category=` for the transactions route.
TransactionsScreen transactionsFromState(GoRouterState s) =>
    TransactionsScreen(category: s.uri.queryParameters['category']);
