import 'package:flutter/material.dart';

import '../../../data/models/models.dart';
import '../../icons/phosphor_icons.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_typography.dart';
import '../../utils/formatters.dart';
import '../app_card.dart';
import '../charts/area_chart.dart';

/// Net profit headline with revenue/expense split and a trend chart.
class FinancialSummaryCard extends StatelessWidget {
  const FinancialSummaryCard({
    super.key,
    required this.months,
    required this.periodLabel,
    this.changeVsLast,
    this.onTap,
    this.chartHeight = 170,
  });

  final List<MonthlyFinance> months;
  final String periodLabel;
  final double? changeVsLast;
  final VoidCallback? onTap;
  final double chartHeight;

  @override
  Widget build(BuildContext context) {
    final revenue = months.fold<int>(0, (a, m) => a + m.revenue);
    final expenses = months.fold<int>(0, (a, m) => a + m.expenses);
    final profit = revenue - expenses;
    final margin = revenue == 0 ? 0.0 : profit / revenue;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Net profit · $periodLabel',
                  style: AppTypography.caption,
                ),
              ),
              if (changeVsLast != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.lightGreen,
                    borderRadius: AppRadius.brPill,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        PhosphorIconsBold.trendUp,
                        size: 12,
                        color: AppColors.forest,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '+${(changeVsLast! * 100).toStringAsFixed(1)}%',
                        style: AppTypography.micro.copyWith(
                          color: AppColors.forest,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: profit.toDouble()),
            duration: const Duration(milliseconds: 1200),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                Fmt.rs(v),
                style: AppTypography.numberXL.copyWith(fontSize: 30),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${Fmt.percent(margin, decimals: 1)} profit margin',
            style: AppTypography.caption.copyWith(color: AppColors.primary),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _Figure(
                  label: 'Revenue',
                  value: Fmt.rsCompact(revenue),
                  color: AppColors.forest,
                  icon: PhosphorIconsBold.arrowDownLeft,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Figure(
                  label: 'Expenses',
                  value: Fmt.rsCompact(expenses),
                  color: AppColors.fresh,
                  icon: PhosphorIconsBold.arrowUpRight,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          AreaChart(
            height: chartHeight,
            labels: [for (final m in months) m.month],
            initialSelection: months.length - 2,
            series: [
              ChartSeries(
                name: 'Revenue',
                values: [for (final m in months) m.revenue],
                color: AppColors.forest,
                filled: true,
              ),
              ChartSeries(
                name: 'Expenses',
                values: [for (final m in months) m.expenses],
                color: AppColors.fresh,
                dashed: true,
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ChartLegend(color: AppColors.forest, label: 'Revenue'),
              SizedBox(width: 18),
              ChartLegend(
                color: AppColors.fresh,
                label: 'Expenses',
                dashed: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: AppRadius.brMd,
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 14,
              color: color == AppColors.fresh ? AppColors.primary : color,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTypography.micro),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: AppTypography.numberS.copyWith(fontSize: 15),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
