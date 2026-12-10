import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_images.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/brand.dart';
import '../../state/auth_state.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2900),
  );

  late final AnimationController _loader = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void initState() {
    super.initState();
    _intro.forward();
    _intro.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        // The saved session was restored before the app started, so this
        // already knows whether someone is signed in.
        context.go(switch (ref.read(authProvider).status) {
          AuthStatus.signedOut => Routes.onboarding,
          AuthStatus.unverified => Routes.verifyEmail,
          AuthStatus.signedIn => Routes.accountLoading,
        });
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Warm the onboarding photography so the next screen appears instantly.
    for (final a in [
      AppImages.onboardingAerial,
      AppImages.onboardingRows,
      AppImages.welcomeField,
    ]) {
      precacheImage(AssetImage(a), context);
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _loader.dispose();
    super.dispose();
  }

  double _seg(double a, double b) => Curves.easeOutCubic.transform(
    ((_intro.value - a) / (b - a)).clamp(0.0, 1.0),
  );

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.darkStatusBar,
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: AnimatedBuilder(
          animation: Listenable.merge([_intro, _loader]),
          builder: (context, _) {
            final mark = _seg(0.0, 0.5);
            final word = _seg(0.38, 0.62);
            final tag = _seg(0.5, 0.75);
            return Stack(
              children: [
                // Soft mint glow behind the mark
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.12),
                        radius: 0.9,
                        colors: [
                          AppColors.lightGreen.withValues(alpha: 0.9 * mark),
                          AppColors.mint.withValues(alpha: 0.6),
                          AppColors.white,
                        ],
                        stops: const [0, 0.45, 1],
                      ),
                    ),
                  ),
                ),
                // Field contour lines at the bottom
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 220,
                  child: Opacity(
                    opacity: tag,
                    child: CustomPaint(painter: _FurrowPainter()),
                  ),
                ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.scale(
                        scale: 0.85 + 0.15 * mark,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(34),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.forest.withValues(
                                  alpha: 0.22 * mark,
                                ),
                                blurRadius: 40,
                                offset: const Offset(0, 18),
                              ),
                            ],
                          ),
                          child: GrowLedgerMark(
                            size: 104,
                            progress: (_intro.value / 0.55).clamp(0, 1),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Opacity(
                        opacity: word,
                        child: Transform.translate(
                          offset: Offset(0, 14 * (1 - word)),
                          child: Text.rich(
                            const TextSpan(
                              children: [
                                TextSpan(
                                  text: 'Grow',
                                  style: TextStyle(color: AppColors.forest),
                                ),
                                TextSpan(
                                  text: 'Ledger',
                                  style: TextStyle(color: AppColors.primary),
                                ),
                              ],
                            ),
                            style: AppTypography.display.copyWith(
                              fontSize: 36,
                              letterSpacing: -1.4,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Opacity(
                        opacity: tag,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 40),
                          child: Text(
                            'Know Your Farm. Control Your Costs.\nGrow Your Profits.',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyMuted.copyWith(
                              height: 1.55,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: MediaQuery.viewPaddingOf(context).bottom + 48,
                  child: Opacity(
                    opacity: tag,
                    child: Column(
                      children: [
                        _GrowingBars(t: _loader.value),
                        const SizedBox(height: 14),
                        Text(
                          'Preparing your workspace',
                          style: AppTypography.caption,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Three bars that rise in sequence — echoes the ledger bars of the logo.
class _GrowingBars extends StatelessWidget {
  const _GrowingBars({required this.t});

  final double t;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 22,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 3; i++) ...[
            Builder(
              builder: (context) {
                final phase = (t - i * 0.18) % 1.0;
                final h =
                    0.35 +
                    0.65 *
                        Curves.easeInOut.transform(
                          phase < 0.5 ? phase * 2 : (1 - phase) * 2,
                        );
                return Container(
                  width: 6,
                  height: 8 + 14 * h * (0.6 + i * 0.2),
                  decoration: BoxDecoration(
                    color: Color.lerp(
                      AppColors.sprout,
                      AppColors.forest,
                      i / 2,
                    ),
                    borderRadius: BorderRadius.circular(3),
                  ),
                );
              },
            ),
            if (i < 2) const SizedBox(width: 5),
          ],
        ],
      ),
    );
  }
}

class _FurrowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 6; i++) {
      final y = size.height * 0.35 + i * 26.0;
      final path = Path()
        ..moveTo(-20, y + 30)
        ..quadraticBezierTo(size.width / 2, y - 40, size.width + 20, y + 30);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = AppColors.primary.withValues(alpha: 0.06 + i * 0.012),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
