import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_typography.dart';
import '../pressable.dart';

class BarGroup {
  const BarGroup(this.label, this.values);

  final String label;
  final List<double> values;
}

/// Vertical grouped bars (e.g. revenue vs expenses per month). Bars grow
/// in on first build; tapping a group highlights it and shows its values.
class GroupedBarChart extends StatefulWidget {
  const GroupedBarChart({
    super.key,
    required this.groups,
    required this.colors,
    this.height = 180,
    this.valueFormatter,
    this.seriesNames,
    this.initialSelection,
  });

  final List<BarGroup> groups;
  final List<Color> colors;
  final double height;
  final String Function(double)? valueFormatter;
  final List<String>? seriesNames;
  final int? initialSelection;

  @override
  State<GroupedBarChart> createState() => _GroupedBarChartState();
}

class _GroupedBarChartState extends State<GroupedBarChart> {
  late int? _sel = widget.initialSelection;

  @override
  Widget build(BuildContext context) {
    final maxV = widget.groups
        .expand((g) => g.values)
        .fold<double>(0, (a, b) => math.max(a, b));
    final fmt = widget.valueFormatter ?? (v) => v.toStringAsFixed(0);
    final sel = _sel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSwitcher(
          duration: AppMotion.fast,
          child: SizedBox(
            key: ValueKey(sel),
            height: 20,
            child: sel == null
                ? const SizedBox()
                : Row(
                    children: [
                      Text(
                        widget.groups[sel].label,
                        style: AppTypography.label,
                      ),
                      const SizedBox(width: 10),
                      for (var s = 0; s < widget.groups[sel].values.length; s++)
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color:
                                        widget.colors[s % widget.colors.length],
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    fmt(widget.groups[sel].values[s]),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.numberS.copyWith(
                                      fontSize: 12,
                                    ),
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
        const SizedBox(height: 8),
        SizedBox(
          height: widget.height,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: AppMotion.chart,
            curve: AppMotion.emphasized,
            builder: (context, t, _) => Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var g = 0; g < widget.groups.length; g++)
                  Expanded(
                    child: Pressable(
                      onTap: () => setState(() => _sel = _sel == g ? null : g),
                      haptic: false,
                      scale: 0.96,
                      semanticLabel: widget.groups[g].label,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                for (
                                  var s = 0;
                                  s < widget.groups[g].values.length;
                                  s++
                                ) ...[
                                  if (s > 0) const SizedBox(width: 3),
                                  Flexible(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 14,
                                      ),
                                      child: FractionallySizedBox(
                                        heightFactor: maxV == 0
                                            ? 0
                                            : (widget.groups[g].values[s] /
                                                      maxV *
                                                      t)
                                                  .clamp(0.015, 1.0),
                                        child: AnimatedContainer(
                                          duration: AppMotion.fast,
                                          decoration: BoxDecoration(
                                            color: widget
                                                .colors[s %
                                                    widget.colors.length]
                                                .withValues(
                                                  alpha: sel == null || sel == g
                                                      ? 1
                                                      : 0.35,
                                                ),
                                            borderRadius:
                                                const BorderRadius.vertical(
                                                  top: Radius.circular(5),
                                                  bottom: Radius.circular(2),
                                                ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.groups[g].label,
                            maxLines: 1,
                            overflow: TextOverflow.clip,
                            style: AppTypography.micro.copyWith(
                              color: sel == g
                                  ? AppColors.forest
                                  : AppColors.textSecondary,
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
        if (widget.seriesNames != null) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              for (var s = 0; s < widget.seriesNames!.length; s++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: widget.colors[s % widget.colors.length],
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(widget.seriesNames![s], style: AppTypography.caption),
                  ],
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Minimal trend line, optionally filled.
class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.values,
    this.color = AppColors.primary,
    this.height = 40,
    this.width,
    this.filled = true,
    this.strokeWidth = 2,
  });

  final List<double> values;
  final Color color;
  final double height;
  final double? width;
  final bool filled;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppMotion.chart,
      curve: AppMotion.standard,
      builder: (context, t, _) => SizedBox(
        height: height,
        width: width ?? double.infinity,
        child: CustomPaint(
          painter: _SparkPainter(values, color, filled, strokeWidth, t),
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color, this.filled, this.stroke, this.t);

  final List<double> values;
  final Color color;
  final bool filled;
  final double stroke;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final range = (maxV - minV) == 0 ? 1 : (maxV - minV);
    final pts = <Offset>[
      for (var i = 0; i < values.length; i++)
        Offset(
          size.width * i / (values.length - 1),
          stroke +
              (size.height - stroke * 2) * (1 - (values[i] - minV) / range),
        ),
    ];
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final p0 = pts[i - 1];
      final p1 = pts[i];
      final mx = (p0.dx + p1.dx) / 2;
      path.cubicTo(mx, p0.dy, mx, p1.dy, p1.dx, p1.dy);
    }
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * t, size.height));
    if (filled) {
      final area = Path.from(path)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    canvas.restore();
    if (t > 0.98) {
      canvas.drawCircle(pts.last, stroke + 1.5, Paint()..color = Colors.white);
      canvas.drawCircle(pts.last, stroke + 0.2, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) =>
      old.t != t || old.values != values || old.color != color;
}

class BarItem {
  const BarItem(this.label, this.value, {this.color, this.trailing, this.icon});

  final String label;
  final double value;
  final Color? color;
  final String? trailing;
  final IconData? icon;
}

/// Horizontal bars for distributions and rankings.
class DistributionBars extends StatelessWidget {
  const DistributionBars({
    super.key,
    required this.items,
    this.valueFormatter,
    this.maxValue,
    this.onTap,
  });

  final List<BarItem> items;
  final String Function(double)? valueFormatter;
  final double? maxValue;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final maxV =
        maxValue ?? items.fold<double>(0, (a, b) => math.max(a, b.value));
    final fmt = valueFormatter ?? (v) => v.toStringAsFixed(0);
    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          Pressable(
            onTap: onTap == null ? null : () => onTap!(i),
            scale: 0.99,
            haptic: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (items[i].icon != null) ...[
                      Icon(
                        items[i].icon,
                        size: 16,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        items[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      items[i].trailing ?? fmt(items[i].value),
                      style: AppTypography.numberS.copyWith(fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                LayoutBuilder(
                  builder: (context, c) => Stack(
                    children: [
                      Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceMuted,
                          borderRadius: AppRadius.brPill,
                        ),
                      ),
                      TweenAnimationBuilder<double>(
                        tween: Tween(
                          begin: 0,
                          end: maxV == 0 ? 0 : items[i].value / maxV,
                        ),
                        duration:
                            AppMotion.chart + Duration(milliseconds: i * 60),
                        curve: AppMotion.emphasized,
                        builder: (context, v, _) => Container(
                          height: 8,
                          width: c.maxWidth * v.clamp(0.0, 1.0),
                          decoration: BoxDecoration(
                            color:
                                items[i].color ??
                                AppColors.chartRamp[i %
                                    AppColors.chartRamp.length],
                            borderRadius: AppRadius.brPill,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
