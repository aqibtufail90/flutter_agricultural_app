import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_images.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui.dart';
import '../../core/widgets/brand.dart';
import 'onboarding_visuals.dart';

class _Slide {
  const _Slide({
    required this.eyebrow,
    required this.lead,
    required this.highlight,
    required this.body,
    required this.photo,
    required this.detail,
  });

  final String eyebrow;

  /// Headline is set as [lead] followed by [highlight] in sprout green.
  final String lead;
  final String highlight;
  final String body;
  final String photo;
  final Widget detail;
}

/// Four-part introduction with a cinematic feel: full-bleed photography that
/// drifts and cross-fades, large editorial type over deep forest green, and
/// one quiet piece of product detail per page.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  final _controller = PageController();
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  )..repeat(reverse: true);
  int _index = 0;

  static const _slides = <_Slide>[
    _Slide(
      eyebrow: 'Your farm, reimagined',
      lead: 'Everything Your Farm Needs.\n',
      highlight: 'One Place.',
      body:
          'Bring your farming operations, crops, finances and resources together with GrowLedger.',
      photo: AppImages.onboardingAerial,
      detail: FarmGlance(),
    ),
    _Slide(
      eyebrow: 'Financial management',
      lead: 'Know Every Cost.\n',
      highlight: 'Grow Every Profit.',
      body:
          'Understand your farm expenses, track your revenue and measure the performance of every crop.',
      photo: AppImages.onboardingRows,
      detail: ProfitGlance(),
    ),
    _Slide(
      eyebrow: 'Smarter crop management',
      lead: 'Stay Connected to\n',
      highlight: 'Every Field.',
      body:
          'Organize crop cycles, monitor farming activities and keep your fields on track.',
      photo: AppImages.onboardingMaize,
      detail: FieldGlance(),
    ),
    _Slide(
      eyebrow: 'Welcome to GrowLedger',
      lead: 'Let\'s Grow\n',
      highlight: 'Something Better.',
      body: 'Your journey toward smarter, more organized farming starts here.',
      photo: AppImages.onboardingSunrise,
      detail: PromiseChips(),
    ),
  ];

  bool get _isLast => _index == _slides.length - 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final w = MediaQuery.sizeOf(context).width;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    for (final s in _slides) {
      precacheImage(
        ResizeImage(AssetImage(s.photo), width: (w * 1.15 * dpr).round()),
        context,
      );
    }
    precacheImage(const AssetImage(AppImages.cropWheat), context);
  }

  @override
  void dispose() {
    _controller.dispose();
    _drift.dispose();
    super.dispose();
  }

  void _next() {
    if (_isLast) {
      _finish();
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  void _finish() => context.go(Routes.welcome);

  void _signIn() {
    final router = GoRouter.of(context);
    router.go(Routes.welcome);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => router.push(Routes.signIn),
    );
  }

  double _page() =>
      _controller.hasClients && _controller.position.haveDimensions
      ? (_controller.page ?? _index.toDouble())
      : _index.toDouble();

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final gutter = size.width >= 700 ? 56.0 : Responsive.gutterFor(size.width);
    final bottom = math.max(pad.bottom, 16.0) + 10;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.lightStatusBar,
      child: Scaffold(
        backgroundColor: kNightForest,
        body: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedBuilder(
              animation: Listenable.merge([_controller, _drift]),
              builder: (context, _) => CinematicBackdrop(
                photos: [for (final s in _slides) s.photo],
                page: _page(),
                drift: _drift.value,
              ),
            ),
            PageView.builder(
              controller: _controller,
              itemCount: _slides.length,
              onPageChanged: (i) {
                HapticFeedback.selectionClick();
                setState(() => _index = i);
              },
              itemBuilder: (context, i) => AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => _SlideCopy(
                  slide: _slides[i],
                  number: i + 1,
                  count: _slides.length,
                  offset: (_page() - i).clamp(-1.0, 1.0),
                  gutter: gutter,
                  // Same reserve on every page so the copy shares a baseline.
                  reserve: bottom + 124,
                  top: pad.top + 84,
                ),
              ),
            ),
            // Progress, brand and skip.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Padding(
                padding: EdgeInsets.fromLTRB(gutter, pad.top + 12, gutter, 0),
                child: Column(
                  children: [
                    AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) =>
                          StoryBars(page: _page(), count: _slides.length),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 40,
                      child: Row(
                        children: [
                          const GrowLedgerLogo(
                            markSize: 28,
                            fontSize: 17,
                            light: true,
                          ),
                          const Spacer(),
                          AnimatedOpacity(
                            opacity: _isLast ? 0 : 1,
                            duration: AppMotion.medium,
                            child: IgnorePointer(
                              ignoring: _isLast,
                              child: Pressable(
                                onTap: _finish,
                                semanticLabel: 'Skip introduction',
                                excludeSemantics: true,
                                child: GlassPanel(
                                  radius: AppRadius.brPill,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  child: Text(
                                    'Skip',
                                    style: AppTypography.label.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Actions.
            Positioned(
              left: gutter,
              right: gutter,
              bottom: bottom,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) => _Actions(
                      page: _page(),
                      index: _index,
                      count: _slides.length,
                      isLast: _isLast,
                      onNext: _next,
                      onSignIn: _signIn,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideCopy extends StatelessWidget {
  const _SlideCopy({
    required this.slide,
    required this.number,
    required this.count,
    required this.offset,
    required this.gutter,
    required this.reserve,
    required this.top,
  });

  final _Slide slide;
  final int number;
  final int count;
  final double offset;
  final double gutter;
  final double reserve;
  final double top;

  /// Each layer trails the swipe by a different amount for depth.
  Widget _layer(double lag, double fade, Widget child) => Opacity(
    opacity: (1 - offset.abs() * fade).clamp(0.0, 1.0),
    child: Transform.translate(offset: Offset(offset * lag, 0), child: child),
  );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.height < 700 || size.width < 360;
    final headlineSize = size.width >= 700
        ? 52.0
        : (compact ? 30.0 : (size.width * 0.1).clamp(34.0, 42.0));
    final headline = AppTypography.display.copyWith(
      color: Colors.white,
      fontSize: headlineSize,
      height: 1.06,
      letterSpacing: -headlineSize * 0.035,
    );
    // Small screens keep the copy and drop the decorative detail.
    final showDetail = size.height >= 660;

    return Padding(
      padding: EdgeInsets.fromLTRB(gutter, top, gutter, reserve),
      child: Align(
        alignment: Alignment.bottomLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: _Entrance(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showDetail) ...[
                  _layer(-90, 1.8, slide.detail),
                  SizedBox(height: compact ? 22 : 30),
                ],
                _layer(
                  -24,
                  1.6,
                  Row(
                    children: [
                      Text(
                        number.toString().padLeft(2, '0'),
                        style: AppTypography.overline.copyWith(
                          color: AppColors.sprout,
                          fontSize: 12,
                        ),
                      ),
                      Container(
                        width: 22,
                        height: 1.5,
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                      Flexible(
                        child: Text(
                          slide.eyebrow.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.overline.copyWith(
                            color: Colors.white.withValues(alpha: 0.78),
                            fontSize: 11.5,
                            letterSpacing: 1.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: compact ? 12 : 16),
                _layer(
                  -40,
                  1.4,
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: slide.lead),
                        TextSpan(
                          text: slide.highlight,
                          style: const TextStyle(color: AppColors.sprout),
                        ),
                      ],
                    ),
                    style: headline,
                  ),
                ),
                SizedBox(height: compact ? 10 : 14),
                _layer(
                  -64,
                  1.6,
                  Text(
                    slide.body,
                    style: AppTypography.bodyLarge.copyWith(
                      color: Colors.white.withValues(alpha: 0.78),
                      fontSize: compact ? 14.5 : 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lifts the copy in the first time a page is built.
class _Entrance extends StatelessWidget {
  const _Entrance({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutQuart,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 28 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.page,
    required this.index,
    required this.count,
    required this.isLast,
    required this.onNext,
    required this.onSignIn,
  });

  final double page;
  final int index;
  final int count;
  final bool isLast;
  final VoidCallback onNext;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.slow,
      switchInCurve: AppMotion.standard,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
          scale: Tween(begin: 0.96, end: 1.0).animate(a),
          child: child,
        ),
      ),
      child: isLast
          ? Column(
              key: const ValueKey('final'),
              mainAxisSize: MainAxisSize.min,
              children: [
                _GetStarted(onTap: onNext),
                const SizedBox(height: 6),
                Pressable(
                  onTap: onSignIn,
                  haptic: false,
                  semanticLabel: 'I already have an account. Sign in',
                  excludeSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text.rich(
                      TextSpan(
                        text: 'Already have an account?  ',
                        style: AppTypography.body.copyWith(
                          color: Colors.white.withValues(alpha: 0.7),
                        ),
                        children: [
                          TextSpan(
                            text: 'Sign in',
                            style: AppTypography.label.copyWith(
                              color: Colors.white,
                              fontSize: 14,
                              decoration: TextDecoration.underline,
                              decorationColor: Colors.white54,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            )
          : SizedBox(
              key: const ValueKey('steps'),
              height: 76,
              child: Row(
                children: [
                  Text.rich(
                    TextSpan(
                      text: (index + 1).toString().padLeft(2, '0'),
                      style: AppTypography.numberL.copyWith(
                        color: Colors.white,
                        fontSize: 28,
                      ),
                      children: [
                        TextSpan(
                          text: '  /  ${count.toString().padLeft(2, '0')}',
                          style: AppTypography.label.copyWith(
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  RingNextButton(progress: (page + 1) / count, onTap: onNext),
                ],
              ),
            ),
    );
  }
}

class _GetStarted extends StatelessWidget {
  const _GetStarted({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Get Started',
      child: Container(
        height: 60,
        padding: const EdgeInsets.only(left: 24, right: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: AppRadius.brPill,
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 30,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Get Started',
                style: AppTypography.button.copyWith(
                  color: AppColors.forest,
                  fontSize: 17,
                ),
              ),
            ),
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: AppColors.forest,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                PhosphorIconsBold.arrowRight,
                color: Colors.white,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
