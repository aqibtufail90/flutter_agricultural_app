import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../data/models/models.dart';

/// Hand-drawn style crop illustrations used where we have no photograph.
/// They are painted at any size, so they stay crisp in cards and thumbnails.
class CropArtView extends StatelessWidget {
  const CropArtView({super.key, required this.art});

  final CropArt art;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: switch (art) {
        CropArt.cotton => _CottonPainter(),
        CropArt.sugarcane => _SugarcanePainter(),
      },
      child: const SizedBox.expand(),
    );
  }
}

void _paintSky(Canvas canvas, Size size, List<Color> colors) {
  final rect = Offset.zero & size;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ).createShader(rect),
  );
  // Soft sun glow
  canvas.drawCircle(
    Offset(size.width * 0.82, size.height * 0.16),
    size.shortestSide * 0.32,
    Paint()
      ..shader =
          RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.75),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.82, size.height * 0.16),
              radius: size.shortestSide * 0.32,
            ),
          ),
  );
}

void _paintGround(Canvas canvas, Size size, Color a, Color b) {
  final ground = Path()
    ..moveTo(0, size.height * 0.78)
    ..quadraticBezierTo(
      size.width * 0.5,
      size.height * 0.7,
      size.width,
      size.height * 0.8,
    )
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();
  canvas.drawPath(
    ground,
    Paint()
      ..shader =
          LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [a, b],
          ).createShader(
            Offset(0, size.height * 0.7) & Size(size.width, size.height * 0.3),
          ),
  );
}

Path _leaf(Offset base, double length, double angle, double width) {
  final tip = base + Offset(math.cos(angle), math.sin(angle)) * length;
  final normal = Offset(-math.sin(angle), math.cos(angle)) * width;
  final mid = base + (tip - base) * 0.5;
  return Path()
    ..moveTo(base.dx, base.dy)
    ..quadraticBezierTo(mid.dx + normal.dx, mid.dy + normal.dy, tip.dx, tip.dy)
    ..quadraticBezierTo(
      mid.dx - normal.dx,
      mid.dy - normal.dy,
      base.dx,
      base.dy,
    )
    ..close();
}

class _CottonPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    _paintSky(canvas, size, const [Color(0xFFE6F6EA), Color(0xFFF4FBF5)]);

    // Background rows of plants
    final farLeaf = Paint()..color = const Color(0xFFB7DEC1);
    for (var i = 0; i < 9; i++) {
      final x = size.width * (i / 8);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, size.height * 0.62),
          width: s * 0.28,
          height: s * 0.16,
        ),
        farLeaf,
      );
    }
    _paintGround(
      canvas,
      size,
      const Color(0xFF8DBF8F),
      const Color(0xFF5E9A66),
    );

    final stem = Paint()
      ..color = const Color(0xFF6B4F2A)
      ..strokeWidth = s * 0.022
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final leafPaint = Paint()..color = const Color(0xFF2F8F4E);
    final leafDark = Paint()..color = const Color(0xFF1F6B39);

    void plant(double cx, double scale) {
      final base = Offset(cx, size.height * 0.86);
      final top = Offset(cx, size.height * (0.86 - 0.58 * scale));
      canvas.drawLine(base, top, stem);
      // Branches with leaves and bolls
      final branches = [
        (0.25, -2.4, 0.2),
        (0.4, -0.75, 0.22),
        (0.58, -2.3, 0.18),
        (0.72, -0.85, 0.17),
        (0.95, -1.6, 0.0),
      ];
      for (final (t, angle, len) in branches) {
        final p = Offset.lerp(base, top, t)!;
        final end = len == 0
            ? top
            : p + Offset(math.cos(angle), math.sin(angle)) * s * len * scale;
        if (len > 0) canvas.drawLine(p, end, stem..strokeWidth = s * 0.014);
        canvas.drawPath(
          _leaf(p, s * 0.13 * scale, angle + 0.6, s * 0.035 * scale),
          t > 0.5 ? leafPaint : leafDark,
        );
        _boll(canvas, end, s * 0.07 * scale);
      }
      stem.strokeWidth = s * 0.022;
    }

    plant(size.width * 0.28, 0.9);
    plant(size.width * 0.72, 1.0);
    plant(size.width * 0.5, 0.75);
  }

  void _boll(Canvas canvas, Offset c, double r) {
    // brown bracts
    final bract = Paint()..color = const Color(0xFF7A5A33);
    for (var i = 0; i < 3; i++) {
      final a = math.pi / 2 + (i - 1) * 0.8;
      canvas.drawPath(
        _leaf(c + const Offset(0, 2), r * 1.1, a, r * 0.35),
        bract,
      );
    }
    // fluffy white lint
    final shadow = Paint()..color = const Color(0xFFDCE6DE);
    final white = Paint()..color = Colors.white;
    const lobes = [
      Offset(-0.55, 0.1),
      Offset(0.55, 0.1),
      Offset(0, -0.45),
      Offset(-0.3, 0.5),
      Offset(0.3, 0.5),
    ];
    for (final l in lobes) {
      canvas.drawCircle(c + l * r + Offset(0, r * 0.12), r * 0.62, shadow);
    }
    for (final l in lobes) {
      canvas.drawCircle(c + l * r, r * 0.6, white);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SugarcanePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    _paintSky(canvas, size, const [Color(0xFFE3F4E7), Color(0xFFF6FBF4)]);

    // Distant canes
    final far = Paint()
      ..color = const Color(0xFFA9D3B2)
      ..strokeWidth = s * 0.03
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 12; i++) {
      final x = size.width * (0.04 + i * 0.085);
      canvas.drawLine(
        Offset(x, size.height * 0.85),
        Offset(x + 2, size.height * (0.3 + (i % 3) * 0.05)),
        far,
      );
    }
    _paintGround(
      canvas,
      size,
      const Color(0xFF9BC08D),
      const Color(0xFF6E9A5F),
    );

    void cane(double x, double topFrac, double lean) {
      final base = Offset(x, size.height * 0.92);
      final top = Offset(x + lean * s, size.height * topFrac);
      final width = s * 0.06;
      // stalk
      final stalk = Paint()
        ..shader =
            LinearGradient(
              colors: const [
                Color(0xFF6E9F3D),
                Color(0xFFA8C95A),
                Color(0xFF6E9F3D),
              ],
              stops: const [0, 0.45, 1],
            ).createShader(
              Rect.fromLTWH(
                base.dx - width / 2,
                top.dy,
                width,
                base.dy - top.dy,
              ),
            )
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(base, top, stalk);
      // nodes
      final node = Paint()
        ..color = const Color(0xFF4F7A2C)
        ..strokeWidth = s * 0.012
        ..strokeCap = StrokeCap.round;
      for (var t = 0.14; t < 0.95; t += 0.15) {
        final p = Offset.lerp(base, top, t)!;
        canvas.drawLine(
          p - Offset(width * 0.5, 0),
          p + Offset(width * 0.5, 0),
          node,
        );
      }
      // long arching leaves at top
      final leaf = Paint()..color = const Color(0xFF2E8B4A);
      final leaf2 = Paint()..color = const Color(0xFF237A3E);
      for (var i = 0; i < 6; i++) {
        final angle = -math.pi / 2 + (i - 2.5) * 0.45;
        canvas.drawPath(
          _leaf(top, s * (0.32 - (i - 2.5).abs() * 0.03), angle, s * 0.03),
          i.isEven ? leaf : leaf2,
        );
      }
      for (var i = 0; i < 3; i++) {
        final p = Offset.lerp(base, top, 0.55 + i * 0.13)!;
        final angle = i.isEven ? -0.5 : math.pi + 0.5;
        canvas.drawPath(_leaf(p, s * 0.26, angle, s * 0.025), leaf2);
      }
    }

    cane(size.width * 0.3, 0.2, -0.02);
    cane(size.width * 0.52, 0.12, 0.01);
    cane(size.width * 0.74, 0.24, 0.03);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
