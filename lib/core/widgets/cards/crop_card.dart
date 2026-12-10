import 'package:flutter/material.dart';

import '../../../data/models/models.dart';
import '../../icons/phosphor_icons.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_shadows.dart';
import '../../theme/app_typography.dart';
import '../../utils/formatters.dart';
import '../app_image.dart';
import '../app_progress.dart';
import '../pressable.dart';

/// Photo-led card for an active crop: stage, progress and time to harvest.
class CropCard extends StatelessWidget {
  const CropCard({super.key, required this.crop, this.onTap, this.width = 228});

  final ActiveCrop crop;
  final VoidCallback? onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.97,
      semanticLabel: '${crop.crop.name}, ${crop.field}, ${crop.stage}',
      child: Container(
        width: width,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.brXl,
          border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(6),
              child: SizedBox(
                height: 118,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CropImage(
                      crop: crop.crop,
                      borderRadius: AppRadius.brLg,
                      decodeWidth: width,
                    ),
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.94),
                          borderRadius: AppRadius.brPill,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              PhosphorIconsFill.plant,
                              size: 12,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              crop.stage,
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
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          crop.crop.name,
                          style: AppTypography.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        Fmt.percent(crop.progress),
                        style: AppTypography.numberS.copyWith(
                          color: AppColors.forest,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${crop.field} · ${Fmt.acres(crop.acres)}',
                    style: AppTypography.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  AnimatedProgressBar(value: crop.progress),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        PhosphorIconsRegular.calendarBlank,
                        size: 14,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          crop.daysToHarvest <= 14
                              ? 'Harvest in ${crop.daysToHarvest} days'
                              : '${crop.daysToHarvest} days to harvest',
                          style: AppTypography.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
    );
  }
}
