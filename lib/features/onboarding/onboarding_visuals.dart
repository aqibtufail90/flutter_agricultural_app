import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../core/constants/app_images.dart';
import '../../core/ui.dart';
import '../../core/widgets/brand.dart';

/// Near-black forest green the photography fades into.
const kNightForest = Color(0xFF051109);

// -----------------------------------------------------------------------------
// Photography
// -----------------------------------------------------------------------------

/// Full-screen photographs that cross-fade as the pages move, each drifting
/// in a slow Ken Burns zoom so the screen never feels static.
class CinematicBackdrop extends StatelessWidget {
  const CinematicBackdrop({
    super.key,
    required this.photos,
    required this.page,
    required this.drift,
  });

  final List<String> photos;

  /// Current (fractional) page.
  final double page;

  /// 0–1, slowly oscillating.
  final double drift;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final t = Curves.easeInOut.transform(drift);
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: kNightForest),
        for (var i = 0; i < photos.length; i++)
          if ((page - i).abs() < 1)
            Opacity(
              opacity: (1 - (page - i).abs()).clamp(0.0, 1.0),
              child: Transform.scale(
                // Each photo zooms gently; a leaving photo pushes in a touch.
                scale: 1.05 + 0.07 * t + 0.06 * (page - i).abs(),
                alignment: Alignment(
                  (i.isEven ? -0.3 : 0.3) * (1 - 2 * t),
                  -0.1,
                ),
                child: AppImage(photos[i], decodeWidth: size.width * 1.15),
              ),
            ),
        // Status bar legibility.
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 220,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x99051109), Color(0x00051109)],
              ),
            ),
          ),
        ),
        // The photograph sinks into deep forest green behind the copy.
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x00051109),
                  Color(0x14051109),
                  Color(0xB3061A0E),
                  Color(0xF2051109),
                ],
                stops: [0, 0.34, 0.62, 1],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Chrome
// -----------------------------------------------------------------------------

/// Frosted glass surface for detail laid over photography.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = AppRadius.brLg,
    this.tint = 0.12,
  });

  final Widget child;
  final EdgeInsets padding;
  final BorderRadius radius;
  final double tint;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: tint + 0.06),
                Colors.white.withValues(alpha: tint - 0.04),
              ],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Story-style progress: one thin bar per page that fills as you swipe.
class StoryBars extends StatelessWidget {
  const StoryBars({super.key, required this.page, required this.count});

  final double page;
  final int count;

  @override
  Widget build(BuildContext context) {
    final current = page.round().clamp(0, count - 1);
    return Semantics(
      label: 'Page ${current + 1} of $count',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 3,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.24),
                  borderRadius: AppRadius.brPill,
                ),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: (page - i + 1).clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: AppRadius.brPill,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 0.35),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// White circular "next" button wrapped in a ring that fills with progress.
class RingNextButton extends StatelessWidget {
  const RingNextButton({
    super.key,
    required this.progress,
    required this.onTap,
  });

  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.92,
      semanticLabel: 'Continue',
      excludeSemantics: true,
      child: SizedBox(
        width: 76,
        height: 76,
        child: CustomPaint(
          painter: _RingPainter(progress),
          child: Center(
            child: Container(
              width: 60,
              height: 60,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x40000000),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(
                PhosphorIconsBold.arrowRight,
                color: AppColors.forest,
                size: 22,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = Colors.white.withValues(alpha: 0.22);
    canvas.drawArc(r, 0, math.pi * 2, false, p);
    canvas.drawArc(
      r,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      p
        ..color = AppColors.sprout
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.progress != progress;
}

// -----------------------------------------------------------------------------
// One restrained glass detail per page
// -----------------------------------------------------------------------------
TextStyle _onGlass(TextStyle s, [double alpha = 1]) =>
    s.copyWith(color: Colors.white.withValues(alpha: alpha));

/// 1 · The whole farm in one place.
class FarmGlance extends StatelessWidget {
  const FarmGlance({super.key});

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const GrowLedgerMark(size: 36),
          const SizedBox(width: 12),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your farms, in one place',
                style: _onGlass(AppTypography.subtitle),
              ),
              const SizedBox(height: 2),
              Text(
                'Acres · fields · crops · records',
                style: _onGlass(AppTypography.caption, 0.75),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 2 · Profit at a glance.
class ProfitGlance extends StatelessWidget {
  const ProfitGlance({super.key});

  @override
  Widget build(BuildContext context) {
    // A decorative curve, not figures: real numbers appear once the farmer
    // records income and costs.
    const curve = [1.0, 1.6, 1.4, 2.3, 2.9, 3.6];
    return SizedBox(
      width: 236,
      child: GlassPanel(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Month by month',
                    style: _onGlass(AppTypography.caption, 0.75),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('Net profit', style: _onGlass(AppTypography.title)),
            const SizedBox(height: 10),
            Sparkline(
              values: curve,
              height: 34,
              color: AppColors.sprout,
              strokeWidth: 2.2,
            ),
          ],
        ),
      ),
    );
  }
}

/// 3 · A field, live.
class FieldGlance extends StatelessWidget {
  const FieldGlance({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 250,
      child: GlassPanel(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: ClipOval(
                    child: AppImage(AppImages.cropWheat, decodeWidth: 40),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Every field, every stage',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _onGlass(AppTypography.subtitle),
                      ),
                      Text(
                        'Sowing to harvest',
                        style: _onGlass(AppTypography.caption, 0.75),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: AppRadius.brPill,
              ),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: 0.24,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.sprout,
                    borderRadius: AppRadius.brPill,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  PhosphorIconsFill.drop,
                  size: 14,
                  color: AppColors.sprout,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Irrigation and tasks, on time',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _onGlass(AppTypography.micro, 0.85),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 4 · What you get from day one.
class PromiseChips extends StatelessWidget {
  const PromiseChips({super.key});

  @override
  Widget build(BuildContext context) {
    const items = [
      (PhosphorIconsFill.sealCheck, 'Free to start'),
      (PhosphorIconsFill.wifiHigh, 'Works offline'),
      (PhosphorIconsFill.cloudSun, 'Local weather'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (icon, label) in items)
          GlassPanel(
            radius: AppRadius.brPill,
            padding: const EdgeInsets.fromLTRB(10, 7, 14, 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: AppColors.sprout),
                const SizedBox(width: 6),
                Text(label, style: _onGlass(AppTypography.label, 0.95)),
              ],
            ),
          ),
      ],
    );
  }
}
