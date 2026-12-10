import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_shadows.dart';
import '../theme/app_spacing.dart';
import 'pressable.dart';

/// Base white surface for all cards.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = AppSpacing.card,
    this.onTap,
    this.color = AppColors.card,
    this.radius = AppRadius.brLg,
    this.shadow = AppShadows.card,
    this.border = true,
    this.margin,
    this.clip = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;
  final BorderRadius radius;
  final List<BoxShadow> shadow;
  final bool border;
  final EdgeInsetsGeometry? margin;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    Widget content = Container(
      margin: margin,
      padding: padding,
      clipBehavior: clip ? Clip.antiAlias : Clip.none,
      decoration: BoxDecoration(
        color: color,
        borderRadius: radius,
        boxShadow: shadow,
        border: border
            ? Border.all(color: AppColors.border.withValues(alpha: 0.7))
            : null,
      ),
      child: child,
    );
    if (onTap != null) {
      content = Pressable(onTap: onTap, scale: 0.98, child: content);
    }
    return content;
  }
}

/// Rounded square that holds an icon — used in stats, lists and settings.
class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    this.size = 40,
    this.color = AppColors.forest,
    this.background = AppColors.mint,
    this.iconSize,
    this.radius,
  });

  final IconData icon;
  final double size;
  final Color color;
  final Color background;
  final double? iconSize;
  final BorderRadius? radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: radius ?? BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, size: iconSize ?? size * 0.5, color: color),
    );
  }
}
