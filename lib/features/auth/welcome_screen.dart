import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_images.dart';
import '../../core/icons/phosphor_icons.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/brand.dart';
import 'legal_sheet.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.height < 720;
    final heroH = size.height * (compact ? 0.48 : 0.56);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.lightStatusBar,
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: Stack(
          children: [
            SizedBox(
              height: heroH + 60,
              width: double.infinity,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 1.08, end: 1),
                duration: const Duration(milliseconds: 1800),
                curve: Curves.easeOutCubic,
                builder: (context, s, child) =>
                    Transform.scale(scale: s, child: child),
                child: const AppImage(
                  AppImages.welcomeField,
                  alignment: Alignment(0, 0.2),
                  semanticLabel: 'Green farmland at golden hour',
                ),
              ),
            ),
            // Fade photo into the white sheet
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: heroH + 61,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    // Darker at the top so the white wordmark reads on bright skies.
                    colors: [
                      Color(0x990B2414),
                      Color(0x400B2414),
                      Color(0x000B2414),
                      Color(0x00FFFFFF),
                      Colors.white,
                    ],
                    stops: [0, 0.14, 0.3, 0.72, 1],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Row(
                  children: [
                    const GrowLedgerLogo(
                      markSize: 34,
                      fontSize: 19,
                      light: true,
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: AppRadius.brPill,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            PhosphorIconsRegular.globeHemisphereEast,
                            size: 14,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'English',
                            style: AppTypography.micro.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (context, t, child) => Opacity(
                      opacity: t,
                      child: Transform.translate(
                        offset: Offset(0, 24 * (1 - t)),
                        child: child,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.lightGreen,
                            borderRadius: AppRadius.brPill,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                PhosphorIconsFill.sealCheck,
                                size: 14,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Complete farm management',
                                style: AppTypography.micro.copyWith(
                                  color: AppColors.forest,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Welcome to\nGrowLedger',
                          style: (compact
                              ? AppTypography.h1
                              : AppTypography.display),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Your complete companion for smarter farm management.',
                          style: AppTypography.bodyLarge,
                        ),
                        SizedBox(height: compact ? 22 : 30),
                        PrimaryButton(
                          label: 'Create Account',
                          trailingIcon: PhosphorIconsBold.arrowRight,
                          onPressed: () => context.push(Routes.signUp),
                        ),
                        const SizedBox(height: 12),
                        SecondaryButton(
                          label: 'Sign In',
                          onPressed: () => context.push(Routes.signIn),
                        ),
                        const SizedBox(height: 18),
                        const Center(
                          child: LegalLinksText(
                            prefix: 'By continuing, you agree to our',
                          ),
                        ),
                      ],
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
