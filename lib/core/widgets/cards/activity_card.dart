import 'package:flutter/material.dart';

import '../../../data/models/models.dart';
import '../../icons/phosphor_icons.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_typography.dart';
import '../../utils/formatters.dart';
import '../app_card.dart';
import '../app_chips.dart';

IconData activityIcon(ActivityCategory c) => switch (c) {
  ActivityCategory.irrigation => PhosphorIconsRegular.drop,
  ActivityCategory.fertilizer => PhosphorIconsRegular.flask,
  ActivityCategory.spraying => PhosphorIconsRegular.sprayBottle,
  ActivityCategory.harvesting => PhosphorIconsRegular.basket,
  ActivityCategory.sowing => PhosphorIconsRegular.plant,
  ActivityCategory.tillage => PhosphorIconsRegular.tractor,
  ActivityCategory.labor => PhosphorIconsRegular.usersThree,
  ActivityCategory.maintenance => PhosphorIconsRegular.wrench,
};

/// One farm task: icon, title, place, time and status.
class ActivityCard extends StatelessWidget {
  const ActivityCard({
    super.key,
    required this.activity,
    this.onTap,
    this.showDate = true,
  });

  final FarmActivity activity;
  final VoidCallback? onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final done = activity.status == ActivityStatus.completed;
    final active = activity.status == ActivityStatus.inProgress;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: active
                  ? AppColors.forest
                  : (done ? AppColors.surfaceMuted : AppColors.mint),
              borderRadius: AppRadius.brMd,
            ),
            child: Icon(
              activityIcon(activity.category),
              size: 22,
              color: active
                  ? Colors.white
                  : (done ? AppColors.textSecondary : AppColors.forest),
            ),
          ),
          const SizedBox(width: 14),
          // Title and place/time get the full width; status sits on its own
          // line so nothing important is truncated on narrow phones.
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activity.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.subtitle.copyWith(
                    fontSize: 15,
                    color: done
                        ? AppColors.textSecondary
                        : AppColors.textPrimary,
                    decoration: done ? TextDecoration.lineThrough : null,
                    decorationColor: AppColors.textTertiary,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      PhosphorIconsRegular.mapPin,
                      size: 13,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        activity.field,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Icon(
                      PhosphorIconsRegular.clock,
                      size: 13,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      showDate
                          ? '${Fmt.relativeDay(activity.date, Clock.now())}, ${Fmt.time(activity.date)}'
                          : Fmt.time(activity.date),
                      maxLines: 1,
                      style: AppTypography.caption,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    StatusChip.activity(activity.status, dense: true),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        activity.category.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.micro,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 6),
            const Padding(
              padding: EdgeInsets.only(top: 14),
              child: Icon(
                PhosphorIconsRegular.caretRight,
                size: 16,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
