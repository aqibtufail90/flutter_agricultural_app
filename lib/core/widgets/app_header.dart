import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../icons/phosphor_icons.dart';
import '../theme/app_typography.dart';
import 'app_buttons.dart';

/// Top bar for pushed screens: round back button, optional title and actions.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    this.title,
    this.actions = const [],
    this.onBack,
    this.showBack = true,
    this.center = true,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 8),
  });

  final String? title;
  final List<Widget> actions;
  final VoidCallback? onBack;
  final bool showBack;
  final bool center;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final back = showBack
        ? CircleIconButton(
            icon: PhosphorIconsBold.arrowLeft,
            tooltip: 'Back',
            onPressed: onBack ?? () => context.canPop() ? context.pop() : null,
          )
        : const SizedBox(width: 44, height: 44);

    return Padding(
      padding: padding,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            back,
            Expanded(
              child: title == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        title!,
                        textAlign: center ? TextAlign.center : TextAlign.start,
                        style: AppTypography.title.copyWith(fontSize: 17),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
            ),
            if (actions.isEmpty && center) const SizedBox(width: 44),
            ...actions,
          ],
        ),
      ),
    );
  }
}

/// Section title with an optional trailing action ("See all").
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.trailing,
    this.padding = EdgeInsets.zero,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.h3),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: AppTypography.caption),
                ],
              ],
            ),
          ),
          ?trailing,
          if (actionLabel != null)
            TextAction(
              label: actionLabel!,
              onPressed: onAction,
              icon: PhosphorIconsBold.caretRight,
            ),
        ],
      ),
    );
  }
}
