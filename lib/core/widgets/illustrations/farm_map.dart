import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../icons/phosphor_icons.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

/// Stylised top-down map of farm parcels. Used as a map preview — it is
/// an illustration, not live map tiles.
class FarmMap extends StatelessWidget {
  const FarmMap({
    super.key,
    this.labels = const [],
    this.highlight,
    this.showPin = false,
    this.pinLabel,
  });

  /// Up to six parcel labels, in parcel order.
  final List<String> labels;
  final int? highlight;
  final bool showPin;
  final String? pinLabel;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _MapPainter(labels: labels, highlight: highlight),
              ),
            ),
            if (showPin)
              Positioned(
                left: c.maxWidth * 0.27 - 60,
                // Keep the label inside short maps instead of clipping it.
                top: (c.maxHeight * 0.27 - 66).clamp(6.0, double.infinity),
                width: 120,
                child: _MapPin(label: pinLabel),
              ),
          ],
        );
      },
    );
  }
}

class _MapPin extends StatefulWidget {
  const _MapPin({this.label});

  final String? label;

  @override
  State<_MapPin> createState() => _MapPinState();
}

class _MapPinState extends State<_MapPin> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null)
          Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.forest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              widget.label!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.micro.copyWith(color: Colors.white),
            ),
          ),
        SizedBox(
          width: 56,
          height: 56,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedBuilder(
                animation: _c,
                builder: (context, _) => Positioned(
                  bottom: 0,
                  child: Opacity(
                    opacity: (1 - _c.value).clamp(0, 1),
                    child: Container(
                      width: 14 + 34 * _c.value,
                      height: (14 + 34 * _c.value) * 0.45,
                      decoration: BoxDecoration(
                        shape: BoxShape.rectangle,
                        borderRadius: BorderRadius.circular(40),
                        border: Border.all(color: AppColors.forest, width: 2),
                      ),
                    ),
                  ),
                ),
              ),
              const Positioned(
                top: 0,
                child: Icon(
                  PhosphorIconsFill.mapPin,
                  size: 40,
                  color: AppColors.forest,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter({required this.labels, this.highlight});

  final List<String> labels;
  final int? highlight;

  static const _parcels = <List<Offset>>[
    [
      Offset(0.05, 0.07),
      Offset(0.47, 0.05),
      Offset(0.48, 0.45),
      Offset(0.06, 0.47),
    ],
    [
      Offset(0.52, 0.05),
      Offset(0.88, 0.08),
      Offset(0.87, 0.31),
      Offset(0.53, 0.30),
    ],
    [
      Offset(0.53, 0.35),
      Offset(0.87, 0.36),
      Offset(0.86, 0.62),
      Offset(0.54, 0.61),
    ],
    [
      Offset(0.54, 0.66),
      Offset(0.86, 0.67),
      Offset(0.85, 0.94),
      Offset(0.55, 0.94),
    ],
    [
      Offset(0.06, 0.52),
      Offset(0.48, 0.50),
      Offset(0.49, 0.72),
      Offset(0.07, 0.74),
    ],
    [
      Offset(0.07, 0.79),
      Offset(0.49, 0.77),
      Offset(0.50, 0.94),
      Offset(0.08, 0.95),
    ],
  ];

  static const _fills = [
    Color(0xFFA6DBB0), // wheat (young)
    Color(0xFF5DAF71), // sugarcane
    Color(0xFF86C792), // maize
    Color(0xFFB5DDAE), // potato
    Color(0xFF6FAF76), // orchard
    Color(0xFFDCCDA6), // bare soil
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // Earth / track background
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFEDF2E6),
    );

    // Subtle grid texture
    final grid = Paint()
      ..color = const Color(0xFFE2E9DA)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 18) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }

    // Canal on the right edge
    final canal = Path()
      ..moveTo(size.width * 0.95, -10)
      ..cubicTo(
        size.width * 0.9,
        size.height * 0.3,
        size.width * 1.0,
        size.height * 0.6,
        size.width * 0.93,
        size.height + 10,
      );
    canvas.drawPath(
      canal,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..color = const Color(0xFFBFD9EE),
    );
    canvas.drawPath(
      canal,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xFF8DBDE3),
    );

    for (var i = 0; i < _parcels.length; i++) {
      final pts = _parcels[i]
          .map((p) => Offset(p.dx * size.width, p.dy * size.height))
          .toList();
      final path = Path()..addPolygon(pts, true);
      final dim = highlight != null && highlight != i;
      final color = dim
          ? Color.lerp(_fills[i], const Color(0xFFEDF2E6), 0.55)!
          : _fills[i];
      canvas.drawPath(path, Paint()..color = color);

      // Crop rows
      canvas.save();
      canvas.clipPath(path);
      final rows = Paint()
        ..color = Colors.black.withValues(alpha: dim ? 0.03 : 0.07)
        ..strokeWidth = 1.2;
      final bounds = path.getBounds();
      if (i == 4) {
        // Orchard: tree canopies
        final tree = Paint()
          ..color = (dim ? const Color(0xFFA9C9AB) : const Color(0xFF3F8A4F));
        for (double y = bounds.top + 8; y < bounds.bottom; y += 13) {
          for (double x = bounds.left + 8; x < bounds.right; x += 13) {
            canvas.drawCircle(Offset(x, y), 4.2, tree);
          }
        }
      } else {
        final angle = i.isEven ? 0.08 : -0.05;
        for (double y = bounds.top - 20; y < bounds.bottom + 20; y += 6) {
          canvas.drawLine(
            Offset(bounds.left - 10, y),
            Offset(bounds.right + 10, y + bounds.width * math.tan(angle)),
            rows,
          );
        }
      }
      canvas.restore();

      // Parcel outline
      final isHi = highlight == i;
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = isHi ? 2.4 : 1.2
          ..color = isHi
              ? AppColors.forest
              : Colors.white.withValues(alpha: 0.9),
      );

      if (i < labels.length && labels[i].isNotEmpty) {
        final center = pts.reduce((a, b) => a + b) / pts.length.toDouble();
        final tp = TextPainter(
          text: TextSpan(
            text: labels[i],
            style: AppTypography.micro.copyWith(
              color: AppColors.textPrimary,
              fontSize: 10,
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
          ellipsis: '…',
        )..layout(maxWidth: bounds.width - 8);
        final r = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center,
            width: tp.width + 12,
            height: tp.height + 6,
          ),
          const Radius.circular(6),
        );
        canvas.drawRRect(
          r,
          Paint()..color = Colors.white.withValues(alpha: 0.92),
        );
        tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
      }
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.highlight != highlight || old.labels != labels;
}
