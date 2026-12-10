import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui.dart';
import '../../core/widgets/brand.dart';
import '../../state/account_state.dart';
import '../../state/auth_state.dart';

/// Shown right after signing in while the account's profile loads. The
/// router moves on by itself (to farm setup or the dashboard) once it has.
///
/// If the profile can't be loaded, for instance on a new device without a
/// connection, it says so and offers Retry and Sign out instead of spinning
/// forever.
class AccountLoadingScreen extends ConsumerStatefulWidget {
  const AccountLoadingScreen({super.key});

  /// How long to wait before offering help.
  static const patience = Duration(seconds: 12);

  @override
  ConsumerState<AccountLoadingScreen> createState() =>
      _AccountLoadingScreenState();
}

class _AccountLoadingScreenState extends ConsumerState<AccountLoadingScreen> {
  Timer? _timer;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer(AccountLoadingScreen.patience, () {
      if (mounted) setState(() => _slow = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _retry() {
    setState(() => _slow = false);
    ref.invalidate(profileProvider);
    _startTimer();
  }

  @override
  Widget build(BuildContext context) {
    final failed =
        ref.watch(accountStatusProvider) == AccountStatus.unavailable;
    final error = ref.watch(profileProvider).error;
    final showHelp = failed || _slow;
    return Scaffold(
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
                  if (!showHelp) ...[
                    const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(strokeWidth: 2.6),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Loading your farm…',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMuted,
                    ),
                  ] else ...[
                    Text(
                      failed
                          ? 'Your account didn\'t load'
                          : 'This is taking longer than usual',
                      textAlign: TextAlign.center,
                      style: AppTypography.h3,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      failed && error != null
                          ? DataFailure.from(error).message
                          : 'GrowLedger needs a connection the first time you sign in on a device. Check your internet and try again.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMuted,
                    ),
                    const SizedBox(height: 24),
                    PrimaryButton(label: 'Try again', onPressed: _retry),
                    const SizedBox(height: 8),
                    TextAction(
                      label: 'Sign out',
                      onPressed: () =>
                          ref.read(authProvider.notifier).signOut(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
