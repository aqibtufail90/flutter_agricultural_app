import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/brand.dart';
import '../../state/auth_state.dart';
import 'auth_widgets.dart';

enum _Pending { email, google }

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key, this.initialEmail});

  /// Pre-fills the email field, e.g. when coming from "Sign in instead".
  final String? initialEmail;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  late final _email = TextEditingController(text: widget.initialEmail ?? '');
  final _password = TextEditingController();
  bool _submitted = false;
  _Pending? _pending;
  AuthFailure? _failure;

  bool get _busy => _pending != null;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String? get _emailError => Validators.email(_email.text);
  String? get _passwordError => Validators.currentPassword(_password.text);

  /// Server-side problems with the email itself show under the field; all
  /// others in the banner above the form.
  String? get _emailServerError =>
      _failure?.kind == AuthErrorKind.invalidEmail ? _failure!.message : null;
  String? get _bannerMessage =>
      _failure == null || _failure!.kind == AuthErrorKind.invalidEmail
      ? null
      : _failure!.message;

  void _edited() => setState(() => _failure = null);

  Future<void> _signIn() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitted = true;
      _failure = null;
    });
    if (_emailError != null || _passwordError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    await _attempt(
      _Pending.email,
      () => ref
          .read(authProvider.notifier)
          .signInWithEmail(email: _email.text, password: _password.text),
    );
  }

  Future<void> _signInWithGoogle() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _failure = null);
    await _attempt(
      _Pending.google,
      () => ref.read(authProvider.notifier).signInWithGoogle(),
    );
  }

  /// On success the router takes the user on (to the app, or to email
  /// verification), so there's nothing to do here but show failures.
  Future<void> _attempt(_Pending kind, Future<void> Function() action) async {
    setState(() => _pending = kind);
    try {
      await action();
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      if (failure.kind == AuthErrorKind.cancelled ||
          failure.kind == AuthErrorKind.busy) {
        return;
      }
      HapticFeedback.mediumImpact();
      setState(() => _failure = failure);
    } finally {
      if (mounted) setState(() => _pending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final failure = _failure;
    final offerReset =
        failure?.kind == AuthErrorKind.invalidCredentials ||
        failure?.kind == AuthErrorKind.accountExistsWithDifferentMethod;

    return AuthScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const GrowLedgerMark(size: 52),
          const SizedBox(height: 22),
          Text('Welcome back', style: AppTypography.h1),
          const SizedBox(height: 8),
          Text(
            'Sign in to pick up where you left off on your farm.',
            style: AppTypography.bodyMuted,
          ),
          const SizedBox(height: 28),
          AuthMessageBanner(
            message: _bannerMessage,
            actionLabel: offerReset ? 'Reset your password' : null,
            onAction: offerReset
                ? () => context.push(Routes.forgotPasswordFor(_email.text))
                : null,
          ),
          CustomTextField(
            label: 'Email address',
            hint: 'name@example.com',
            controller: _email,
            prefixIcon: PhosphorIconsRegular.envelopeSimple,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email, AutofillHints.username],
            errorText: _emailServerError ?? (_submitted ? _emailError : null),
            isValid: _email.text.isNotEmpty && _emailError == null,
            onChanged: (_) => _edited(),
          ),
          const SizedBox(height: 18),
          PasswordField(
            controller: _password,
            textInputAction: TextInputAction.done,
            errorText: _submitted ? _passwordError : null,
            onChanged: (_) => _edited(),
            onSubmitted: (_) => _signIn(),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: TextAction(
              label: 'Forgot password?',
              onPressed: _busy
                  ? null
                  : () => context.push(Routes.forgotPasswordFor(_email.text)),
            ),
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            label: 'Sign In',
            loading: _pending == _Pending.email,
            onPressed: _pending == _Pending.google ? null : _signIn,
          ),
          const SizedBox(height: 24),
          const OrDivider(),
          const SizedBox(height: 20),
          GoogleButton(
            label: 'Continue with Google',
            loading: _pending == _Pending.google,
            onPressed: _pending == _Pending.email ? null : _signInWithGoogle,
          ),
          const SizedBox(height: 28),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Text('New to GrowLedger?', style: AppTypography.bodyMuted),
                TextAction(
                  label: 'Create account',
                  style: AppTypography.subtitle,
                  onPressed: _busy
                      ? null
                      : () => context.pushReplacement(Routes.signUp),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
