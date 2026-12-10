import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Celebratory success mark: rings expand, a check draws itself and
/// small leaves drift outward.
class SuccessArt extends StatefulWidget {
  const SuccessArt({super.key, this.size = 220});

  final double size;

  @override
  State<SuccessArt> createState() => _SuccessArtState();
}

class _SuccessArtState extends State<SuccessArt> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..forward();

  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _intro.dispose();
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: Listenable.merge([_intro, _breath]),
        builder: (context, _) => CustomPaint(
          painter: _SuccessPainter(
            _intro.value,
            Curves.easeInOut.transform(_breath.value),
          ),
        ),
      ),
    );
  }
}

class _SuccessPainter extends CustomPainter {
  _SuccessPainter(this.t, this.breath);

  final double t;
  final double breath;

  double _seg(double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;

    // Rings
    final ringT = Curves.easeOutCubic.transform(_seg(0, 0.6));
    canvas.drawCircle(
      c,
      r * (0.78 + 0.04 * breath) * ringT,
      Paint()..color = AppColors.lightGreen.withValues(alpha: 0.55),
    );
    canvas.drawCircle(
      c,
      r * (0.62 + 0.02 * breath) * ringT,
      Paint()..color = AppColors.lightGreen,
    );

    // Core disc
    final coreT = Curves.elasticOut.transform(_seg(0.15, 0.85));
    canvas.drawCircle(
      c + const Offset(0, 6),
      r * 0.44 * coreT,
      Paint()
        ..color = AppColors.forest.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    final rect = Rect.fromCircle(center: c, radius: r * 0.44);
    canvas.drawCircle(
      c,
      r * 0.44 * coreT,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF22A85A), AppColors.forest],
        ).createShader(rect),
    );

    // Check mark
    final checkT = Curves.easeOutCubic.transform(_seg(0.45, 0.8));
    if (checkT > 0) {
      final path = Path()
        ..moveTo(c.dx - r * 0.18, c.dy + r * 0.01)
        ..lineTo(c.dx - r * 0.04, c.dy + r * 0.14)
        ..lineTo(c.dx + r * 0.2, c.dy - r * 0.13);
      final metric = path.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * checkT),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.075
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white,
      );
    }

    // Floating leaves & dots
    final burst = Curves.easeOutCubic.transform(_seg(0.4, 1));
    const items = 9;
    for (var i = 0; i < items; i++) {
      final angle = -math.pi / 2 + i * (2 * math.pi / items) + 0.2;
      final dist =
          r * (0.55 + 0.3 * burst + (i.isEven ? 0.06 : 0)) + breath * 3;
      final pos = c + Offset(math.cos(angle), math.sin(angle)) * dist;
      final opacity = burst;
      if (i % 3 == 0) {
        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate(angle + math.pi / 4);
        final leaf = Path()
          ..moveTo(0, -9)
          ..quadraticBezierTo(7, 0, 0, 9)
          ..quadraticBezierTo(-7, 0, 0, -9);
        canvas.drawPath(
          leaf,
          Paint()..color = AppColors.fresh.withValues(alpha: opacity),
        );
        canvas.restore();
      } else {
        canvas.drawCircle(
          pos,
          i.isEven ? 4 : 3,
          Paint()
            ..color = (i % 3 == 1 ? AppColors.primary : AppColors.sprout)
                .withValues(alpha: opacity),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SuccessPainter old) => old.t != t || old.breath != breath;
}
