import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../icons/phosphor_icons.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_shadows.dart';
import '../theme/app_typography.dart';
import 'app_bottom_sheet.dart';
import 'pressable.dart';

/// Labelled input with an animated focus ring, inline validation message
/// and an optional "valid" tick.
class CustomTextField extends StatefulWidget {
  const CustomTextField({
    super.key,
    this.label,
    this.hint,
    this.controller,
    this.prefixIcon,
    this.suffix,
    this.errorText,
    this.helperText,
    this.isValid = false,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    this.inputFormatters,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
    this.focusNode,
    this.enabled = true,
    this.readOnly = false,
    this.onTap,
    this.maxLines = 1,
    this.prefixText,
  });

  final String? label;
  final String? hint;
  final TextEditingController? controller;
  final IconData? prefixIcon;
  final Widget? suffix;
  final String? errorText;
  final String? helperText;
  final bool isValid;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final TextCapitalization textCapitalization;
  final FocusNode? focusNode;
  final bool enabled;
  final bool readOnly;
  final VoidCallback? onTap;
  final int maxLines;
  final String? prefixText;

  @override
  State<CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<CustomTextField> {
  late FocusNode _focus = widget.focusNode ?? FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(covariant CustomTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      _focus.removeListener(_onFocus);
      if (oldWidget.focusNode == null) _focus.dispose();
      _focus = widget.focusNode ?? FocusNode();
      _focus.addListener(_onFocus);
    }
  }

  void _onFocus() => setState(() => _focused = _focus.hasFocus);

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasError = widget.errorText != null;
    final borderColor = hasError
        ? AppColors.error
        : _focused
        ? AppColors.primary
        : AppColors.border;
    final iconColor = hasError
        ? AppColors.error
        : _focused
        ? AppColors.primary
        : AppColors.textSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null) ...[
          Text(widget.label!, style: AppTypography.label),
          const SizedBox(height: 8),
        ],
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          constraints: BoxConstraints(minHeight: widget.maxLines > 1 ? 96 : 56),
          decoration: BoxDecoration(
            color: widget.enabled ? AppColors.white : AppColors.surfaceMuted,
            borderRadius: AppRadius.brMd,
            border: Border.all(
              color: borderColor,
              width: _focused || hasError ? 1.6 : 1.2,
            ),
            boxShadow: _focused
                ? AppShadows.focusRing(
                    hasError ? AppColors.error : AppColors.fresh,
                  )
                : AppShadows.none,
          ),
          child: Row(
            crossAxisAlignment: widget.maxLines > 1
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              if (widget.prefixIcon != null)
                Padding(
                  padding: EdgeInsets.only(
                    left: 16,
                    top: widget.maxLines > 1 ? 16 : 0,
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      widget.prefixIcon,
                      key: ValueKey(iconColor),
                      size: 20,
                      color: iconColor,
                    ),
                  ),
                ),
              if (widget.prefixText != null)
                Padding(
                  padding: EdgeInsets.only(
                    left: widget.prefixIcon != null ? 12 : 16,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.prefixText!.trim(),
                        style: AppTypography.body.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 20,
                        margin: const EdgeInsets.only(left: 10),
                        color: AppColors.border,
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  enabled: widget.enabled,
                  readOnly: widget.readOnly,
                  onTap: widget.onTap,
                  obscureText: widget.obscureText,
                  obscuringCharacter: '•',
                  keyboardType: widget.keyboardType,
                  textInputAction: widget.textInputAction,
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmitted,
                  inputFormatters: widget.inputFormatters,
                  autofillHints: widget.autofillHints,
                  textCapitalization: widget.textCapitalization,
                  maxLines: widget.obscureText ? 1 : widget.maxLines,
                  style: AppTypography.body.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: widget.obscureText ? 2 : 0,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: widget.hint,
                    hintStyle: AppTypography.body.copyWith(
                      fontSize: 15,
                      color: AppColors.textTertiary,
                      letterSpacing: 0,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    contentPadding: EdgeInsets.fromLTRB(
                      widget.prefixIcon != null || widget.prefixText != null
                          ? 12
                          : 16,
                      17,
                      12,
                      17,
                    ),
                  ),
                ),
              ),
              if (widget.suffix != null)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: widget.suffix,
                )
              else
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  transitionBuilder: (child, a) =>
                      ScaleTransition(scale: a, child: child),
                  child: widget.isValid && !hasError
                      ? const Padding(
                          key: ValueKey('valid'),
                          padding: EdgeInsets.only(right: 16),
                          child: Icon(
                            PhosphorIconsFill.checkCircle,
                            size: 20,
                            color: AppColors.primary,
                          ),
                        )
                      : const SizedBox(key: ValueKey('none'), width: 4),
                ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          alignment: Alignment.topLeft,
          child: hasError
              ? Padding(
                  padding: const EdgeInsets.only(top: 8, left: 2),
                  child: Row(
                    children: [
                      const Icon(
                        PhosphorIconsFill.warningCircle,
                        size: 15,
                        color: AppColors.error,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          widget.errorText!,
                          style: AppTypography.caption.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : widget.helperText != null
              ? Padding(
                  padding: const EdgeInsets.only(top: 8, left: 2),
                  child: Text(widget.helperText!, style: AppTypography.caption),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// Password input with a show/hide toggle.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.label = 'Password',
    this.hint = 'Enter your password',
    this.errorText,
    this.isValid = false,
    this.onChanged,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints = const [AutofillHints.password],
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final String? errorText;
  final bool isValid;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String> autofillHints;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return CustomTextField(
      label: widget.label,
      hint: widget.hint,
      controller: widget.controller,
      prefixIcon: PhosphorIconsRegular.lockSimple,
      obscureText: _obscure,
      errorText: widget.errorText,
      onChanged: widget.onChanged,
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onSubmitted,
      autofillHints: widget.autofillHints,
      keyboardType: TextInputType.visiblePassword,
      suffix: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.isValid && widget.errorText == null)
            const Icon(
              PhosphorIconsFill.checkCircle,
              size: 20,
              color: AppColors.primary,
            ),
          IconButton(
            onPressed: () => setState(() => _obscure = !_obscure),
            tooltip: _obscure ? 'Show password' : 'Hide password',
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Icon(
                _obscure
                    ? PhosphorIconsRegular.eye
                    : PhosphorIconsRegular.eyeSlash,
                key: ValueKey(_obscure),
                size: 20,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum PasswordStrength {
  empty(0, '', AppColors.border),
  weak(1, 'Weak', AppColors.error),
  fair(2, 'Fair', AppColors.warning),
  good(3, 'Good', AppColors.fresh),
  strong(4, 'Strong', AppColors.primary);

  const PasswordStrength(this.level, this.label, this.color);
  final int level;
  final String label;
  final Color color;

  static PasswordStrength of(String p) {
    if (p.isEmpty) return PasswordStrength.empty;
    var score = 0;
    if (p.length >= 8) score++;
    if (p.length >= 12) score++;
    if (RegExp(r'[A-Z]').hasMatch(p) && RegExp(r'[a-z]').hasMatch(p)) score++;
    if (RegExp(r'\d').hasMatch(p)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) score++;
    if (p.length < 8) return PasswordStrength.weak;
    return switch (score) {
      <= 2 => PasswordStrength.fair,
      3 => PasswordStrength.good,
      _ => PasswordStrength.strong,
    };
  }
}

/// Four-segment animated strength bar with guidance text.
class PasswordStrengthMeter extends StatelessWidget {
  const PasswordStrengthMeter({super.key, required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    final s = PasswordStrength.of(password);
    final hint = switch (s) {
      PasswordStrength.empty =>
        'Use 8+ characters with a mix of letters, numbers & symbols.',
      PasswordStrength.weak => 'Too short — use at least 8 characters.',
      PasswordStrength.fair => 'Add numbers, symbols or uppercase letters.',
      PasswordStrength.good =>
        'Nice. A symbol or more length makes it stronger.',
      PasswordStrength.strong => 'Great — this is a strong password.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              Expanded(
                child: AnimatedContainer(
                  duration: Duration(milliseconds: 220 + i * 60),
                  curve: Curves.easeOut,
                  height: 5,
                  decoration: BoxDecoration(
                    color: i < s.level ? s.color : AppColors.border,
                    borderRadius: AppRadius.brPill,
                  ),
                ),
              ),
              if (i < 3) const SizedBox(width: 6),
            ],
            const SizedBox(width: 12),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: SizedBox(
                key: ValueKey(s),
                width: 48,
                child: Text(
                  s.label,
                  textAlign: TextAlign.right,
                  style: AppTypography.caption.copyWith(
                    color: s.color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(hint, style: AppTypography.caption),
      ],
    );
  }
}

/// A field-looking control that opens a searchable option sheet.
class SelectField extends StatelessWidget {
  const SelectField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.icon,
    this.hint = 'Select',
    this.sheetTitle,
    this.optionSubtitle,
  });

  final String label;
  final String? value;
  final List<String> options;
  final ValueChanged<String> onChanged;
  final IconData? icon;
  final String hint;
  final String? sheetTitle;
  final String? Function(String option)? optionSubtitle;

  Future<void> _open(BuildContext context) async {
    final result = await showAppBottomSheet<String>(
      context: context,
      title: sheetTitle ?? label,
      builder: (context) => OptionList(
        options: options,
        selected: value,
        subtitle: optionSubtitle,
      ),
    );
    if (result != null) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null && value!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppTypography.label),
        const SizedBox(height: 8),
        Pressable(
          onTap: () => _open(context),
          scale: 0.985,
          semanticLabel: '$label: ${value ?? hint}',
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadius.brMd,
              border: Border.all(color: AppColors.border, width: 1.2),
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: AppColors.textSecondary),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    hasValue ? value! : hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: hasValue
                          ? AppColors.textPrimary
                          : AppColors.textTertiary,
                    ),
                  ),
                ),
                const Icon(
                  PhosphorIconsRegular.caretDown,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// List of options used inside bottom sheets. Pops with the chosen value.
class OptionList extends StatelessWidget {
  const OptionList({
    super.key,
    required this.options,
    this.selected,
    this.subtitle,
  });

  final List<String> options;
  final String? selected;
  final String? Function(String option)? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final o in options)
          Pressable(
            onTap: () => Navigator.of(context).pop(o),
            scale: 0.98,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: o == selected ? AppColors.mint : Colors.transparent,
                borderRadius: AppRadius.brMd,
                border: Border.all(
                  color: o == selected ? AppColors.sprout : Colors.transparent,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          o,
                          style: AppTypography.subtitle.copyWith(
                            fontSize: 15,
                            color: o == selected
                                ? AppColors.forest
                                : AppColors.textPrimary,
                          ),
                        ),
                        if (subtitle?.call(o) != null) ...[
                          const SizedBox(height: 2),
                          Text(subtitle!(o)!, style: AppTypography.caption),
                        ],
                      ],
                    ),
                  ),
                  if (o == selected)
                    const Icon(
                      PhosphorIconsFill.checkCircle,
                      color: AppColors.primary,
                      size: 22,
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
