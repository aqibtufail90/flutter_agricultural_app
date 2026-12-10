import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../icons/phosphor_icons.dart';
import '../../layout/responsive.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_typography.dart';
import '../../utils/formatters.dart';
import '../app_buttons.dart';
import '../app_chips.dart';
import '../pressable.dart';
import 'premium_page.dart';

/// Full-screen form used for create/edit flows. It sits above the tab
/// shell (no bottom navigation), keeps its primary action pinned above the
/// keyboard, and limits the form to a comfortable reading width.
class FormPage extends StatelessWidget {
  const FormPage({
    super.key,
    required this.title,
    required this.children,
    required this.submitLabel,
    required this.onSubmit,
    this.subtitle,
    this.eyebrow,
    this.submitIcon = PhosphorIconsBold.check,
    this.loading = false,
    this.secondary,
  });

  final String title;
  final String? subtitle;
  final String? eyebrow;
  final List<Widget> children;
  final String submitLabel;
  final IconData submitIcon;
  final VoidCallback? onSubmit;
  final bool loading;

  /// Optional extra action shown beside the primary button (e.g. Delete).
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    final side = Responsive.sidePadding(
      context,
      maxWidth: Responsive.maxFormWidth,
    );
    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: StickyActionBar(
        child: Row(
          children: [
            if (secondary != null) ...[secondary!, const SizedBox(width: 12)],
            Expanded(
              child: PrimaryButton(
                label: submitLabel,
                icon: submitIcon,
                loading: loading,
                onPressed: onSubmit,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverAppBar(
              pinned: true,
              automaticallyImplyLeading: false,
              backgroundColor: AppColors.background,
              surfaceTintColor: Colors.transparent,
              toolbarHeight: 60,
              titleSpacing: 0,
              title: Padding(
                padding: EdgeInsets.symmetric(horizontal: side),
                child: Row(
                  children: [
                    CircleIconButton(
                      icon: PhosphorIconsBold.x,
                      tooltip: 'Close',
                      size: 42,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, 6, side, 0),
              sliver: SliverToBoxAdapter(
                child: PageTitle(
                  title: title,
                  subtitle: subtitle,
                  eyebrow: eyebrow,
                  compact: Responsive.isCompact(context),
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, 24, side, 32),
              sliver: SliverList(delegate: SliverChildListDelegate(children)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Groups related fields under a small heading.
class FormSection extends StatelessWidget {
  const FormSection({
    super.key,
    required this.title,
    required this.children,
    this.top = 8,
  });

  final String title;
  final List<Widget> children;
  final double top;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title.toUpperCase(), style: AppTypography.overline),
          const SizedBox(height: 12),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Field label used above custom controls.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(text, style: AppTypography.label),
  );
}

/// Large centred amount entry for money fields.
class AmountInput extends StatelessWidget {
  const AmountInput({
    super.key,
    required this.controller,
    required this.onChanged,
    this.label = 'Amount',
    this.prefix = 'Rs',
    this.error,
    this.accent = AppColors.textPrimary,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String label;
  final String prefix;
  final String? error;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.fast,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.brLg,
        border: Border.all(
          color: error != null ? AppColors.error : AppColors.border,
        ),
      ),
      child: Column(
        children: [
          Text(label, style: AppTypography.caption),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                prefix,
                style: AppTypography.numberM.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: IntrinsicWidth(
                  child: TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(9),
                    ],
                    style: AppTypography.numberXL.copyWith(color: accent),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: '0',
                      hintStyle: AppTypography.numberXL.copyWith(
                        color: AppColors.textTertiary,
                      ),
                      contentPadding: EdgeInsets.zero,
                    ),
                    onChanged: onChanged,
                  ),
                ),
              ),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: 4),
            Text(
              error!,
              style: AppTypography.caption.copyWith(color: AppColors.error),
            ),
          ],
        ],
      ),
    );
  }
}

/// Field-styled date selector that opens the themed date picker.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
  });

  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;

  Future<void> _pick(BuildContext context) async {
    final d = await showDatePicker(
      context: context,
      initialDate: value,
      firstDate: firstDate ?? DateTime(2018),
      lastDate: lastDate ?? DateTime(2030),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          datePickerTheme: DatePickerThemeData(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            headerBackgroundColor: AppColors.forest,
            headerForegroundColor: Colors.white,
            shape: const RoundedRectangleBorder(borderRadius: AppRadius.brXl),
            todayBorder: const BorderSide(color: AppColors.primary),
          ),
        ),
        child: child!,
      ),
    );
    if (d != null) onChanged(d);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label),
        Pressable(
          onTap: () => _pick(context),
          scale: 0.99,
          semanticLabel: '$label: ${Fmt.fullDate(value)}',
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: AppRadius.brMd,
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  PhosphorIconsRegular.calendarBlank,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    Fmt.fullDate(value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body,
                  ),
                ),
                const Icon(
                  PhosphorIconsBold.caretDown,
                  size: 14,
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

/// Field-styled time selector that opens the time picker.
class TimeField extends StatelessWidget {
  const TimeField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final TimeOfDay value;
  final ValueChanged<TimeOfDay> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label),
        Pressable(
          onTap: () async {
            final t = await showTimePicker(
              context: context,
              initialTime: value,
            );
            if (t != null) onChanged(t);
          },
          scale: 0.99,
          semanticLabel: '$label: ${value.format(context)}',
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: AppRadius.brMd,
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  PhosphorIconsRegular.clock,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(value.format(context), style: AppTypography.body),
                ),
                const Icon(
                  PhosphorIconsBold.caretDown,
                  size: 14,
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

/// − value + control for quantities.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.unit,
    this.min = 0,
    this.max = 100000,
    this.step = 1,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final String? unit;
  final double min;
  final double max;
  final double step;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, double next, String label) => Pressable(
      onTap: next < min || next > max ? null : () => onChanged(next),
      scale: 0.9,
      semanticLabel: label,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.mint,
          borderRadius: AppRadius.brSm,
        ),
        child: Icon(icon, size: 18, color: AppColors.forest),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.brMd,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          btn(PhosphorIconsBold.minus, value - step, 'Decrease'),
          Expanded(
            child: Column(
              children: [
                Text(Fmt.grouped(value), style: AppTypography.numberL),
                if (unit != null) Text(unit!, style: AppTypography.micro),
              ],
            ),
          ),
          btn(PhosphorIconsBold.plus, value + step, 'Increase'),
        ],
      ),
    );
  }
}

/// Wrap of selectable pills for small option sets.
class ChoiceWrap<T> extends StatelessWidget {
  const ChoiceWrap({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.labelOf,
    this.iconOf,
  });

  final List<T> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final String Function(T) labelOf;
  final IconData? Function(T)? iconOf;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in options)
          ChoicePill(
            label: labelOf(o),
            icon: iconOf?.call(o),
            selected: o == selected,
            onTap: () => onSelected(o),
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Feedback
// -----------------------------------------------------------------------------

/// Brief confirmation at the bottom of the screen.
void showToast(BuildContext context, String message, {IconData? icon}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              icon ?? PhosphorIconsFill.checkCircle,
              size: 18,
              color: AppColors.sprout,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

/// Asks the user to confirm an action. Resolves to true when confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
  IconData? icon,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0x660B2414),
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: destructive
                        ? AppColors.errorSurface
                        : AppColors.mint,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon ??
                        (destructive
                            ? PhosphorIconsRegular.trash
                            : PhosphorIconsRegular.question),
                    color: destructive ? AppColors.error : AppColors.forest,
                    size: 26,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(title, textAlign: TextAlign.center, style: AppTypography.h3),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: AppTypography.bodyMuted,
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Cancel',
                      variant: AppButtonVariant.secondary,
                      size: AppButtonSize.medium,
                      onPressed: () => Navigator.pop(context, false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _DialogConfirm(
                      label: confirmLabel,
                      destructive: destructive,
                      onPressed: () => Navigator.pop(context, true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return ok ?? false;
}

class _DialogConfirm extends StatelessWidget {
  const _DialogConfirm({
    required this.label,
    required this.destructive,
    required this.onPressed,
  });

  final String label;
  final bool destructive;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (!destructive) {
      return AppButton(
        label: label,
        size: AppButtonSize.medium,
        onPressed: onPressed,
      );
    }
    return Pressable(
      onTap: onPressed,
      semanticLabel: label,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.error,
          borderRadius: AppRadius.brMd,
        ),
        child: Text(
          label,
          style: AppTypography.button.copyWith(
            color: Colors.white,
            fontSize: 15,
          ),
        ),
      ),
    );
  }
}

/// Square, bordered icon-only button sized to sit beside a primary button.
class SquareIconButton extends StatelessWidget {
  const SquareIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.destructive = false,
    this.size = 56,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool destructive;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Pressable(
        onTap: onPressed,
        semanticLabel: tooltip,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: destructive ? AppColors.errorSurface : Colors.white,
            borderRadius: AppRadius.brMd,
            border: Border.all(
              color: destructive ? const Color(0xFFF6D0D0) : AppColors.border,
              width: 1.5,
            ),
          ),
          child: Icon(
            icon,
            size: 22,
            color: destructive ? AppColors.error : AppColors.forest,
          ),
        ),
      ),
    );
  }
}

/// Small status label + dot used in tables and lists.
class StatusDot extends StatelessWidget {
  const StatusDot({
    super.key,
    required this.label,
    this.tone = ChipTone.positive,
  });

  final String label;
  final ChipTone tone;

  @override
  Widget build(BuildContext context) =>
      StatusChip(label: label, tone: tone, dot: true, dense: true);
}
