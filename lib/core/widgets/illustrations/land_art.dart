import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Isometric farmland block whose number of parcels grows with farm size.
/// [level] 0–3 maps to small, medium, large and commercial farms.
class LandArt extends StatelessWidget {
  const LandArt({super.key, required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(level),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => CustomPaint(
        painter: _LandPainter(level: level, t: t),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _LandPainter extends CustomPainter {
  _LandPainter({required this.level, required this.t});

  final int level;
  final double t;

  static const _tops = [
    Color(0xFFA7DDB2),
    Color(0xFF6CC283),
    Color(0xFFE6D9A8),
    Color(0xFF8ED19E),
    Color(0xFF4FAE6A),
    Color(0xFFC9E8C2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final n = level + 2; // 2..5 parcels per side
    final maxW = size.width * 0.86;
    final depth = size.height * 0.07;
    final tileW = math.min(maxW / n, (size.height - depth - 20) / (n * 0.5));
    final tileH = tileW / 2;
    final totalH = n * tileH + depth;
    final cx = size.width / 2;
    final top = (size.height - totalH) / 2;

    Offset p(double x, double y) =>
        Offset(cx + (x - y) * tileW / 2, top + (x + y) * tileH / 2);

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, top + n * tileH + depth * 0.6),
        width: n * tileW * 0.95,
        height: tileH * 1.1,
      ),
      Paint()
        ..color = const Color(0xFF14532D).withValues(alpha: 0.10)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    final d = Offset(0, depth);
    // Side faces
    canvas.drawPath(
      Path()..addPolygon([
        p(0, n.toDouble()),
        p(n.toDouble(), n.toDouble()),
        p(n.toDouble(), n.toDouble()) + d,
        p(0, n.toDouble()) + d,
      ], true),
      Paint()..color = const Color(0xFF2E7D4B),
    );
    canvas.drawPath(
      Path()..addPolygon([
        p(n.toDouble(), 0),
        p(n.toDouble(), n.toDouble()),
        p(n.toDouble(), n.toDouble()) + d,
        p(n.toDouble(), 0) + d,
      ], true),
      Paint()..color = const Color(0xFF1F6239),
    );
    // Soil stripe on sides
    final soil = Paint()
      ..color = const Color(0xFF8A6A45).withValues(alpha: 0.35);
    canvas.drawPath(
      Path()..addPolygon([
        p(0, n.toDouble()) + d * 0.55,
        p(n.toDouble(), n.toDouble()) + d * 0.55,
        p(n.toDouble(), n.toDouble()) + d,
        p(0, n.toDouble()) + d,
      ], true),
      soil,
    );
    canvas.drawPath(
      Path()..addPolygon([
        p(n.toDouble(), 0) + d * 0.55,
        p(n.toDouble(), n.toDouble()) + d * 0.55,
        p(n.toDouble(), n.toDouble()) + d,
        p(n.toDouble(), 0) + d,
      ], true),
      soil,
    );

    // Base top
    canvas.drawPath(
      Path()..addPolygon([
        p(0, 0),
        p(n.toDouble(), 0),
        p(n.toDouble(), n.toDouble()),
        p(0, n.toDouble()),
      ], true),
      Paint()..color = const Color(0xFFEFF7EF),
    );

    var k = 0;
    for (var j = 0; j < n; j++) {
      for (var i = 0; i < n; i++) {
        final idx = (i * 7 + j * 3 + level) % _tops.length;
        // staggered reveal
        final appear = ((t * (n * n + 4) - k) / 4).clamp(0.0, 1.0);
        k++;
        const g = 0.07;
        final a = p(i + g, j + g),
            b = p(i + 1 - g, j + g),
            c = p(i + 1 - g, j + 1 - g),
            e = p(i + g, j + 1 - g);
        final lift = Offset(0, -6 * (1 - appear));
        final poly = [a + lift, b + lift, c + lift, e + lift];
        final color = Color.lerp(const Color(0xFFEFF7EF), _tops[idx], appear)!;
        canvas.drawPath(Path()..addPolygon(poly, true), Paint()..color = color);

        final isOrchard = idx == 4;
        if (isOrchard) {
          final tree = Paint()
            ..color = const Color(0xFF2F8A4E).withValues(alpha: appear);
          final shade = Paint()
            ..color = const Color(0xFF1E5E35).withValues(alpha: 0.35 * appear);
          for (final (u, v) in const [
            (0.3, 0.3),
            (0.7, 0.3),
            (0.3, 0.7),
            (0.7, 0.7),
          ]) {
            final q = p(i + u, j + v) + lift;
            final r = tileW * 0.07;
            canvas.drawOval(
              Rect.fromCenter(
                center: q + Offset(r * 0.4, r * 0.4),
                width: r * 2.2,
                height: r * 1.2,
              ),
              shade,
            );
            canvas.drawCircle(q - Offset(0, r * 0.6), r, tree);
          }
        } else {
          final rows = Paint()
            ..color = Colors.black.withValues(alpha: 0.08 * appear)
            ..strokeWidth = 1.1;
          for (var r = 1; r < 5; r++) {
            final f = r / 5;
            canvas.drawLine(
              Offset.lerp(a, e, f)! + lift,
              Offset.lerp(b, c, f)! + lift,
              rows,
            );
          }
        }
      }
    }

    // A small farmhouse on larger farms
    if (level >= 1) {
      final base = p(n - 0.5, 0.62);
      final w = tileW * 0.2;
      final h = tileW * 0.15;
      final up = Offset(0, -h);
      final f = base,
          l = base + Offset(-w, -w / 2),
          r = base + Offset(w, -w / 2);
      final apex = base + Offset(0, -w / 2 - h - w * 0.75);
      canvas.drawPath(
        Path()..addPolygon([l, f, f + up, l + up], true),
        Paint()..color = Colors.white,
      );
      canvas.drawPath(
        Path()..addPolygon([f, r, r + up, f + up], true),
        Paint()..color = const Color(0xFFDCE8DF),
      );
      canvas.drawPath(
        Path()..addPolygon([l + up, f + up, apex], true),
        Paint()..color = const Color(0xFF1E6B3C),
      );
      canvas.drawPath(
        Path()..addPolygon([f + up, r + up, apex], true),
        Paint()..color = const Color(0xFF14532D),
      );
      // door
      final door = Offset.lerp(f, r, 0.5)!;
      canvas.drawPath(
        Path()..addPolygon([
          door + Offset(-w * 0.12, w * 0.06 - 1),
          door + Offset(w * 0.12, -w * 0.06 - 1),
          door + Offset(w * 0.12, -w * 0.06 - h * 0.6),
          door + Offset(-w * 0.12, w * 0.06 - h * 0.6),
        ], true),
        Paint()..color = const Color(0xFF14532D).withValues(alpha: 0.55),
      );
    }
  }

  @override
  bool shouldRepaint(_LandPainter old) => old.level != level || old.t != t;
}
