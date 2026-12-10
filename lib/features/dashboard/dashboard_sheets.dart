import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_chips.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/premium/premium_form.dart';
import '../../data/catalog/catalog.dart';
import '../../data/catalog/categories.dart';
import '../../data/catalog/crop_stages.dart';
import '../../data/models/models.dart';
import '../../state/account_state.dart';
import '../../state/app_state.dart';
import '../../core/router/nav.dart';
import '../../core/router/routes.dart';
import '../farms/farm_widgets.dart';

// -----------------------------------------------------------------------------
// Farm selector
// -----------------------------------------------------------------------------
Future<void> showFarmSelector(BuildContext context) {
  return showAppBottomSheet<void>(
    context: context,
    title: 'Switch farm',
    subtitle: 'Choose which farm you\'re managing.',
    builder: (context) => const _FarmSelector(),
  );
}

class _FarmSelector extends ConsumerWidget {
  const _FarmSelector();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farms = ref.watch(farmsProvider);
    final selected = farms.indexWhere(
      (f) => f.id == ref.watch(selectedFarmProvider)?.id,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < farms.length; i++) ...[
          Pressable(
            onTap: () {
              ref.read(selectedFarmIdProvider.notifier).select(farms[i].id);
              Navigator.of(context).pop();
            },
            scale: 0.98,
            semanticLabel: farms[i].name,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: i == selected ? AppColors.mint : Colors.white,
                borderRadius: AppRadius.brLg,
                border: Border.all(
                  color: i == selected ? AppColors.primary : AppColors.border,
                  width: i == selected ? 1.6 : 1,
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    height: 64,
                    child: AppImage(
                      farms[i].coverImage,
                      borderRadius: AppRadius.brMd,
                      decodeWidth: 64,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(farms[i].name, style: AppTypography.title),
                        const SizedBox(height: 2),
                        Text(
                          '${farms[i].location} · ${Fmt.acres(farms[i].acres)}',
                          style: AppTypography.caption,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${farms[i].fields.length} fields · ${farms[i].activeCrops} active crops',
                          style: AppTypography.micro.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (i == selected)
                    const Icon(
                      PhosphorIconsFill.checkCircle,
                      color: AppColors.primary,
                      size: 24,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 6),
        AppButton(
          label: 'Add another farm',
          icon: PhosphorIconsBold.plus,
          variant: AppButtonVariant.tonal,
          onPressed: () {
            Navigator.of(context).pop();
            context.open(Routes.newFarm);
          },
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Add crop
// -----------------------------------------------------------------------------
Future<void> showAddCropSheet(BuildContext context) async {
  if (farmWithFieldsOrExplain(context) == null) return;
  return showAppBottomSheet<void>(
    context: context,
    title: 'Add a crop',
    subtitle: 'Start tracking a new crop cycle in one of your fields.',
    maxHeightFactor: 0.94,
    builder: (context) => const _AddCrop(),
  );
}

class _AddCrop extends ConsumerStatefulWidget {
  const _AddCrop();

  @override
  ConsumerState<_AddCrop> createState() => _AddCropState();
}

class _AddCropState extends ConsumerState<_AddCrop> {
  CropType _crop = Catalog.wheat;
  // The sheet only opens when the working farm has fields.
  late final Farm _farm = ref.read(selectedFarmProvider)!;
  late FieldPlot _field = _farm.fields.firstWhere(
    (f) => f.crop == null,
    orElse: () => _farm.fields.first,
  );
  final _variety = TextEditingController();
  final _yield = TextEditingController();
  final String _id = newDocId();
  DateTime _sown = Clock.today;
  DateTime? _harvest;
  bool _saving = false;

  DateTime get _harvestOn =>
      _harvest ?? _sown.add(Duration(days: CropStages.typicalDays(_crop.id)));

  @override
  void dispose() {
    _variety.dispose();
    _yield.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_harvestOn.isAfter(_sown)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('The harvest date must be after the sowing date.'),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final crop = ActiveCrop(
      id: _id,
      farmId: _farm.id,
      crop: _crop,
      variety: _variety.text.trim().isEmpty
          ? 'Not specified'
          : _variety.text.trim(),
      field: _field.name,
      acres: _field.acres,
      sownOn: _sown,
      harvestOn: _harvestOn,
      expectedYield: double.tryParse(_yield.text.trim()) ?? 0,
    );
    final saved = await ref.read(activeCropsProvider.notifier).add(crop);
    if (saved == null) {
      if (mounted) setState(() => _saving = false);
      return;
    }
    // The field now shows the crop growing in it.
    final farmRepo = ref.read(farmRepositoryProvider);
    final farm = ref.read(farmByIdProvider(_farm.id));
    if (farmRepo != null && farm != null) {
      final field = farm.fields.where((f) => f.id == _field.id).firstOrNull;
      if (field != null) {
        try {
          await farmRepo.upsertField(
            farm,
            field.copyWith(
              status: FieldStatus.growing,
              crop: _crop,
              stage: crop.stage,
              progress: crop.progress,
            ),
          );
        } on DataFailure catch (e) {
          reportWriteError(e);
        }
      }
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('${_crop.name} added to ${_field.name}.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final farm = _farm;
    final crops = Catalog.selectableCrops
        .where((c) => c.id != 'other')
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Crop', style: AppTypography.label),
        const SizedBox(height: 10),
        SizedBox(
          height: 96,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: crops.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final c = crops[i];
              final sel = c.id == _crop.id;
              return Pressable(
                onTap: () => setState(() {
                  _crop = c;
                  _harvest = null;
                }),
                scale: 0.94,
                semanticLabel: c.name,
                child: SizedBox(
                  width: 76,
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 64,
                        height: 64,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: sel ? AppColors.primary : Colors.transparent,
                            width: 2.4,
                          ),
                        ),
                        child: ClipOval(
                          child: CropImage(crop: c, decodeWidth: 64),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.micro.copyWith(
                          color: sel
                              ? AppColors.forest
                              : AppColors.textSecondary,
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
        SelectField(
          label: 'Field',
          value: _field.name,
          icon: PhosphorIconsRegular.mapPin,
          options: [for (final f in farm.fields) f.name],
          optionSubtitle: (o) {
            final f = farm.fields.firstWhere((f) => f.name == o);
            return f.crop == null
                ? '${Fmt.acres(f.acres)} · available'
                : '${Fmt.acres(f.acres)} · ${f.crop!.name} growing';
          },
          onChanged: (v) => setState(
            () => _field = farm.fields.firstWhere((f) => f.name == v),
          ),
        ),
        const SizedBox(height: 16),
        CustomTextField(
          label: 'Variety (optional)',
          hint: 'e.g. Akbar-2019',
          controller: _variety,
          prefixIcon: PhosphorIconsRegular.tag,
        ),
        const SizedBox(height: 16),
        DateField(
          label: 'Sown on',
          value: _sown,
          lastDate: Clock.today,
          onChanged: (d) => setState(() => _sown = d),
        ),
        const SizedBox(height: 16),
        DateField(
          label: 'Expected harvest',
          value: _harvestOn,
          firstDate: _sown.add(const Duration(days: 1)),
          lastDate: _sown.add(const Duration(days: 730)),
          onChanged: (d) => setState(() => _harvest = d),
        ),
        const SizedBox(height: 16),
        CustomTextField(
          label: 'Expected yield, maunds per acre (optional)',
          hint: 'e.g. 40',
          controller: _yield,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          prefixIcon: PhosphorIconsRegular.grains,
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.mint,
            borderRadius: AppRadius.brMd,
          ),
          child: Row(
            children: [
              const Icon(
                PhosphorIconsRegular.info,
                size: 18,
                color: AppColors.forest,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${_crop.name} on ${Fmt.acres(_field.acres)} · ${_harvestOn.difference(_sown).inDays} days to harvest',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.forest,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        PrimaryButton(
          label: 'Add crop',
          icon: PhosphorIconsBold.plant,
          loading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Add expense
// -----------------------------------------------------------------------------
Future<void> showAddExpenseSheet(BuildContext context) {
  return showAppBottomSheet<void>(
    context: context,
    title: 'Add expense',
    subtitle: 'Record money spent on your farm.',
    maxHeightFactor: 0.94,
    builder: (context) => const _AddExpense(),
  );
}

Future<void> showAddIncomeSheet(BuildContext context) {
  return showAppBottomSheet<void>(
    context: context,
    title: 'Add income',
    subtitle: 'Record a sale, subsidy or other money received.',
    maxHeightFactor: 0.94,
    builder: (context) => const _AddExpense(income: true),
  );
}

class _AddExpense extends ConsumerStatefulWidget {
  const _AddExpense({this.income = false});

  final bool income;

  @override
  ConsumerState<_AddExpense> createState() => _AddExpenseState();
}

class _AddExpenseState extends ConsumerState<_AddExpense> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  int _cat = 0;
  String _method = 'Cash';
  DateTime _date = Clock.today;
  String? _cropId;
  bool _submitted = false;

  /// Largest single amount accepted (Rs 10 billion): catches typing slips.
  static const _maxAmount = 10000000000;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  int get _value => int.tryParse(_amount.text.replaceAll(',', '')) ?? 0;

  static String _labelOf(ActiveCrop c) => '${c.crop.name} · ${c.field}';

  String _cropLabel(List<ActiveCrop> crops) {
    final c = crops.where((c) => c.id == _cropId).firstOrNull;
    return c == null ? 'Not for a crop' : _labelOf(c);
  }

  List<(String, IconData)> get _cats =>
      widget.income ? Categories.income : Categories.expense;

  void _save() {
    setState(() => _submitted = true);
    if (_value <= 0 || _value > _maxAmount) {
      HapticFeedback.mediumImpact();
      return;
    }
    final (label, icon) = _cats[_cat];
    ref
        .read(transactionsProvider.notifier)
        .add(
          Transaction(
            id: newDocId(),
            title: _note.text.trim().isEmpty ? label : _note.text.trim(),
            category: label,
            amount: widget.income ? _value : -_value,
            date: Clock.isSameDay(_date, Clock.today) ? Clock.now() : _date,
            icon: icon,
            method: _method,
            cropId: _cropId,
            field: _cropId == null
                ? null
                : ref
                      .read(activeCropsProvider)
                      .where((c) => c.id == _cropId)
                      .firstOrNull
                      ?.field,
          ),
        );
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            widget.income
                ? '${Fmt.rs(_value)} income recorded under $label.'
                : '${Fmt.rs(_value)} recorded under $label.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final crops = ref.watch(activeCropsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: AppRadius.brLg,
            border: Border.all(
              color: _submitted && _value <= 0
                  ? AppColors.error
                  : AppColors.border,
            ),
          ),
          child: Column(
            children: [
              Text('Amount', style: AppTypography.caption),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    'Rs',
                    style: AppTypography.numberM.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IntrinsicWidth(
                    child: TextField(
                      controller: _amount,
                      autofocus: false,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(9),
                      ],
                      style: AppTypography.numberXL,
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: '0',
                        hintStyle: AppTypography.numberXL.copyWith(
                          color: AppColors.textTertiary,
                        ),
                        contentPadding: EdgeInsets.zero,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              if (_submitted && _value <= 0) ...[
                const SizedBox(height: 4),
                Text(
                  'Enter an amount',
                  style: AppTypography.caption.copyWith(color: AppColors.error),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text('Category', style: AppTypography.label),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < _cats.length; i++)
              ChoicePill(
                label: _cats[i].$1,
                icon: _cats[i].$2,
                selected: _cat == i,
                onTap: () => setState(() => _cat = i),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          'Paid ${widget.income ? 'by' : 'with'}',
          style: AppTypography.label,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in Categories.paymentMethods)
              ChoicePill(
                label: m,
                selected: _method == m,
                onTap: () => setState(() => _method = m),
              ),
          ],
        ),
        const SizedBox(height: 18),
        DateField(
          label: 'Date',
          value: _date,
          lastDate: Clock.today,
          onChanged: (d) => setState(() => _date = d),
        ),
        if (crops.isNotEmpty) ...[
          const SizedBox(height: 16),
          SelectField(
            label: 'For crop (optional)',
            value: _cropLabel(crops),
            icon: PhosphorIconsRegular.plant,
            options: ['Not for a crop', for (final c in crops) _labelOf(c)],
            onChanged: (v) => setState(() {
              _cropId = crops.where((c) => _labelOf(c) == v).firstOrNull?.id;
            }),
          ),
        ],
        const SizedBox(height: 18),
        CustomTextField(
          label: 'Description (optional)',
          hint: widget.income
              ? 'e.g. 140 maunds maize to Rafhan'
              : 'e.g. 10 bags DAP from Sahiwal mandi',
          controller: _note,
          prefixIcon: PhosphorIconsRegular.notePencil,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 22),
        PrimaryButton(
          label: widget.income ? 'Save income' : 'Save expense',
          icon: PhosphorIconsBold.check,
          onPressed: _save,
        ),
      ],
    );
  }
}
