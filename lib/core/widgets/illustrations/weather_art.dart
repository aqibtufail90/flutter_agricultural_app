import 'package:flutter/material.dart';

/// Gently bobbing sun-behind-cloud illustration for the weather card.
class WeatherArt extends StatefulWidget {
  const WeatherArt({super.key, this.size = 92});

  final double size;

  @override
  State<WeatherArt> createState() => _WeatherArtState();
}

class _WeatherArtState extends State<WeatherArt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          painter: _WeatherPainter(Curves.easeInOut.transform(_c.value)),
        ),
      ),
    );
  }
}

class _WeatherPainter extends CustomPainter {
  _WeatherPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100;
    canvas.scale(s);

    // Sun glow + disc
    const sunC = Offset(60, 38);
    canvas.drawCircle(
      sunC,
      34,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFD66B).withValues(alpha: 0.45),
            const Color(0xFFFFD66B).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: sunC, radius: 34)),
    );
    canvas.drawCircle(
      sunC,
      19,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFE08A), Color(0xFFF2B33D)],
        ).createShader(Rect.fromCircle(center: sunC, radius: 19)),
    );

    // Cloud drifting slightly
    final dx = (t - 0.5) * 5;
    canvas.save();
    canvas.translate(dx, 0);
    final cloud = Path()
      ..addRRect(RRect.fromLTRBR(14, 52, 78, 74, const Radius.circular(11)))
      ..addOval(Rect.fromCircle(center: const Offset(34, 52), radius: 14))
      ..addOval(Rect.fromCircle(center: const Offset(52, 47), radius: 17));
    canvas.drawPath(
      cloud.shift(const Offset(0, 3)),
      Paint()..color = const Color(0xFF0B2414).withValues(alpha: 0.18),
    );
    canvas.drawPath(
      cloud,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFE3F1E7)],
        ).createShader(const Rect.fromLTWH(14, 30, 64, 44)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WeatherPainter old) => old.t != t;
}
