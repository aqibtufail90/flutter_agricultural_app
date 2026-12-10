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
import '../../state/auth_state.dart';
import 'auth_widgets.dart';
import 'legal_sheet.dart';

enum _Pending { email, google }

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _agreed = false;
  bool _submitted = false;
  _Pending? _pending;
  AuthFailure? _failure;

  bool get _busy => _pending != null;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  String? get _nameError => Validators.name(_name.text);
  String? get _emailError => Validators.email(_email.text);
  String? get _passwordError => Validators.newPassword(_password.text);
  String? get _confirmError =>
      Validators.confirmPassword(_password.text, _confirm.text);

  bool get _fieldsValid =>
      _nameError == null &&
      _emailError == null &&
      _passwordError == null &&
      _confirmError == null;

  /// Firebase errors about a specific field appear under that field.
  String? _serverError(AuthErrorKind kind) =>
      _failure?.kind == kind ? _failure!.message : null;

  String? get _bannerMessage => switch (_failure?.kind) {
    null || AuthErrorKind.invalidEmail || AuthErrorKind.weakPassword => null,
    AuthErrorKind.emailAlreadyInUse =>
      'Looks like you already have a GrowLedger account.',
    _ => _failure!.message,
  };

  void _edited() => setState(() => _failure = null);

  String? _err(String? e) => _submitted ? e : null;

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitted = true;
      _failure = null;
    });
    if (!_fieldsValid || !_agreed) {
      if (_fieldsValid && !_agreed) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Please accept the Terms and Privacy Policy to continue.',
              ),
            ),
          );
      }
      HapticFeedback.mediumImpact();
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final email = _email.text.trim();
    await _attempt(_Pending.email, () async {
      final verificationSent = await ref
          .read(authProvider.notifier)
          .signUpWithEmail(
            fullName: _name.text,
            email: email,
            password: _password.text,
          );
      // The router now shows the verify-email screen.
      if (!verificationSent) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Your account is ready, but we couldn\'t send the '
                'verification email. Tap "Resend email" to try again.',
              ),
            ),
          );
      }
    });
  }

  Future<void> _signUpWithGoogle() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _failure = null);
    await _attempt(
      _Pending.google,
      () => ref.read(authProvider.notifier).signInWithGoogle(),
    );
  }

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
    final emailTaken = _failure?.kind == AuthErrorKind.emailAlreadyInUse;

    return AuthScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Create your account', style: AppTypography.h1),
          const SizedBox(height: 8),
          Text(
            'Start managing your farm, crops and finances in minutes.',
            style: AppTypography.bodyMuted,
          ),
          const SizedBox(height: 28),
          AuthMessageBanner(
            message: _bannerMessage,
            actionLabel: emailTaken ? 'Sign in instead' : null,
            onAction: emailTaken
                ? () => context.pushReplacement(Routes.signInWith(_email.text))
                : null,
          ),
          CustomTextField(
            label: 'Full name',
            hint: 'e.g. Aqib Hussain',
            controller: _name,
            prefixIcon: PhosphorIconsRegular.user,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            errorText: _err(_nameError),
            isValid: _name.text.isNotEmpty && _nameError == null,
            onChanged: (_) => _edited(),
          ),
          const SizedBox(height: 18),
          CustomTextField(
            label: 'Email address',
            hint: 'name@example.com',
            controller: _email,
            prefixIcon: PhosphorIconsRegular.envelopeSimple,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            errorText:
                (emailTaken ? 'This email is already registered' : null) ??
                _serverError(AuthErrorKind.invalidEmail) ??
                _err(_emailError),
            isValid:
                _email.text.isNotEmpty && _emailError == null && !emailTaken,
            onChanged: (_) => _edited(),
          ),
          const SizedBox(height: 18),
          PasswordField(
            controller: _password,
            hint: 'Create a password',
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            errorText:
                _serverError(AuthErrorKind.weakPassword) ??
                _err(_passwordError),
            onChanged: (_) => _edited(),
          ),
          const SizedBox(height: 12),
          PasswordStrengthMeter(password: _password.text),
          const SizedBox(height: 18),
          PasswordField(
            controller: _confirm,
            label: 'Confirm password',
            hint: 'Re-enter your password',
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            errorText: _err(_confirmError),
            isValid: _confirm.text.isNotEmpty && _confirmError == null,
            onChanged: (_) => _edited(),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 18),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _agreed = !_agreed),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: _agreed,
                    onChanged: (v) => setState(() => _agreed = v ?? false),
                    side: BorderSide(
                      color: _submitted && !_agreed
                          ? AppColors.error
                          : AppColors.borderStrong,
                      width: 1.5,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: LegalLinksText(
                      prefix: 'I agree to GrowLedger\'s',
                      textAlign: TextAlign.start,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          PrimaryButton(
            label: 'Create Account',
            loading: _pending == _Pending.email,
            onPressed: _pending == _Pending.google ? null : _submit,
          ),
          const SizedBox(height: 24),
          const OrDivider(),
          const SizedBox(height: 20),
          GoogleButton(
            label: 'Sign up with Google',
            loading: _pending == _Pending.google,
            onPressed: _pending == _Pending.email ? null : _signUpWithGoogle,
          ),
          const SizedBox(height: 24),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Text(
                  'Already have an account?',
                  style: AppTypography.bodyMuted,
                ),
                TextAction(
                  label: 'Sign In',
                  style: AppTypography.subtitle,
                  onPressed: _busy
                      ? null
                      : () => context.pushReplacement(Routes.signIn),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
