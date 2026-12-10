import 'package:flutter/material.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/brand.dart';

/// Shown instead of the app when Firebase can't start (for example, the
/// platform has no Firebase configuration). Without it, sign-in can't work.
class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GrowLedger',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const GrowLedgerMark(size: 64),
                    const SizedBox(height: 28),
                    const Icon(
                      PhosphorIconsRegular.warningCircle,
                      size: 32,
                      color: AppColors.warning,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'GrowLedger couldn\'t start',
                      textAlign: TextAlign.center,
                      style: AppTypography.h2,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'The sign-in service isn\'t available on this device. '
                      'Please update the app, or contact support if this '
                      'keeps happening.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
