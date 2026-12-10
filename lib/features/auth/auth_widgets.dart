import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/layout/responsive.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_header.dart';

abstract final class Validators {
  static final _email = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');

  static String? name(String v) {
    final t = v.trim();
    if (t.isEmpty) return 'Please enter your full name';
    if (t.length < 3) return 'Name looks too short';
    if (t.length > 60) return 'Use 60 characters or fewer';
    if (RegExp(r'\d').hasMatch(t)) return 'Name shouldn\'t contain numbers';
    return null;
  }

  static String? email(String v) {
    final t = v.trim();
    if (t.isEmpty) return 'Please enter your email address';
    if (!_email.hasMatch(t)) {
      return 'Enter a valid email, e.g. name@example.com';
    }
    return null;
  }

  /// Pakistani mobile number without the +92 prefix: 3XXXXXXXXX
  static String? phone(String v) {
    final digits = v.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return 'Please enter your mobile number';
    if (!RegExp(r'^3\d{9}$').hasMatch(digits)) {
      return 'Use a 10-digit mobile number, e.g. 300 1234567';
    }
    return null;
  }

  /// A password for a new account.
  static String? newPassword(String v) {
    if (v.isEmpty) return 'Please create a password';
    if (v.length < 8) return 'Use at least 8 characters';
    if (v.length > 128) return 'Use 128 characters or fewer';
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
      return 'Include at least one letter and one number';
    }
    return null;
  }

  static String? confirmPassword(String password, String confirm) {
    if (confirm.isEmpty) return 'Please confirm your password';
    if (confirm != password) return 'Passwords don\'t match';
    return null;
  }

  /// The password of an existing account: only checked for presence, so
  /// accounts created under older rules can still sign in.
  static String? currentPassword(String v) =>
      v.isEmpty ? 'Please enter your password' : null;
}

/// Layout shared by every authentication screen: header, keyboard-aware
/// scrolling, a comfortable reading width on tablets and a gentle entrance.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.child,
    this.showBack = true,
    this.onBack,
  });

  final Widget child;
  final bool showBack;

  /// Defaults to going back, or to Welcome when there is nothing to go back to.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final gutter = Responsive.gutter(context);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              showBack: showBack,
              onBack:
                  onBack ??
                  () => context.canPop()
                      ? context.pop()
                      : context.go(Routes.welcome),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 24),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: Responsive.maxFormWidth,
                    ),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeOutCubic,
                      builder: (context, t, child) => Opacity(
                        opacity: t,
                        child: Transform.translate(
                          offset: Offset(0, 14 * (1 - t)),
                          child: child,
                        ),
                      ),
                      child: AutofillGroup(child: child),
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

enum AuthBannerTone { error, info }

/// Message shown above a form (sign-in failed, email sent…). Expands and
/// collapses smoothly so the form below never jumps.
class AuthMessageBanner extends StatelessWidget {
  const AuthMessageBanner({
    super.key,
    required this.message,
    this.tone = AuthBannerTone.error,
    this.actionLabel,
    this.onAction,
  });

  /// Nothing is shown while this is null.
  final String? message;
  final AuthBannerTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final error = tone == AuthBannerTone.error;
    final fg = error ? AppColors.error : AppColors.forest;
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: message == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Semantics(
                liveRegion: true,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
                  decoration: BoxDecoration(
                    color: error ? AppColors.errorSurface : AppColors.mint,
                    borderRadius: AppRadius.brMd,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        error
                            ? PhosphorIconsFill.warningCircle
                            : PhosphorIconsFill.info,
                        size: 20,
                        color: fg,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              message!,
                              style: AppTypography.body.copyWith(
                                color: error
                                    ? AppColors.textPrimary
                                    : AppColors.forest,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (actionLabel != null && onAction != null) ...[
                              const SizedBox(height: 6),
                              TextAction(
                                label: actionLabel!,
                                onPressed: onAction,
                                style: AppTypography.subtitle.copyWith(
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ],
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

/// Large icon in a soft mint disc, heading the reset and verify screens.
class AuthIconBadge extends StatelessWidget {
  const AuthIconBadge({super.key, required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      height: 76,
      decoration: const BoxDecoration(
        color: AppColors.mint,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 56,
        height: 56,
        decoration: const BoxDecoration(
          color: AppColors.lightGreen,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 28, color: AppColors.forest),
      ),
    );
  }
}

/// "────  or continue with  ────"
class OrDivider extends StatelessWidget {
  const OrDivider({super.key, this.label = 'or continue with'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(label, style: AppTypography.caption),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

class GoogleButton extends StatelessWidget {
  const GoogleButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;

  /// Null disables the button (e.g. while another request runs).
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return AppButton(
      label: label,
      variant: AppButtonVariant.secondary,
      loading: loading,
      leading: const Icon(
        PhosphorIconsBold.googleLogo,
        size: 20,
        color: AppColors.textPrimary,
      ),
      onPressed: onPressed,
    );
  }
}

/// "Resend email" button that waits [cooldown] between sends, counting down
/// on its label, so users can't flood their inbox (or hit Firebase limits).
class ResendButton extends StatefulWidget {
  const ResendButton({
    super.key,
    required this.onResend,
    this.label = 'Resend email',
    this.cooldown = const Duration(seconds: 60),
    this.initialCooldown = Duration.zero,
    this.enabled = true,
  });

  /// Sends the email; resolves to true if it was sent.
  final Future<bool> Function() onResend;
  final String label;
  final Duration cooldown;

  /// Time left before the first resend is allowed, e.g. when an email was
  /// sent moments ago.
  final Duration initialCooldown;
  final bool enabled;

  @override
  State<ResendButton> createState() => _ResendButtonState();
}

class _ResendButtonState extends State<ResendButton> {
  Timer? _timer;
  int _remaining = 0;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialCooldown > Duration.zero) {
      _startCooldown(widget.initialCooldown);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown(Duration length) {
    _timer?.cancel();
    _remaining = length.inSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _remaining--);
      if (_remaining <= 0) t.cancel();
    });
  }

  Future<void> _resend() async {
    if (_sending || _remaining > 0) return;
    setState(() => _sending = true);
    final sent = await widget.onResend();
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (sent) _startCooldown(widget.cooldown);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cooling = _remaining > 0;
    final clock =
        '${_remaining ~/ 60}:${(_remaining % 60).toString().padLeft(2, '0')}';
    return AppButton(
      label: cooling ? 'Resend in $clock' : widget.label,
      variant: AppButtonVariant.secondary,
      icon: PhosphorIconsRegular.paperPlaneTilt,
      loading: _sending,
      onPressed: widget.enabled && !cooling ? _resend : null,
    );
  }
}
