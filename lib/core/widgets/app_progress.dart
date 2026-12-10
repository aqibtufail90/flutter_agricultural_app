import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';

bool _isBrandGreen(Color c) =>
    c == AppColors.primary || c == AppColors.forest || c == AppColors.fresh;

/// Rounded progress bar that animates from its previous value.
class AnimatedProgressBar extends StatelessWidget {
  const AnimatedProgressBar({
    super.key,
    required this.value,
    this.height = 6,
    this.color = AppColors.primary,
    this.track = AppColors.lightGreen,
    this.duration = const Duration(milliseconds: 900),
  });

  final double value;
  final double height;
  final Color color;
  final Color track;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      value: '${(value * 100).round()}%',
      child: Container(
        height: height,
        decoration: BoxDecoration(color: track, borderRadius: AppRadius.brPill),
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.clamp(0, 1)),
          duration: duration,
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => FractionallySizedBox(
            widthFactor: v,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: AppRadius.brPill,
                // Brand greens get a fresh-green sheen; semantic colours
                // (warning, error, water) stay true to their hue.
                gradient: LinearGradient(
                  colors: [
                    color,
                    _isBrandGreen(color)
                        ? Color.lerp(color, AppColors.fresh, 0.6)!
                        : Color.lerp(color, Colors.white, 0.18)!,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Segmented step indicator for multi-step flows.
class StepProgress extends StatelessWidget {
  const StepProgress({super.key, required this.step, required this.total});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step $step of $total',
      child: Row(
        children: [
          for (var i = 0; i < total; i++) ...[
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOutCubic,
                height: 4,
                decoration: BoxDecoration(
                  color: i < step ? AppColors.primary : AppColors.border,
                  borderRadius: AppRadius.brPill,
                ),
              ),
            ),
            if (i < total - 1) const SizedBox(width: 5),
          ],
        ],
      ),
    );
  }
}

/// Animated pill-style page indicator.
class PageDots extends StatelessWidget {
  const PageDots({
    super.key,
    required this.count,
    required this.index,
    this.light = false,
  });

  final int count;
  final int index;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Page ${index + 1} of $count',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == index ? 26 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == index
                    ? (light ? Colors.white : AppColors.forest)
                    : (light
                          ? Colors.white.withValues(alpha: 0.4)
                          : AppColors.borderStrong),
                borderRadius: AppRadius.brPill,
              ),
            ),
        ],
      ),
    );
  }
}
