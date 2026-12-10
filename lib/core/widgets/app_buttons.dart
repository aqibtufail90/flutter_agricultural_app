import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_shadows.dart';
import '../theme/app_typography.dart';
import 'pressable.dart';

enum AppButtonVariant { primary, secondary, tonal, ghost, light }

enum AppButtonSize { large, medium, small }

/// The one button used across the app. [PrimaryButton] and [SecondaryButton]
/// are thin, intention-revealing wrappers around it.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.large,
    this.icon,
    this.trailingIcon,
    this.loading = false,
    this.expand = true,
    this.leading,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  final IconData? trailingIcon;
  final Widget? leading;
  final bool loading;
  final bool expand;

  bool get _enabled => onPressed != null && !loading;

  double get _height => switch (size) {
    AppButtonSize.large => 56,
    AppButtonSize.medium => 48,
    AppButtonSize.small => 38,
  };

  @override
  Widget build(BuildContext context) {
    final (
      Color bg,
      Color fg,
      Border? border,
      List<BoxShadow> shadow,
    ) = switch (variant) {
      AppButtonVariant.primary => (
        _enabled ? AppColors.forest : AppColors.borderStrong,
        AppColors.white,
        null,
        _enabled ? AppShadows.button : AppShadows.none,
      ),
      AppButtonVariant.secondary => (
        AppColors.white,
        _enabled ? AppColors.forest : AppColors.textTertiary,
        Border.all(color: AppColors.border, width: 1.5),
        AppShadows.none,
      ),
      AppButtonVariant.tonal => (
        AppColors.lightGreen,
        _enabled ? AppColors.forest : AppColors.textTertiary,
        null,
        AppShadows.none,
      ),
      AppButtonVariant.ghost => (
        Colors.transparent,
        _enabled ? AppColors.forest : AppColors.textTertiary,
        null,
        AppShadows.none,
      ),
      AppButtonVariant.light => (
        AppColors.white,
        AppColors.forest,
        null,
        AppShadows.card,
      ),
    };

    final textStyle = AppTypography.button.copyWith(
      color: fg,
      fontSize: size == AppButtonSize.small
          ? 13
          : (size == AppButtonSize.medium ? 15 : 16),
    );
    final iconSize = size == AppButtonSize.small ? 16.0 : 20.0;

    final content = AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: loading
          ? SizedBox(
              key: const ValueKey('loading'),
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: fg,
                backgroundColor: fg.withValues(alpha: 0.2),
              ),
            )
          : Row(
              key: const ValueKey('label'),
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 10)],
                if (icon != null) ...[
                  Icon(icon, size: iconSize, color: fg),
                  const SizedBox(width: 8),
                ],
                // Narrow buttons scale the label slightly rather than cut it.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, style: textStyle, maxLines: 1),
                  ),
                ),
                if (trailingIcon != null) ...[
                  const SizedBox(width: 8),
                  Icon(trailingIcon, size: iconSize, color: fg),
                ],
              ],
            ),
    );

    return Pressable(
      onTap: _enabled ? onPressed : null,
      semanticLabel: label,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        height: _height,
        width: expand ? double.infinity : null,
        padding: EdgeInsets.symmetric(
          horizontal: size == AppButtonSize.small
              ? 14
              : (MediaQuery.sizeOf(context).width < 360 ? 14 : 22),
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: size == AppButtonSize.small
              ? AppRadius.brSm
              : AppRadius.brMd,
          border: border,
          boxShadow: shadow,
        ),
        alignment: Alignment.center,
        child: content,
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.loading = false,
    this.size = AppButtonSize.large,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool loading;
  final AppButtonSize size;

  @override
  Widget build(BuildContext context) => AppButton(
    label: label,
    onPressed: onPressed,
    icon: icon,
    trailingIcon: trailingIcon,
    loading: loading,
    size: size,
  );
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.leading,
    this.size = AppButtonSize.large,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Widget? leading;
  final AppButtonSize size;

  @override
  Widget build(BuildContext context) => AppButton(
    label: label,
    onPressed: onPressed,
    icon: icon,
    leading: leading,
    size: size,
    variant: AppButtonVariant.secondary,
  );
}

/// Round, bordered icon button used in headers (back, notifications…).
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.size = 44,
    this.tooltip,
    this.badge = false,
    this.dark = false,
    this.iconColor,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final double size;
  final String? tooltip;
  final bool badge;
  final bool dark;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final button = Pressable(
      onTap: onPressed,
      scale: 0.92,
      semanticLabel: tooltip,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: dark ? Colors.white.withValues(alpha: 0.16) : AppColors.white,
          shape: BoxShape.circle,
          border: Border.all(
            color: dark
                ? Colors.white.withValues(alpha: 0.22)
                : AppColors.border,
          ),
          boxShadow: dark ? null : AppShadows.xs,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              icon,
              size: size * 0.46,
              color:
                  iconColor ?? (dark ? AppColors.white : AppColors.textPrimary),
            ),
            if (badge)
              Positioned(
                top: size * 0.24,
                right: size * 0.26,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: AppColors.fresh,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.white, width: 1.8),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// Compact inline text action, e.g. "See all", "Forgot password?".
class TextAction extends StatelessWidget {
  const TextAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = AppColors.primary,
    this.icon,
    this.style,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final IconData? icon;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onPressed,
      scale: 0.95,
      haptic: false,
      semanticLabel: label,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: (style ?? AppTypography.label).copyWith(color: color),
            ),
            if (icon != null) ...[
              const SizedBox(width: 4),
              Icon(icon, size: 14, color: color),
            ],
          ],
        ),
      ),
    );
  }
}
