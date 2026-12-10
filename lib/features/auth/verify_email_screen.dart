import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/premium/premium_form.dart' show showToast;
import '../../state/auth_state.dart';
import 'auth_widgets.dart';

/// Shown to email/password users until they confirm their address.
///
/// Checks with Firebase every few seconds and whenever the app returns to the
/// foreground, so after tapping the link in their mail app the user is moved
/// on automatically by the router.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  static const pollInterval = Duration(seconds: 5);
  static const resendCooldown = Duration(seconds: 60);

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen>
    with WidgetsBindingObserver {
  Timer? _poll;
  bool _autoChecking = false;
  bool _checking = false;
  bool _signingOut = false;
  String? _message;
  AuthBannerTone _tone = AuthBannerTone.info;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poll = Timer.periodic(VerifyEmailScreen.pollInterval, (_) => _autoCheck());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _autoCheck();
  }

  AuthNotifier get _auth => ref.read(authProvider.notifier);

  /// Quiet background check; errors are ignored and retried next time.
  Future<void> _autoCheck() async {
    if (_autoChecking || _checking || _signingOut) return;
    _autoChecking = true;
    try {
      await _auth.checkEmailVerified();
    } on AuthFailure {
      // Network blips are expected here; the next poll tries again.
    } finally {
      _autoChecking = false;
    }
  }

  Future<void> _check() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _message = null;
    });
    try {
      final verified = await _auth.checkEmailVerified();
      if (!verified && mounted) {
        setState(() {
          _tone = AuthBannerTone.info;
          _message =
              'Your email isn\'t verified yet. Open the link we sent you, '
              'then try again.';
        });
      }
    } on AuthFailure catch (failure) {
      if (mounted) {
        setState(() {
          _tone = AuthBannerTone.error;
          _message = failure.message;
        });
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<bool> _resend(String email) async {
    try {
      await _auth.resendVerificationEmail();
      if (mounted) {
        setState(() => _message = null);
        showToast(context, 'Verification email sent to $email');
      }
      return true;
    } on AuthFailure catch (failure) {
      if (mounted && failure.kind != AuthErrorKind.busy) {
        setState(() {
          _tone = AuthBannerTone.error;
          _message = failure.message;
        });
      }
      return false;
    }
  }

  Future<void> _useAnotherAccount() async {
    setState(() => _signingOut = true);
    try {
      await _auth.signOut();
      // The router returns to Welcome.
    } on AuthFailure catch (failure) {
      if (mounted) {
        setState(() {
          _signingOut = false;
          _tone = AuthBannerTone.error;
          _message = failure.message;
        });
      }
    }
  }

  Duration _remainingCooldown() {
    final sentAt = _auth.verificationEmailSentAt;
    if (sentAt == null) return Duration.zero;
    final left =
        VerifyEmailScreen.resendCooldown - DateTime.now().difference(sentAt);
    return left.isNegative ? Duration.zero : left;
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.user));
    final email = user?.email ?? 'your email address';

    return AuthScaffold(
      showBack: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AuthIconBadge(icon: PhosphorIconsRegular.envelopeSimple),
          const SizedBox(height: 22),
          Text('Verify your email', style: AppTypography.h1),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'We sent a verification link to '),
                TextSpan(
                  text: email,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const TextSpan(
                  text:
                      '. Open it to activate your account. This page '
                      'updates on its own once you\'re verified.',
                ),
              ],
            ),
            style: AppTypography.bodyMuted,
          ),
          const SizedBox(height: 24),
          AuthMessageBanner(message: _message, tone: _tone),
          const _Tip(
            icon: PhosphorIconsRegular.info,
            text: 'Can\'t find it? Check your spam or promotions folder.',
          ),
          const SizedBox(height: 10),
          const _Tip(
            icon: PhosphorIconsRegular.clock,
            text:
                'The link expires after a while. Resend it if it stops working.',
          ),
          const SizedBox(height: 28),
          PrimaryButton(
            label: 'I\'ve verified my email',
            icon: PhosphorIconsBold.checkCircle,
            loading: _checking,
            onPressed: _signingOut ? null : _check,
          ),
          const SizedBox(height: 12),
          ResendButton(
            initialCooldown: _remainingCooldown(),
            enabled: !_signingOut,
            onResend: () => _resend(email),
          ),
          const SizedBox(height: 20),
          Center(
            child: TextAction(
              label: 'Use a different account',
              icon: PhosphorIconsRegular.signOut,
              color: AppColors.textSecondary,
              onPressed: _signingOut || _checking ? null : _useAnotherAccount,
            ),
          ),
        ],
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 18, color: AppColors.primary),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: AppTypography.body)),
      ],
    );
  }
}
