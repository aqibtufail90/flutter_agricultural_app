import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_progress.dart';

const int kSetupSteps = 5;

/// Shared frame for every setup step: back button, step progress,
/// headline, scrollable content and a pinned primary action.
class SetupScaffold extends StatelessWidget {
  const SetupScaffold({
    super.key,
    required this.step,
    required this.title,
    required this.subtitle,
    required this.children,
    required this.ctaLabel,
    required this.onCta,
    this.secondaryLabel,
    this.onSecondary,
    this.ctaIcon = PhosphorIconsBold.arrowRight,
    this.ctaLoading = false,
  });

  final int step;
  final String title;
  final String subtitle;
  final List<Widget> children;
  final String ctaLabel;
  final VoidCallback? onCta;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final IconData? ctaIcon;

  /// Shows progress on the main button (e.g. while saving).
  final bool ctaLoading;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Row(
                children: [
                  CircleIconButton(
                    icon: PhosphorIconsBold.arrowLeft,
                    tooltip: 'Back',
                    onPressed: () => context.canPop() ? context.pop() : null,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Step $step of $kSetupSteps',
                          style: AppTypography.micro,
                        ),
                        const SizedBox(height: 6),
                        StepProgress(step: step, total: kSetupSteps),
                      ],
                    ),
                  ),
                  if (secondaryLabel != null) ...[
                    const SizedBox(width: 12),
                    TextAction(
                      label: secondaryLabel!,
                      onPressed: onSecondary,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  24,
                  AppSpacing.gutter,
                  24,
                ),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(title, style: AppTypography.h1),
                    const SizedBox(height: 8),
                    Text(subtitle, style: AppTypography.bodyMuted),
                    const SizedBox(height: 26),
                    ...children,
                  ],
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: AppColors.background,
                border: Border(
                  top: BorderSide(
                    color: AppColors.border.withValues(alpha: 0.6),
                  ),
                ),
              ),
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                12 + MediaQuery.viewPaddingOf(context).bottom,
              ),
              child: PrimaryButton(
                label: ctaLabel,
                onPressed: onCta,
                loading: ctaLoading,
                trailingIcon: ctaIcon,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lays children out in rows of two with equal heights per row.
class TwoColumnGrid extends StatelessWidget {
  const TwoColumnGrid({super.key, required this.children, this.spacing = 12});

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 2) {
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children[i]),
              SizedBox(width: spacing),
              Expanded(
                child: i + 1 < children.length
                    ? children[i + 1]
                    : const SizedBox(),
              ),
            ],
          ),
        ),
      );
      if (i + 2 < children.length) rows.add(SizedBox(height: spacing));
    }
    return Column(children: rows);
  }
}

/// Field-group label used inside setup steps.
class SetupLabel extends StatelessWidget {
  const SetupLabel(this.text, {super.key, this.hint});

  final String text;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Text(text, style: AppTypography.title),
          if (hint != null) ...[
            const SizedBox(width: 8),
            Text(hint!, style: AppTypography.caption),
          ],
        ],
      ),
    );
  }
}
