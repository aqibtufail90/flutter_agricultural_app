import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../icons/phosphor_icons.dart';
import '../../layout/responsive.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_shadows.dart';
import '../../theme/app_typography.dart';
import '../app_card.dart';
import '../app_chips.dart';
import '../pressable.dart';

// -----------------------------------------------------------------------------
// List rows
// -----------------------------------------------------------------------------

/// The standard list row: leading badge, title + subtitle, trailing value.
class PremiumListTile extends StatelessWidget {
  const PremiumListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor = AppColors.forest,
    this.iconBackground = AppColors.mint,
    this.leading,
    this.value,
    this.valueColor,
    this.caption,
    this.trailing,
    this.onTap,
    this.chevron,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    this.titleMaxLines = 1,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color iconColor;
  final Color iconBackground;
  final Widget? leading;
  final String? value;
  final Color? valueColor;
  final String? caption;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool? chevron;
  final EdgeInsets padding;
  final int titleMaxLines;

  @override
  Widget build(BuildContext context) {
    final lead =
        leading ??
        (icon != null
            ? IconBadge(
                icon: icon!,
                size: 40,
                color: iconColor,
                background: iconBackground,
                iconSize: 20,
              )
            : null);
    final showChevron =
        chevron ?? (onTap != null && trailing == null && value == null);
    final row = Padding(
      padding: padding,
      child: Row(
        children: [
          if (lead != null) ...[lead, const SizedBox(width: 14)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: titleMaxLines,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.subtitle,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption,
                  ),
                ],
              ],
            ),
          ),
          if (value != null || caption != null) ...[
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: math.max(90, MediaQuery.sizeOf(context).width * 0.32),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (value != null)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        value!,
                        maxLines: 1,
                        style: AppTypography.numberS.copyWith(
                          color: valueColor ?? AppColors.textPrimary,
                        ),
                      ),
                    ),
                  if (caption != null)
                    Text(
                      caption!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.micro,
                    ),
                ],
              ),
            ),
          ],
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          if (showChevron) ...[
            const SizedBox(width: 6),
            const Icon(
              PhosphorIconsRegular.caretRight,
              size: 16,
              color: AppColors.textTertiary,
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      semanticLabel: title,
      child: row,
    );
  }
}

/// White card that stacks rows with inset dividers.
class ListCard extends StatelessWidget {
  const ListCard({super.key, required this.children, this.dividerIndent = 70});

  final List<Widget> children;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    return Container(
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
              Padding(
                padding: EdgeInsets.only(left: dividerIndent, right: 16),
                child: const Divider(height: 1),
              ),
          ],
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Summary & metric blocks
// -----------------------------------------------------------------------------

class HeroMetric {
  const HeroMetric(this.label, this.value, {this.icon});

  final String label;
  final String value;
  final IconData? icon;
}

/// Forest-green summary card that leads a module overview. One per page:
/// it anchors the brand colour without turning every surface green.
class HeroSummaryCard extends StatelessWidget {
  const HeroSummaryCard({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.badge,
    this.icon,
    this.metrics = const [],
    this.onTap,
    this.footer,
  });

  final String label;
  final String value;
  final String? caption;
  final Widget? badge;
  final IconData? icon;
  final List<HeroMetric> metrics;
  final VoidCallback? onTap;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: AppRadius.brXl,
        boxShadow: AppShadows.elevated,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _ContourPainter())),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (icon != null) ...[
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: AppRadius.brXs,
                        ),
                        child: Icon(icon, size: 16, color: AppColors.sprout),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label.copyWith(
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                    ),
                    ?badge,
                  ],
                ),
                const SizedBox(height: 14),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: AppTypography.numberXL.copyWith(color: Colors.white),
                  ),
                ),
                if (caption != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    caption!,
                    style: AppTypography.caption.copyWith(
                      color: Colors.white.withValues(alpha: 0.72),
                    ),
                  ),
                ],
                if (metrics.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.09),
                      borderRadius: AppRadius.brMd,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    child: Row(
                      children: [
                        for (var i = 0; i < metrics.length; i++) ...[
                          if (i > 0)
                            Container(
                              width: 1,
                              height: 28,
                              color: Colors.white.withValues(alpha: 0.14),
                            ),
                          Expanded(
                            child: Column(
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    metrics[i].value,
                                    style: AppTypography.numberS.copyWith(
                                      color: Colors.white,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  metrics[i].label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.micro.copyWith(
                                    color: Colors.white.withValues(alpha: 0.68),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                if (footer != null) ...[const SizedBox(height: 14), footer!],
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return Pressable(onTap: onTap, scale: 0.985, child: card);
  }
}

/// Faint topographic contour lines — a quiet nod to fields and land.
class _ContourPainter extends CustomPainter {
  const _ContourPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.06);
    final c = Offset(size.width * 1.02, -size.height * 0.1);
    for (var r = 60.0; r < size.width * 1.2; r += 26) {
      canvas.drawOval(
        Rect.fromCenter(center: c, width: r * 2.2, height: r * 1.6),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Positive/negative change pill (e.g. "+12.4%").
class TrendBadge extends StatelessWidget {
  const TrendBadge({
    super.key,
    required this.label,
    this.up = true,
    this.onDark = false,
    this.goodWhenUp = true,
  });

  final String label;
  final bool up;
  final bool onDark;

  /// For costs, going up is bad: set false to flip the colour.
  final bool goodWhenUp;

  @override
  Widget build(BuildContext context) {
    final good = up == goodWhenUp;
    final fg = onDark
        ? (good ? AppColors.sprout : const Color(0xFFFFB4B4))
        : (good ? AppColors.forest : AppColors.error);
    final bg = onDark
        ? Colors.white.withValues(alpha: 0.14)
        : (good ? AppColors.lightGreen : AppColors.errorSurface);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: AppRadius.brPill),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            up
                ? PhosphorIconsBold.arrowUpRight
                : PhosphorIconsBold.arrowDownRight,
            size: 12,
            color: fg,
          ),
          const SizedBox(width: 3),
          Text(label, style: AppTypography.micro.copyWith(color: fg)),
        ],
      ),
    );
  }
}

/// Compact metric used in grids: icon, value, label.
class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.trend,
    this.trendUp = true,
    this.goodWhenUp = true,
    this.tone = ChipTone.positive,
    this.onTap,
  });

  final IconData icon;
  final String value;
  final String label;
  final String? trend;
  final bool trendUp;
  final bool goodWhenUp;
  final ChipTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (tone) {
      ChipTone.warning => (AppColors.warningText, AppColors.warningSurface),
      ChipTone.danger => (AppColors.error, AppColors.errorSurface),
      ChipTone.info => (AppColors.water, AppColors.waterSurface),
      _ => (AppColors.forest, AppColors.mint),
    };
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(icon: icon, size: 34, color: fg, background: bg),
              const Spacer(),
              if (trend != null)
                TrendBadge(label: trend!, up: trendUp, goodWhenUp: goodWhenUp),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: AppTypography.numberM),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption,
          ),
        ],
      ),
    );
  }
}

/// Grid of small metrics that adapts its column count to the width.
class MetricGrid extends StatelessWidget {
  const MetricGrid({
    super.key,
    required this.children,
    this.minItemWidth = 148,
  });

  final List<Widget> children;
  final double minItemWidth;

  @override
  Widget build(BuildContext context) => ResponsiveGrid(
    // Three tiles read better as one row than as two plus an orphan.
    minItemWidth: children.length == 3 ? 96 : minItemWidth,
    minColumns: 2,
    maxColumns: 4,
    children: children,
  );
}

// -----------------------------------------------------------------------------
// Module navigation
// -----------------------------------------------------------------------------

/// Tile used in module hubs ("Inventory", "Workforce"…).
class ModuleTile extends StatelessWidget {
  const ModuleTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(icon: icon, size: 38, iconSize: 19),
              const Spacer(),
              if (badge != null)
                StatusChip(label: badge!, tone: ChipTone.warning, dense: true)
              else
                const Icon(
                  PhosphorIconsRegular.arrowUpRight,
                  size: 16,
                  color: AppColors.textTertiary,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.subtitle,
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption,
            ),
          ],
        ],
      ),
    );
  }
}

/// Round icon + label shortcut used in shortcut rows.
class ShortcutButton extends StatelessWidget {
  const ShortcutButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.93,
      semanticLabel: label,
      excludeSemantics: true,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: AppRadius.brLg,
              border: Border.all(
                color: AppColors.border.withValues(alpha: 0.8),
              ),
              boxShadow: AppShadows.card,
            ),
            child: Icon(icon, size: 22, color: AppColors.forest),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.micro.copyWith(
              color: AppColors.textPrimary,
              fontSize: 11.5,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

/// Evenly spaced row of shortcuts that wraps on narrow screens.
class ShortcutRow extends StatelessWidget {
  const ShortcutRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ResponsiveGrid(
      minItemWidth: 70,
      spacing: 8,
      runSpacing: 16,
      minColumns: 4,
      maxColumns: children.length < 4 ? 4 : children.length,
      children: children,
    );
  }
}

// -----------------------------------------------------------------------------
// Detail blocks
// -----------------------------------------------------------------------------

class InfoItem {
  const InfoItem(this.label, this.value, {this.icon});

  final String label;
  final String value;
  final IconData? icon;
}

/// Key facts laid out in a responsive two/three-column grid inside a card.
class InfoGrid extends StatelessWidget {
  const InfoGrid({super.key, required this.items, this.minItemWidth = 130});

  final List<InfoItem> items;
  final double minItemWidth;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: ResponsiveGrid(
        minItemWidth: minItemWidth,
        minColumns: 2,
        maxColumns: 3,
        spacing: 14,
        runSpacing: 16,
        children: [
          for (final it in items)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (it.icon != null) ...[
                  Icon(it.icon, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(it.label, style: AppTypography.micro),
                      const SizedBox(height: 2),
                      Text(
                        it.value,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.subtitle.copyWith(fontSize: 13.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

enum BannerTone { info, positive, warning, danger }

/// Highlighted note: advice, alerts, tips.
class InsightBanner extends StatelessWidget {
  const InsightBanner({
    super.key,
    required this.title,
    required this.message,
    this.tone = BannerTone.positive,
    this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final BannerTone tone;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final (fg, bg, border, defIcon) = switch (tone) {
      BannerTone.info => (
        AppColors.water,
        AppColors.waterSurface,
        const Color(0xFFD3E5F6),
        PhosphorIconsFill.info,
      ),
      BannerTone.positive => (
        AppColors.forest,
        AppColors.mint,
        AppColors.lightGreen,
        PhosphorIconsFill.lightbulb,
      ),
      BannerTone.warning => (
        AppColors.warningText,
        AppColors.warningSurface,
        const Color(0xFFF6E2BF),
        PhosphorIconsFill.warning,
      ),
      BannerTone.danger => (
        AppColors.error,
        AppColors.errorSurface,
        const Color(0xFFF6D0D0),
        PhosphorIconsFill.warningCircle,
      ),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.brLg,
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? defIcon, size: 20, color: fg),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.subtitle.copyWith(color: fg)),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.textPrimary.withValues(alpha: 0.75),
                  ),
                ),
                if (actionLabel != null) ...[
                  const SizedBox(height: 8),
                  Pressable(
                    onTap: onAction,
                    haptic: false,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          actionLabel!,
                          style: AppTypography.label.copyWith(color: fg),
                        ),
                        const SizedBox(width: 4),
                        Icon(PhosphorIconsBold.arrowRight, size: 13, color: fg),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Circular progress with a centred label.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 64,
    this.stroke = 7,
    this.color = AppColors.primary,
    this.track = AppColors.lightGreen,
    this.label,
    this.labelStyle,
  });

  final double value;
  final double size;
  final double stroke;
  final Color color;
  final Color track;
  final String? label;
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0, 1)),
      duration: AppMotion.chart,
      curve: AppMotion.standard,
      builder: (context, v, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(v, stroke, color, track),
          child: Center(
            child: Text(
              label ?? '${(value * 100).round()}%',
              style:
                  labelStyle ??
                  AppTypography.numberS.copyWith(fontSize: size * 0.22),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.stroke, this.color, this.track);

  final double v;
  final double stroke;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(r, 0, math.pi * 2, false, base);
    canvas.drawArc(
      r,
      -math.pi / 2,
      math.pi * 2 * v,
      false,
      base
        ..color = color
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.v != v || old.color != color;
}

// -----------------------------------------------------------------------------
// Timeline
// -----------------------------------------------------------------------------

enum TimelineState { done, current, upcoming }

/// One entry in a vertical timeline.
class TimelineTile extends StatelessWidget {
  const TimelineTile({
    super.key,
    required this.title,
    this.subtitle,
    this.meta,
    this.state = TimelineState.done,
    this.icon,
    this.isFirst = false,
    this.isLast = false,
    this.onTap,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final String? meta;
  final TimelineState state;
  final IconData? icon;
  final bool isFirst;
  final bool isLast;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final (dotBg, dotFg, line) = switch (state) {
      TimelineState.done => (AppColors.forest, Colors.white, AppColors.primary),
      TimelineState.current => (
        AppColors.lightGreen,
        AppColors.forest,
        AppColors.border,
      ),
      TimelineState.upcoming => (
        AppColors.surfaceMuted,
        AppColors.textTertiary,
        AppColors.border,
      ),
    };
    final content = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 36,
            child: Column(
              children: [
                Container(
                  width: 2,
                  height: 6,
                  color: isFirst ? Colors.transparent : line,
                ),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: dotBg,
                    shape: BoxShape.circle,
                    border: state == TimelineState.current
                        ? Border.all(color: AppColors.primary, width: 2)
                        : null,
                  ),
                  child: Icon(
                    icon ??
                        (state == TimelineState.done
                            ? PhosphorIconsBold.check
                            : PhosphorIconsRegular.circle),
                    size: 14,
                    color: dotFg,
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: isLast ? Colors.transparent : line,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 8, bottom: isLast ? 4 : 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AppTypography.subtitle.copyWith(
                            color: state == TimelineState.upcoming
                                ? AppColors.textSecondary
                                : AppColors.textPrimary,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(subtitle!, style: AppTypography.caption),
                        ],
                      ],
                    ),
                  ),
                  if (meta != null) ...[
                    const SizedBox(width: 8),
                    Text(meta!, style: AppTypography.micro),
                  ],
                  ?trailing,
                ],
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return Pressable(onTap: onTap, scale: 0.99, child: content);
  }
}

// -----------------------------------------------------------------------------
// Search & filters
// -----------------------------------------------------------------------------

/// Rounded search input with a clear button.
class PremiumSearchField extends StatefulWidget {
  const PremiumSearchField({
    super.key,
    required this.onChanged,
    this.hint = 'Search',
    this.trailing,
  });

  final ValueChanged<String> onChanged;
  final String hint;
  final Widget? trailing;

  @override
  State<PremiumSearchField> createState() => _PremiumSearchFieldState();
}

class _PremiumSearchFieldState extends State<PremiumSearchField> {
  final _c = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focus.hasFocus;
    return Row(
      children: [
        Expanded(
          child: AnimatedContainer(
            duration: AppMotion.fast,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: AppRadius.brMd,
              border: Border.all(
                color: focused ? AppColors.primary : AppColors.border,
                width: focused ? 1.5 : 1,
              ),
              boxShadow: focused
                  ? AppShadows.focusRing(AppColors.primary)
                  : AppShadows.xs,
            ),
            child: Row(
              children: [
                const SizedBox(width: 14),
                Icon(
                  PhosphorIconsRegular.magnifyingGlass,
                  size: 19,
                  color: focused ? AppColors.forest : AppColors.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _c,
                    focusNode: _focus,
                    textInputAction: TextInputAction.search,
                    style: AppTypography.body,
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: widget.hint,
                      hintStyle: AppTypography.bodyMuted.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                    onChanged: (v) {
                      setState(() {});
                      widget.onChanged(v);
                    },
                  ),
                ),
                if (_c.text.isNotEmpty)
                  Pressable(
                    onTap: () {
                      _c.clear();
                      setState(() {});
                      widget.onChanged('');
                    },
                    semanticLabel: 'Clear search',
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: Icon(
                        PhosphorIconsFill.xCircle,
                        size: 18,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  )
                else
                  const SizedBox(width: 12),
              ],
            ),
          ),
        ),
        if (widget.trailing != null) ...[
          const SizedBox(width: 10),
          widget.trailing!,
        ],
      ],
    );
  }
}

/// Horizontally scrolling single-select filter chips.
class FilterBar extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.icons,
    this.fullWidth = false,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final List<IconData>? icons;

  /// Set when the bar spans the whole screen width (e.g. [PremiumPage]
  /// filters): chips then start at the page gutter but scroll edge-to-edge.
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final side = fullWidth ? Responsive.sidePadding(context) : 0.0;
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: side),
        clipBehavior: Clip.none,
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) => ChoicePill(
          label: labels[i],
          icon: icons?[i],
          selected: i == index,
          onTap: () => onChanged(i),
        ),
      ),
    );
  }
}

/// Small label/value pair used inside cards.
class MiniStat extends StatelessWidget {
  const MiniStat({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.background = AppColors.background,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.brMd,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(height: 8),
          ],
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: AppTypography.numberS),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.micro,
          ),
        ],
      ),
    );
  }
}

/// Fades and lifts its child in once; [index] staggers lists.
class EntranceFade extends StatelessWidget {
  const EntranceFade({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 320 + math.min(index, 8) * 50),
      curve: AppMotion.standard,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
