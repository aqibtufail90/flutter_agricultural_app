import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_shadows.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/illustrations/success_art.dart';
import '../../state/account_state.dart';
import '../../state/app_state.dart';

class SetupCompleteScreen extends ConsumerStatefulWidget {
  const SetupCompleteScreen({super.key});

  @override
  ConsumerState<SetupCompleteScreen> createState() =>
      _SetupCompleteScreenState();
}

class _SetupCompleteScreenState extends ConsumerState<SetupCompleteScreen> {
  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
  }

  @override
  Widget build(BuildContext context) {
    // What was actually saved, so this also reads right if the user
    // arrives here again later.
    final profile = ref.watch(currentProfileProvider);
    final farm = ref.watch(selectedFarmProvider);
    final compact = MediaQuery.sizeOf(context).height < 720;

    Widget fadeIn(int delayMs, Widget child) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 600 + delayMs),
      curve: Interval(delayMs / (600 + delayMs), 1, curve: Curves.easeOutCubic),
      builder: (context, t, c) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 16 * (1 - t)), child: c),
      ),
      child: child,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.darkStatusBar,
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.45),
              radius: 1.0,
              colors: [AppColors.mint, AppColors.white],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          SizedBox(height: compact ? 8 : 32),
                          SuccessArt(size: compact ? 180 : 230),
                          SizedBox(height: compact ? 12 : 24),
                          fadeIn(
                            700,
                            Text(
                              'Your Farm Journey\nStarts Here!',
                              textAlign: TextAlign.center,
                              style: compact
                                  ? AppTypography.h1
                                  : AppTypography.display,
                            ),
                          ),
                          const SizedBox(height: 12),
                          fadeIn(
                            850,
                            Text(
                              'Your GrowLedger workspace is ready. Let\'s make farming more organized.',
                              textAlign: TextAlign.center,
                              style: AppTypography.bodyLarge,
                            ),
                          ),
                          const SizedBox(height: 28),
                          fadeIn(
                            1000,
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: AppRadius.brXl,
                                border: Border.all(color: AppColors.border),
                                boxShadow: AppShadows.card,
                              ),
                              child: Column(
                                children: [
                                  _SummaryRow(
                                    icon: PhosphorIconsRegular.barn,
                                    label: 'Farm',
                                    value: farm?.name ?? '–',
                                  ),
                                  const _Sep(),
                                  _SummaryRow(
                                    icon: PhosphorIconsRegular.mapPin,
                                    label: 'Location',
                                    value: farm?.location ?? profile.location,
                                  ),
                                  const _Sep(),
                                  _SummaryRow(
                                    icon: PhosphorIconsRegular.ruler,
                                    label: 'Land',
                                    value: farm == null
                                        ? '–'
                                        : Fmt.acres(farm.acres),
                                  ),
                                  const _Sep(),
                                  _SummaryRow(
                                    icon: PhosphorIconsRegular.plant,
                                    label: 'Crops',
                                    value: '${profile.crops.length} selected',
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  fadeIn(
                    1100,
                    PrimaryButton(
                      label: 'Continue to Dashboard',
                      trailingIcon: PhosphorIconsBold.arrowRight,
                      onPressed: () => context.go(Routes.home),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.mint,
            borderRadius: AppRadius.brSm,
          ),
          child: Icon(icon, size: 17, color: AppColors.forest),
        ),
        const SizedBox(width: 12),
        Text(label, style: AppTypography.bodyMuted),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.subtitle,
          ),
        ),
      ],
    );
  }
}

class _Sep extends StatelessWidget {
  const _Sep();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 10),
    child: Divider(height: 1),
  );
}
