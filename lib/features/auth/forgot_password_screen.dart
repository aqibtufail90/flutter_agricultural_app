import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/premium/premium_form.dart' show showToast;
import '../../state/auth_state.dart';
import 'auth_widgets.dart';

/// Sends a Firebase password-reset email, then confirms it was sent.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});

  /// Carried over from the sign-in form so the user needn't retype it.
  final String? initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  late final _email = TextEditingController(text: widget.initialEmail ?? '');
  bool _submitted = false;
  bool _sending = false;
  AuthFailure? _failure;

  /// The address the link went to; non-null switches to the confirmation.
  String? _sentTo;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  String? get _emailError => Validators.email(_email.text);

  Future<void> _send() async {
    if (_sending) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitted = true;
      _failure = null;
    });
    if (_emailError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() => _sending = true);
    final email = _email.text.trim();
    final failure = await _request(email);
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (failure == null) {
        _sentTo = email;
      } else if (failure.kind != AuthErrorKind.busy) {
        _failure = failure;
        HapticFeedback.mediumImpact();
      }
    });
  }

  Future<AuthFailure?> _request(String email) async {
    try {
      await ref.read(authProvider.notifier).sendPasswordResetEmail(email);
      return null;
    } on AuthFailure catch (failure) {
      return failure;
    }
  }

  Future<bool> _resend() async {
    final email = _sentTo;
    if (email == null) return false;
    final failure = await _request(email);
    if (!mounted) return false;
    if (failure == null) {
      showToast(context, 'We sent another reset link to $email');
      return true;
    }
    if (failure.kind != AuthErrorKind.busy) {
      showToast(
        context,
        failure.message,
        icon: PhosphorIconsFill.warningCircle,
      );
    }
    return false;
  }

  void _backToSignIn() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.signInWith(_sentTo ?? _email.text));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [...previous, ?current],
        ),
        child: _sentTo == null ? _form() : _confirmation(_sentTo!),
      ),
    );
  }

  Widget _form() {
    final failure = _failure;
    final emailServerError = failure?.kind == AuthErrorKind.invalidEmail
        ? failure!.message
        : null;
    return Column(
      key: const ValueKey('form'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AuthIconBadge(icon: PhosphorIconsRegular.lockKey),
        const SizedBox(height: 22),
        Text('Forgot password?', style: AppTypography.h1),
        const SizedBox(height: 8),
        Text(
          'Enter the email you use for GrowLedger and we\'ll send you a link '
          'to choose a new password.',
          style: AppTypography.bodyMuted,
        ),
        const SizedBox(height: 28),
        AuthMessageBanner(
          message: emailServerError == null ? failure?.message : null,
        ),
        CustomTextField(
          label: 'Email address',
          hint: 'name@example.com',
          controller: _email,
          prefixIcon: PhosphorIconsRegular.envelopeSimple,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.send,
          autofillHints: const [AutofillHints.email],
          errorText: emailServerError ?? (_submitted ? _emailError : null),
          isValid: _email.text.isNotEmpty && _emailError == null,
          onChanged: (_) => setState(() => _failure = null),
          onSubmitted: (_) => _send(),
        ),
        const SizedBox(height: 26),
        PrimaryButton(
          label: 'Send reset link',
          loading: _sending,
          onPressed: _send,
        ),
        const SizedBox(height: 20),
        Center(
          child: TextAction(
            label: 'Back to sign in',
            onPressed: _sending ? null : _backToSignIn,
          ),
        ),
      ],
    );
  }

  Widget _confirmation(String email) {
    return Column(
      key: const ValueKey('sent'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AuthIconBadge(icon: PhosphorIconsRegular.paperPlaneTilt),
        const SizedBox(height: 22),
        Text('Check your email', style: AppTypography.h1),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'If an account exists for '),
              TextSpan(
                text: email,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const TextSpan(
                text:
                    ', a link to reset your password is on its way. It can '
                    'take a few minutes to arrive.',
              ),
            ],
          ),
          style: AppTypography.bodyMuted,
        ),
        const SizedBox(height: 22),
        const AuthMessageBanner(
          tone: AuthBannerTone.info,
          message:
              'Can\'t find it? Check your spam or promotions folder, or resend '
              'the link below.',
        ),
        const SizedBox(height: 6),
        PrimaryButton(label: 'Back to sign in', onPressed: _backToSignIn),
        const SizedBox(height: 12),
        ResendButton(
          label: 'Resend link',
          initialCooldown: const Duration(seconds: 60),
          onResend: _resend,
        ),
        const SizedBox(height: 18),
        Center(
          child: TextAction(
            label: 'Use a different email',
            onPressed: () => setState(() {
              _sentTo = null;
              _submitted = false;
            }),
          ),
        ),
      ],
    );
  }
}
