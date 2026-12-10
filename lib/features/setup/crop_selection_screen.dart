import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_shadows.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/pressable.dart';
import '../../data/catalog/catalog.dart';
import '../../data/models/models.dart';
import '../../state/setup_state.dart';
import 'setup_scaffold.dart';

class CropSelectionScreen extends ConsumerWidget {
  const CropSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(setupProvider.select((s) => s.crops));
    final count = selected.length;

    return SetupScaffold(
      step: 4,
      title: 'What Do You Grow?',
      subtitle:
          'Select every crop you farm. We\'ll tailor stages, tasks and reports to them.',
      ctaLabel: count == 0
          ? 'Select at least one crop'
          : 'Continue with $count ${count == 1 ? 'crop' : 'crops'}',
      onCta: count == 0 ? null : () => context.push(Routes.setupPreferences),
      children: [
        Row(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Container(
                key: ValueKey(count),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: count == 0
                      ? AppColors.surfaceMuted
                      : AppColors.lightGreen,
                  borderRadius: AppRadius.brPill,
                ),
                child: Text(
                  '$count selected',
                  style: AppTypography.micro.copyWith(
                    color: count == 0
                        ? AppColors.textSecondary
                        : AppColors.forest,
                  ),
                ),
              ),
            ),
            const Spacer(),
            Text('Multiple choice', style: AppTypography.caption),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, c) {
            final w = (c.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final crop in Catalog.selectableCrops)
                  SizedBox(
                    width: w,
                    height: w * 1.12,
                    child: _CropTile(
                      crop: crop,
                      selected: selected.contains(crop.id),
                      onTap: () =>
                          ref.read(setupProvider.notifier).toggleCrop(crop.id),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _CropTile extends StatelessWidget {
  const _CropTile({
    required this.crop,
    required this.selected,
    required this.onTap,
  });

  final CropType crop;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: Pressable(
        onTap: onTap,
        scale: 0.96,
        semanticLabel: crop.name,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.all(selected ? 4 : 0),
          decoration: BoxDecoration(
            borderRadius: AppRadius.brXl,
            border: Border.all(
              color: selected ? AppColors.primary : Colors.transparent,
              width: 2.2,
            ),
            color: selected ? AppColors.mint : Colors.transparent,
            boxShadow: selected
                ? AppShadows.focusRing(AppColors.fresh)
                : AppShadows.card,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(selected ? 18 : AppRadius.xl),
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedScale(
                  scale: selected ? 1.06 : 1,
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOutCubic,
                  child: CropImage(crop: crop, decodeWidth: 220),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x00000000),
                        Color(0x00000000),
                        Color(0xCC0B2414),
                      ],
                      stops: [0, 0.45, 1],
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        crop.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.title.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        crop.season,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.primary
                          : AppColors.forest.withValues(alpha: 0.28),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: AnimatedScale(
                      scale: selected ? 1 : 0,
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      child: const Icon(
                        PhosphorIconsBold.check,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
