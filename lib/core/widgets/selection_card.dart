import 'package:flutter/material.dart';

import '../icons/phosphor_icons.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_shadows.dart';
import '../theme/app_typography.dart';
import 'pressable.dart';

/// Generic selectable card: animated border, tint and a check that pops in.
class CustomSelectionCard extends StatelessWidget {
  const CustomSelectionCard({
    super.key,
    required this.selected,
    required this.onTap,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = AppRadius.brLg,
    this.checkStyle = SelectionCheck.radio,
    this.semanticLabel,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final EdgeInsets padding;
  final BorderRadius radius;
  final SelectionCheck checkStyle;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: checkStyle == SelectionCheck.radio,
      child: Pressable(
        onTap: onTap,
        scale: 0.975,
        semanticLabel: semanticLabel,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          padding: padding,
          decoration: BoxDecoration(
            color: selected ? AppColors.mint : AppColors.white,
            borderRadius: radius,
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.8 : 1.2,
            ),
            boxShadow: selected
                ? AppShadows.focusRing(AppColors.fresh)
                : AppShadows.xs,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              child,
              if (checkStyle != SelectionCheck.none)
                Positioned(
                  top: 0,
                  right: 0,
                  child: SelectionIndicator(
                    selected: selected,
                    style: checkStyle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

enum SelectionCheck { radio, check, none }

class SelectionIndicator extends StatelessWidget {
  const SelectionIndicator({
    super.key,
    required this.selected,
    this.style = SelectionCheck.radio,
    this.size = 22,
  });

  final bool selected;
  final SelectionCheck style;
  final double size;

  @override
  Widget build(BuildContext context) {
    final isRadio = style == SelectionCheck.radio;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: selected ? AppColors.primary : AppColors.white,
        shape: isRadio ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isRadio ? null : BorderRadius.circular(size * 0.3),
        border: Border.all(
          color: selected ? AppColors.primary : AppColors.borderStrong,
          width: 1.6,
        ),
      ),
      child: AnimatedScale(
        scale: selected ? 1 : 0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutBack,
        child: Icon(
          PhosphorIconsBold.check,
          size: size * 0.6,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Settings-style row with an icon, title/subtitle and trailing widget.
class SettingsTile extends StatelessWidget {
  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.showChevron = true,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final fg = destructive ? AppColors.error : AppColors.forest;
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      semanticLabel: title,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: destructive ? AppColors.errorSurface : AppColors.mint,
                borderRadius: AppRadius.brSm,
              ),
              child: Icon(icon, size: 20, color: fg),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.subtitle.copyWith(
                      fontSize: 15,
                      color: destructive
                          ? AppColors.error
                          : AppColors.textPrimary,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 1),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption,
                    ),
                  ],
                ],
              ),
            ),
            if (value != null) ...[
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: Text(
                  value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            if (trailing == null && showChevron && !destructive) ...[
              const SizedBox(width: 6),
              const Icon(
                PhosphorIconsRegular.caretRight,
                size: 16,
                color: AppColors.textTertiary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// White grouped container for settings tiles with inset dividers.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children, this.title});

  final List<Widget> children;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(title!.toUpperCase(), style: AppTypography.overline),
          ),
        Container(
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: AppRadius.brLg,
            border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
            boxShadow: AppShadows.card,
          ),
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                children[i],
                if (i < children.length - 1)
                  const Padding(
                    padding: EdgeInsets.only(left: 70, right: 16),
                    child: Divider(height: 1),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
