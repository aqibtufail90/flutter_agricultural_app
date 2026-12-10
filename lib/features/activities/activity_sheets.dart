import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_chips.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/cards/activity_card.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import '../farms/farm_widgets.dart';

Future<void> showAddActivitySheet(
  BuildContext context, {
  ActivityCategory? category,
}) async {
  if (farmWithFieldsOrExplain(context) == null) return;
  return showAppBottomSheet<void>(
    context: context,
    title: 'Record activity',
    subtitle: 'Plan a task or log work done in a field.',
    maxHeightFactor: 0.94,
    builder: (context) => _AddActivityForm(initialCategory: category),
  );
}

class _AddActivityForm extends ConsumerStatefulWidget {
  const _AddActivityForm({this.initialCategory});

  final ActivityCategory? initialCategory;

  @override
  ConsumerState<_AddActivityForm> createState() => _AddActivityFormState();
}

class _AddActivityFormState extends ConsumerState<_AddActivityForm> {
  final _title = TextEditingController();
  final _notes = TextEditingController();
  late ActivityCategory _category =
      widget.initialCategory ?? ActivityCategory.irrigation;
  // The sheet only opens when the working farm has fields.
  late final Farm _farm = ref.read(selectedFarmProvider)!;
  late String _field = _farm.fields.first.name;
  int _dayOffset = 0;
  int _slot = 1;
  bool _submitted = false;

  static const _slots = [
    ('Early', 7),
    ('Morning', 10),
    ('Afternoon', 15),
    ('Evening', 18),
  ];

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    setState(() => _submitted = true);
    if (_title.text.trim().length < 3) return;
    final base = Clock.now();
    final date = DateTime(
      base.year,
      base.month,
      base.day + _dayOffset,
      _slots[_slot].$2,
    );
    final farm = _farm;
    ref
        .read(activitiesProvider.notifier)
        .add(
          FarmActivity(
            id: newDocId(),
            title: _title.text.trim(),
            category: _category,
            farm: farm.name,
            field: _field,
            date: date,
            status: ActivityStatus.scheduled,
            notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          ),
        );
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Added to your schedule for ${Fmt.relativeDay(date, Clock.now()).toLowerCase()}.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final farm = _farm;
    final titleError = _title.text.trim().length < 3
        ? 'Give the activity a short title'
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomTextField(
          label: 'Activity',
          hint: 'e.g. First irrigation for wheat',
          controller: _title,
          prefixIcon: activityIcon(_category),
          textCapitalization: TextCapitalization.sentences,
          errorText: _submitted ? titleError : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 20),
        Text('Category', style: AppTypography.label),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in ActivityCategory.values)
              ChoicePill(
                label: c.label,
                icon: activityIcon(c),
                selected: _category == c,
                onTap: () => setState(() => _category = c),
              ),
          ],
        ),
        const SizedBox(height: 20),
        SelectField(
          label: 'Field · ${farm.name}',
          value: _field,
          icon: PhosphorIconsRegular.mapPin,
          options: [for (final f in farm.fields) f.name],
          optionSubtitle: (o) {
            final f = farm.fields.firstWhere((f) => f.name == o);
            return '${Fmt.acres(f.acres)} · ${f.crop?.name ?? f.stage ?? ''}';
          },
          onChanged: (v) => setState(() => _field = v),
        ),
        const SizedBox(height: 20),
        Text('Date', style: AppTypography.label),
        const SizedBox(height: 10),
        SizedBox(
          height: 68,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 14,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final d = Clock.now().add(Duration(days: i));
              final sel = i == _dayOffset;
              return Pressable(
                onTap: () => setState(() => _dayOffset = i),
                scale: 0.94,
                semanticLabel: Fmt.fullDate(d),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 54,
                  decoration: BoxDecoration(
                    color: sel ? AppColors.forest : Colors.white,
                    borderRadius: AppRadius.brMd,
                    border: Border.all(
                      color: sel ? AppColors.forest : AppColors.border,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        i == 0 ? 'Today' : Fmt.weekday(d),
                        style: AppTypography.micro.copyWith(
                          color: sel
                              ? AppColors.sprout
                              : AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${d.day}',
                        style: AppTypography.numberM.copyWith(
                          color: sel ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        Text('Time', style: AppTypography.label),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < _slots.length; i++) ...[
              Expanded(
                child: Pressable(
                  onTap: () => setState(() => _slot = i),
                  scale: 0.95,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: i == _slot ? AppColors.lightGreen : Colors.white,
                      borderRadius: AppRadius.brSm,
                      border: Border.all(
                        color: i == _slot
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          _slots[i].$1,
                          style: AppTypography.micro.copyWith(
                            color: i == _slot
                                ? AppColors.forest
                                : AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          Fmt.time(DateTime(2026, 1, 1, _slots[i].$2)),
                          style: AppTypography.label.copyWith(
                            fontSize: 12,
                            color: i == _slot
                                ? AppColors.forest
                                : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (i < _slots.length - 1) const SizedBox(width: 8),
            ],
          ],
        ),
        const SizedBox(height: 20),
        CustomTextField(
          label: 'Notes (optional)',
          hint: 'Quantities, workers, machinery…',
          controller: _notes,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 24),
        PrimaryButton(
          label: 'Add to schedule',
          icon: PhosphorIconsBold.calendarPlus,
          onPressed: _save,
        ),
      ],
    );
  }
}
