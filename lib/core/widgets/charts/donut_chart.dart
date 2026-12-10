import 'dart:math' as math;

import 'package:flutter/material.dart';

class DonutSegment {
  const DonutSegment(this.value, this.color);

  final double value;
  final Color color;
}

/// Animated donut with rounded, gapped segments. [highlight] lifts one
/// segment so a legend tap can point at it.
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.segments,
    this.size = 168,
    this.thickness = 22,
    this.center,
    this.highlight,
  });

  final List<DonutSegment> segments;
  final double size;
  final double thickness;
  final Widget? center;
  final int? highlight;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1200),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => CustomPaint(
          painter: _DonutPainter(segments, thickness, t, highlight),
          child: child,
        ),
        child: Center(child: center),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.segments, this.thickness, this.t, this.highlight);

  final List<DonutSegment> segments;
  final double thickness;
  final double t;
  final int? highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final total = segments.fold<double>(0, (a, s) => a + s.value);
    if (total <= 0) return;
    final c = size.center(Offset.zero);
    final r = (size.shortestSide - thickness) / 2 - 3;

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness
        ..color = const Color(0xFFF0F5F1),
    );

    const gap = 0.045;
    var start = -math.pi / 2;
    final sweepTotal = 2 * math.pi * t;
    for (var i = 0; i < segments.length; i++) {
      final s = segments[i];
      final sweep = s.value / total * 2 * math.pi;
      final visibleEnd = math.min(start + sweep, -math.pi / 2 + sweepTotal);
      final drawSweep = visibleEnd - start - gap;
      if (drawSweep > 0) {
        final isHi = highlight == i;
        final dim = highlight != null && !isHi;
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r),
          start + gap / 2,
          drawSweep,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = isHi ? thickness + 6 : thickness
            ..strokeCap = StrokeCap.butt
            ..color = dim ? s.color.withValues(alpha: 0.35) : s.color,
        );
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.t != t || old.highlight != highlight || old.segments != segments;
}
