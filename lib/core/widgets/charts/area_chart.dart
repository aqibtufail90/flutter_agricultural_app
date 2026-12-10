import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../utils/formatters.dart';

class ChartSeries {
  const ChartSeries({
    required this.name,
    required this.values,
    required this.color,
    this.filled = false,
    this.dashed = false,
  });

  final String name;
  final List<num> values;
  final Color color;
  final bool filled;
  final bool dashed;
}

/// Smooth multi-series line/area chart with an animated left-to-right
/// reveal and a tap/drag inspector showing values for a month.
class AreaChart extends StatefulWidget {
  const AreaChart({
    super.key,
    required this.series,
    required this.labels,
    this.height = 180,
    this.showGrid = true,
    this.valueFormatter,
    this.initialSelection,
    this.fitRange = false,
  });

  final List<ChartSeries> series;
  final List<String> labels;
  final double height;
  final bool showGrid;
  final String Function(num v)? valueFormatter;
  final int? initialSelection;

  /// Scale the y-axis to the data's own range instead of starting at zero.
  /// Use for prices and other values that move within a narrow band.
  final bool fitRange;

  @override
  State<AreaChart> createState() => _AreaChartState();
}

class _AreaChartState extends State<AreaChart> {
  int? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialSelection;
  }

  void _select(Offset local, double width) {
    final n = widget.labels.length;
    if (n < 2) return;
    final usable = width - _AreaPainter.leftPad - _AreaPainter.rightPad;
    final x = (local.dx - _AreaPainter.leftPad).clamp(0, usable);
    final i = (x / usable * (n - 1)).round();
    if (i != _selected) setState(() => _selected = i);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _select(d.localPosition, c.maxWidth),
          onHorizontalDragUpdate: (d) => _select(d.localPosition, c.maxWidth),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1300),
            curve: Curves.easeOutCubic,
            builder: (context, t, _) => SizedBox(
              height: widget.height,
              width: double.infinity,
              child: CustomPaint(
                painter: _AreaPainter(
                  series: widget.series,
                  labels: widget.labels,
                  progress: t,
                  selected: _selected,
                  showGrid: widget.showGrid,
                  fitRange: widget.fitRange,
                  format: widget.valueFormatter ?? Fmt.compact,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AreaPainter extends CustomPainter {
  _AreaPainter({
    required this.series,
    required this.labels,
    required this.progress,
    required this.selected,
    required this.showGrid,
    required this.format,
    this.fitRange = false,
  });

  static const double leftPad = 42;
  static const double rightPad = 8;
  static const double bottomPad = 26;
  static const double topPad = 12;

  final List<ChartSeries> series;
  final List<String> labels;
  final double progress;
  final int? selected;
  final bool showGrid;
  final String Function(num v) format;
  final bool fitRange;

  @override
  void paint(Canvas canvas, Size size) {
    final n = labels.length;
    if (n < 2 || series.isEmpty) return;
    final maxV = series
        .expand((s) => s.values)
        .fold<num>(0, (a, b) => math.max(a, b));
    final minV = series
        .expand((s) => s.values)
        .fold<num>(maxV, (a, b) => math.min(a, b));
    final spread = (maxV - minV).toDouble();
    final pad = spread == 0 ? maxV.abs() * 0.05 + 1 : spread * 0.2;
    final lo = fitRange ? math.max(0.0, minV - pad) : 0.0;
    final niceMax = fitRange ? maxV + pad : _niceCeil(maxV.toDouble());
    final chart = Rect.fromLTRB(
      leftPad,
      topPad,
      size.width - rightPad,
      size.height - bottomPad,
    );

    double xAt(int i) => chart.left + chart.width * i / (n - 1);
    double yAt(num v) =>
        chart.bottom - chart.height * ((v - lo) / (niceMax - lo));

    // Grid + y labels
    if (showGrid) {
      final grid = Paint()
        ..color = AppColors.divider
        ..strokeWidth = 1;
      for (var g = 0; g <= 3; g++) {
        final v = lo + (niceMax - lo) * g / 3;
        final y = yAt(v);
        _dashedLine(
          canvas,
          Offset(chart.left, y),
          Offset(chart.right, y),
          grid,
          4,
          4,
        );
        _text(
          canvas,
          // Axis labels stay short; [format] is for the inspector. Zoomed
          // ranges need full numbers to tell the gridlines apart.
          fitRange ? Fmt.grouped(v.round()) : Fmt.compact(v),
          Offset(0, y - 7),
          AppTypography.micro.copyWith(
            color: AppColors.textTertiary,
            fontWeight: FontWeight.w600,
          ),
          maxWidth: leftPad - 6,
        );
      }
    }

    // X labels
    for (var i = 0; i < n; i++) {
      final isSel = i == selected;
      final style = AppTypography.micro.copyWith(
        color: isSel ? AppColors.forest : AppColors.textTertiary,
        fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
      );
      final tp = _layout(labels[i], style);
      tp.paint(canvas, Offset(xAt(i) - tp.width / 2, chart.bottom + 9));
    }

    // Reveal clip
    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(
        0,
        0,
        chart.left + (chart.width + 6) * progress,
        size.height,
      ),
    );

    for (final s in series) {
      final pts = [
        for (var i = 0; i < n; i++) Offset(xAt(i), yAt(s.values[i])),
      ];
      final line = _smooth(pts);
      if (s.filled) {
        final area = Path.from(line)
          ..lineTo(pts.last.dx, chart.bottom)
          ..lineTo(pts.first.dx, chart.bottom)
          ..close();
        canvas.drawPath(
          area,
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(0, chart.top),
              Offset(0, chart.bottom),
              [s.color.withValues(alpha: 0.22), s.color.withValues(alpha: 0.0)],
            ),
        );
      }
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s.dashed ? 2 : 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = s.color;
      if (s.dashed) {
        for (final m in line.computeMetrics()) {
          var d = 0.0;
          while (d < m.length) {
            canvas.drawPath(
              m.extractPath(d, math.min(d + 6, m.length)),
              stroke,
            );
            d += 11;
          }
        }
      } else {
        canvas.drawPath(line, stroke);
      }
    }
    canvas.restore();

    // Inspector
    if (selected != null && progress > 0.95 && selected! < n) {
      final x = xAt(selected!);
      canvas.drawLine(
        Offset(x, chart.top),
        Offset(x, chart.bottom),
        Paint()
          ..color = AppColors.forest.withValues(alpha: 0.18)
          ..strokeWidth = 1.5,
      );
      for (final s in series) {
        final p = Offset(x, yAt(s.values[selected!]));
        canvas.drawCircle(p, 6.5, Paint()..color = Colors.white);
        canvas.drawCircle(p, 4.2, Paint()..color = s.color);
      }
      // Tooltip
      final lines = [
        for (final s in series) (s.name, format(s.values[selected!]), s.color),
      ];
      final titleTp = _layout(
        labels[selected!],
        AppTypography.micro.copyWith(color: AppColors.textOnDarkMuted),
      );
      final rowTps = [
        for (final l in lines)
          _layout(
            '${l.$1}  ${l.$2}',
            AppTypography.micro.copyWith(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
      ];
      final w =
          [titleTp.width, ...rowTps.map((t) => t.width + 14)].reduce(math.max) +
          20;
      final h =
          12 +
          titleTp.height +
          rowTps.fold<double>(0, (a, t) => a + t.height + 4) +
          8;
      var left = x + 10;
      if (left + w > size.width) left = x - 10 - w;
      final top = chart.top;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, w, h),
          const Radius.circular(10),
        ),
        Paint()..color = AppColors.textPrimary,
      );
      var y = top + 8;
      titleTp.paint(canvas, Offset(left + 10, y));
      y += titleTp.height + 4;
      for (var i = 0; i < rowTps.length; i++) {
        canvas.drawCircle(
          Offset(left + 14, y + rowTps[i].height / 2),
          3.5,
          Paint()
            ..color = lines[i].$3 == AppColors.forest
                ? AppColors.sprout
                : lines[i].$3,
        );
        rowTps[i].paint(canvas, Offset(left + 24, y));
        y += rowTps[i].height + 4;
      }
    }
  }

  Path _smooth(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final a = pts[i], b = pts[i + 1];
      final mx = (a.dx + b.dx) / 2;
      path.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }
    return path;
  }

  double _niceCeil(double v) {
    if (v <= 0) return 1;
    final exp = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
    final f = v / exp;
    final nice = f <= 1.5
        ? 1.5
        : f <= 3
        ? 3
        : f <= 6
        ? 6
        : 10;
    return nice * exp;
  }

  TextPainter _layout(String s, TextStyle style) => TextPainter(
    text: TextSpan(text: s, style: style),
    textDirection: TextDirection.ltr,
  )..layout();

  void _text(
    Canvas canvas,
    String s,
    Offset o,
    TextStyle style, {
    double? maxWidth,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: maxWidth ?? double.infinity);
    tp.paint(canvas, o);
  }

  void _dashedLine(
    Canvas c,
    Offset a,
    Offset b,
    Paint p,
    double dash,
    double gap,
  ) {
    final total = (b - a).distance;
    final dir = (b - a) / total;
    var d = 0.0;
    while (d < total) {
      c.drawLine(a + dir * d, a + dir * math.min(d + dash, total), p);
      d += dash + gap;
    }
  }

  @override
  bool shouldRepaint(_AreaPainter old) =>
      old.progress != progress ||
      old.selected != selected ||
      old.series != series ||
      old.labels != labels;
}

/// Inline legend item: coloured marker + label.
class ChartLegend extends StatelessWidget {
  const ChartLegend({
    super.key,
    required this.color,
    required this.label,
    this.dashed = false,
  });

  final Color color;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        dashed
            ? Row(
                children: [
                  for (var i = 0; i < 2; i++)
                    Container(
                      margin: const EdgeInsets.only(right: 2),
                      width: 5,
                      height: 3,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                ],
              )
            : Container(
                width: 12,
                height: 4,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
        const SizedBox(width: 6),
        Text(label, style: AppTypography.caption),
      ],
    );
  }
}
