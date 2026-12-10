import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// The GrowLedger symbol: three ascending ledger bars (financial growth)
/// rising from curved field furrows (land), with a two-leaf sprout growing
/// out of the tallest bar (crops). Painted, so it is crisp at any size.
///
/// [progress] (0–1) drives the build-in animation on the splash screen:
/// furrows draw first, bars rise, then the sprout unfurls.
class GrowLedgerMark extends StatelessWidget {
  const GrowLedgerMark({
    super.key,
    this.size = 56,
    this.progress = 1,
    this.inverted = false,
  });

  final double size;
  final double progress;

  /// White badge with green symbol, for use on dark/green backgrounds.
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _MarkPainter(progress, inverted)),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.t, this.inverted);

  final double t;
  final bool inverted;

  double _seg(double start, double end) =>
      ((t - start) / (end - start)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 100;
    canvas.save();
    canvas.scale(u);

    final badge = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 100, 100),
      const Radius.circular(28),
    );
    if (inverted) {
      canvas.drawRRect(badge, Paint()..color = Colors.white);
    } else {
      canvas.drawRRect(
        badge,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E7A43), Color(0xFF14532D), Color(0xFF0F3F22)],
            stops: [0, 0.6, 1],
          ).createShader(const Rect.fromLTWH(0, 0, 100, 100)),
      );
      // subtle top sheen
      canvas.drawRRect(
        badge,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [
              Colors.white.withValues(alpha: 0.10),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(const Rect.fromLTWH(0, 0, 100, 100)),
      );
    }
    canvas.clipRRect(badge);

    final ink = inverted ? AppColors.forest : Colors.white;
    final accent = inverted ? AppColors.primary : AppColors.fresh;

    // Field furrows
    final furrowT = _seg(0, 0.35);
    final furrow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4.2;
    final furrows = [
      (
        Path()
          ..moveTo(12, 84)
          ..quadraticBezierTo(50, 68, 88, 84),
        0.42,
      ),
      (
        Path()
          ..moveTo(12, 95)
          ..quadraticBezierTo(50, 79, 88, 95),
        0.24,
      ),
    ];
    for (final (path, alpha) in furrows) {
      for (final metric in path.computeMetrics()) {
        canvas.drawPath(
          metric.extractPath(0, metric.length * furrowT),
          furrow..color = ink.withValues(alpha: alpha),
        );
      }
    }

    // Ledger bars rising from the field
    final bars = [
      (const Offset(30, 73), 15.0, 0.55, 0.15),
      (const Offset(46, 70), 25.0, 0.75, 0.25),
      (const Offset(62, 70), 37.0, 1.0, 0.35),
    ];
    for (final (base, height, alpha, delay) in bars) {
      final k = Curves.easeOutBack.transform(_seg(delay, delay + 0.35));
      final h = height * k;
      if (h <= 0.5) continue;
      final rect = RRect.fromLTRBR(
        base.dx - 5.5,
        base.dy - h,
        base.dx + 5.5,
        base.dy,
        const Radius.circular(5.5),
      );
      canvas.drawRRect(rect, Paint()..color = ink.withValues(alpha: alpha));
    }

    // Sprout from the tallest bar
    final leafT = Curves.easeOutCubic.transform(_seg(0.62, 1));
    if (leafT > 0) {
      const origin = Offset(62, 33);
      canvas.save();
      canvas.translate(origin.dx, origin.dy);
      canvas.scale(leafT);
      final big = Path()
        ..moveTo(0, 0)
        ..cubicTo(-1, -12, 7, -19, 20, -20)
        ..cubicTo(20, -8, 12, -1, 0, 0)
        ..close();
      final small = Path()
        ..moveTo(0, 0)
        ..cubicTo(-7, -3, -12, -9, -12, -15)
        ..cubicTo(-4, -14, 0, -8, 0, 0)
        ..close();
      canvas.drawPath(
        small,
        Paint()..color = inverted ? AppColors.sprout : const Color(0xFF86EFAC),
      );
      canvas.drawPath(big, Paint()..color = accent);
      // leaf vein
      canvas.drawPath(
        Path()
          ..moveTo(1, -1)
          ..quadraticBezierTo(8, -9, 17, -17),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round
          ..color = (inverted ? Colors.white : AppColors.forest).withValues(
            alpha: 0.35,
          ),
      );
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.t != t || old.inverted != inverted;
}

/// Mark + "GrowLedger" wordmark.
class GrowLedgerLogo extends StatelessWidget {
  const GrowLedgerLogo({
    super.key,
    this.markSize = 40,
    this.fontSize = 22,
    this.light = false,
    this.vertical = false,
  });

  final double markSize;
  final double fontSize;
  final bool light;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final word = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'Grow',
            style: TextStyle(color: light ? Colors.white : AppColors.forest),
          ),
          TextSpan(
            text: 'Ledger',
            style: TextStyle(
              color: light ? AppColors.sprout : AppColors.primary,
            ),
          ),
        ],
      ),
      style: AppTypography.h1.copyWith(
        fontSize: fontSize,
        letterSpacing: -fontSize * 0.035,
      ),
    );
    final mark = GrowLedgerMark(size: markSize, inverted: light);
    return Semantics(
      label: 'GrowLedger',
      child: vertical
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                mark,
                SizedBox(height: markSize * 0.3),
                word,
              ],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                mark,
                SizedBox(width: markSize * 0.25),
                word,
              ],
            ),
    );
  }
}
