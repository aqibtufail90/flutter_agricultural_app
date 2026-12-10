import 'package:flutter/material.dart';

import '../../data/models/models.dart';
import '../icons/phosphor_icons.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_typography.dart';
import 'pressable.dart';

enum ChipTone { neutral, positive, active, warning, danger, info, dark }

/// Small pill used for statuses and tags.
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    this.tone = ChipTone.neutral,
    this.icon,
    this.dot = false,
    this.dense = false,
  });

  factory StatusChip.activity(ActivityStatus status, {bool dense = false}) {
    final tone = switch (status) {
      ActivityStatus.scheduled => ChipTone.neutral,
      ActivityStatus.inProgress => ChipTone.active,
      ActivityStatus.completed => ChipTone.positive,
      ActivityStatus.overdue => ChipTone.danger,
    };
    return StatusChip(label: status.label, tone: tone, dot: true, dense: dense);
  }

  factory StatusChip.field(FieldStatus status) {
    return switch (status) {
      FieldStatus.growing => const StatusChip(
        label: 'Growing',
        tone: ChipTone.positive,
        dot: true,
      ),
      FieldStatus.harvesting => const StatusChip(
        label: 'Harvesting',
        tone: ChipTone.warning,
        dot: true,
      ),
      FieldStatus.preparing => const StatusChip(
        label: 'Preparing',
        tone: ChipTone.info,
        dot: true,
      ),
      FieldStatus.fallow => const StatusChip(
        label: 'Fallow',
        tone: ChipTone.neutral,
        dot: true,
      ),
    };
  }

  final String label;
  final ChipTone tone;
  final IconData? icon;
  final bool dot;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (tone) {
      ChipTone.neutral => (AppColors.surfaceMuted, AppColors.textSecondary),
      ChipTone.positive => (AppColors.lightGreen, AppColors.forest),
      ChipTone.active => (AppColors.forest, AppColors.white),
      ChipTone.warning => (AppColors.warningSurface, AppColors.warningText),
      ChipTone.danger => (AppColors.errorSurface, AppColors.error),
      ChipTone.info => (AppColors.waterSurface, const Color(0xFF2F6FA8)),
      ChipTone.dark => (Colors.black.withValues(alpha: 0.28), AppColors.white),
    };
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 8 : 10,
        vertical: dense ? 3 : 5,
      ),
      decoration: BoxDecoration(color: bg, borderRadius: AppRadius.brPill),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: tone == ChipTone.active ? AppColors.sprout : fg,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.micro.copyWith(
                color: fg,
                fontSize: dense ? 10.5 : 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Selectable pill chip with icon, for filters and single/multi choice.
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.showCheck = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool showCheck;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.95,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: selected ? AppColors.forest : AppColors.white,
          borderRadius: AppRadius.brPill,
          border: Border.all(
            color: selected ? AppColors.forest : AppColors.border,
            width: 1.2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showCheck)
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                child: selected
                    ? const Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: Icon(
                          PhosphorIconsBold.check,
                          size: 15,
                          color: AppColors.sprout,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            if (icon != null) ...[
              Icon(
                icon,
                size: 17,
                color: selected ? AppColors.white : AppColors.textSecondary,
              ),
              const SizedBox(width: 7),
            ],
            Text(
              label,
              style: AppTypography.label.copyWith(
                color: selected ? AppColors.white : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Segmented control with a sliding indicator.
class SegmentedTabs extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.counts,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final List<int>? counts;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppRadius.brMd,
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth / labels.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                left: w * index,
                top: 0,
                bottom: 0,
                width: w,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: AppRadius.brSm,
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1414251A),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: i == index,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onChanged(i),
                          child: Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: AnimatedDefaultTextStyle(
                                    duration: const Duration(milliseconds: 200),
                                    style: AppTypography.label.copyWith(
                                      color: i == index
                                          ? AppColors.forest
                                          : AppColors.textSecondary,
                                    ),
                                    child: Text(
                                      labels[i],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                                if (counts != null) ...[
                                  const SizedBox(width: 6),
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: i == index
                                          ? AppColors.lightGreen
                                          : AppColors.border,
                                      borderRadius: AppRadius.brPill,
                                    ),
                                    child: Text(
                                      '${counts![i]}',
                                      style: AppTypography.micro.copyWith(
                                        color: i == index
                                            ? AppColors.forest
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
