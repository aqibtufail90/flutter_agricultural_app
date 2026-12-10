import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../data/catalog/catalog.dart';
import '../../data/location/location_service.dart';
import '../../data/models/models.dart';
import '../../state/account_state.dart';
import '../../state/app_state.dart';
import 'farm_widgets.dart';

const _irrigationOptions = [
  'Canal',
  'Tubewell',
  'Canal + Tubewell',
  'Drip',
  'Rain-fed',
];
const _soilOptions = ['Loam', 'Clay loam', 'Sandy loam', 'Clay', 'Silt loam'];

String _norm(String s) =>
    s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Add a farm, or edit one when [farmId] is given.
class FarmFormScreen extends ConsumerWidget {
  const FarmFormScreen({super.key, this.farmId});

  final String? farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = farmId;
    if (id == null) return const _FarmForm(existing: null);
    // Read once: the form edits a snapshot and doesn't reset while typing.
    final farm = ref.watch(farmByIdProvider(id).select((f) => f != null));
    if (!farm) return const FarmUnavailablePage();
    return _FarmForm(existing: ref.read(farmByIdProvider(id)));
  }
}

class _FarmForm extends ConsumerStatefulWidget {
  const _FarmForm({required this.existing});

  final Farm? existing;

  @override
  ConsumerState<_FarmForm> createState() => _FarmFormState();
}

class _FarmFormState extends ConsumerState<_FarmForm> {
  late final Farm? _existing = widget.existing;
  late final _name = TextEditingController(text: _existing?.name);
  late final _location = TextEditingController(text: _existing?.location);
  late final _acres = TextEditingController(
    text: _existing == null ? '' : Fmt.grouped(_existing.acres),
  );
  late String _irrigation = _existing?.irrigation.isNotEmpty == true
      ? _existing!.irrigation
      : 'Canal + Tubewell';
  late String _soil = _existing?.soil.isNotEmpty == true
      ? _existing!.soil
      : 'Loam';
  late String _cover = _existing?.coverImage ?? Catalog.farmCovers.first;
  late double? _lat = _existing?.lat;
  late double? _lng = _existing?.lng;
  bool _locating = false;
  bool _submitted = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _location.dispose();
    _acres.dispose();
    super.dispose();
  }

  double get _acreValue =>
      double.tryParse(_acres.text.replaceAll(',', '').trim()) ?? 0;

  String? get _nameError {
    if (_name.text.trim().length < 3) {
      return 'Enter a farm name (3+ characters)';
    }
    final taken = ref
        .read(farmsProvider)
        .any(
          (f) => f.id != _existing?.id && _norm(f.name) == _norm(_name.text),
        );
    return taken ? 'You already have a farm with this name' : null;
  }

  String? get _locationError =>
      _location.text.trim().isEmpty ? 'Where is the farm?' : null;

  String? get _acresError {
    final v = _acreValue;
    if (v <= 0) return 'Enter the total area in acres';
    if (v > 1000000) return 'That area looks too large';
    final mapped = _existing?.mappedAcres ?? 0;
    if (v + 0.01 < mapped) {
      return 'Fields on this farm already cover ${Fmt.acres(mapped)}';
    }
    return null;
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    final service = ref.read(locationServiceProvider);
    try {
      final fix = await service.current();
      if (!mounted) return;
      setState(() {
        _lat = fix.lat;
        _lng = fix.lng;
        if (fix.label != null) _location.text = fix.label!;
      });
    } on LocationFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(e.message),
            action: e.canOpenSettings
                ? SnackBarAction(
                    label: 'Settings',
                    onPressed: () => service.openSettings(e),
                  )
                : null,
          ),
        );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _submitted = true);
    if (_nameError != null || _locationError != null || _acresError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() => _saving = true);
    final repo = ref.read(farmRepositoryProvider);
    final existing = _existing == null
        ? null
        // Keep fields added elsewhere since this form opened.
        : (ref.read(farmByIdProvider(_existing.id)) ?? _existing);
    final outcome = await saveWithFeedback(context, () {
      final r = repo.orSignedOut;
      if (existing == null) {
        return r.add(
          Farm(
            id: r.newId(),
            name: _name.text.trim(),
            location: _location.text.trim(),
            acres: _acreValue,
            coverImage: _cover,
            fields: const [],
            irrigation: _irrigation,
            soil: _soil,
            lat: _lat,
            lng: _lng,
          ),
        );
      }
      return r.update(
        existing.copyWith(
          name: _name.text.trim(),
          location: _location.text.trim(),
          acres: _acreValue,
          coverImage: _cover,
          irrigation: _irrigation,
          soil: _soil,
          lat: _lat,
          lng: _lng,
          clearPosition: _lat == null,
        ),
      );
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (outcome == null) return;
    final messenger = ScaffoldMessenger.of(context);
    context.closeOr(Routes.farms);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          savedMessage(
            outcome,
            _existing == null
                ? '${_name.text.trim()} added to your farms.'
                : 'Farm details saved.',
          ),
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final farm = _existing!;
    final ok = await confirmAction(
      context,
      title: 'Remove ${farm.name}?',
      message:
          'The farm and its ${farm.fields.length} mapped fields are deleted for everyone with access. This can\'t be undone.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    final repo = ref.read(farmRepositoryProvider);
    final outcome = await saveWithFeedback(
      context,
      () => repo.orSignedOut.delete(farm.id),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (outcome == null) return;
    context.go(Routes.farms);
    showToast(context, savedMessage(outcome, 'Farm removed.'));
  }

  @override
  Widget build(BuildContext context) {
    final canDelete = _existing != null && ref.watch(farmsProvider).length > 1;
    return FormPage(
      eyebrow: _existing == null ? 'New farm' : 'Edit farm',
      title: _existing == null ? 'Add a farm' : _existing.name,
      subtitle: _existing == null
          ? 'Add the basics now — you can map fields next.'
          : 'Update this farm\'s details.',
      submitLabel: _existing == null ? 'Add farm' : 'Save changes',
      loading: _saving,
      onSubmit: _save,
      secondary: canDelete
          ? SquareIconButton(
              icon: PhosphorIconsRegular.trash,
              tooltip: 'Delete',
              destructive: true,
              onPressed: _saving ? null : _delete,
            )
          : null,
      children: [
        FormSection(
          title: 'Farm details',
          children: [
            CustomTextField(
              label: 'Farm name',
              hint: 'e.g. Green Valley Farm',
              controller: _name,
              prefixIcon: PhosphorIconsRegular.barn,
              textCapitalization: TextCapitalization.words,
              errorText: _submitted ? _nameError : null,
              onChanged: (_) => setState(() {}),
            ),
            CustomTextField(
              label: 'Location',
              hint: 'Village, district, province',
              controller: _location,
              prefixIcon: PhosphorIconsRegular.mapPin,
              textCapitalization: TextCapitalization.words,
              errorText: _submitted ? _locationError : null,
              onChanged: (_) => setState(() {}),
            ),
            _GpsRow(
              lat: _lat,
              lng: _lng,
              locating: _locating,
              onLocate: _locate,
              onClear: () => setState(() {
                _lat = null;
                _lng = null;
              }),
            ),
            CustomTextField(
              label: 'Total area',
              hint: '0',
              controller: _acres,
              prefixIcon: PhosphorIconsRegular.ruler,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              suffix: Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Text('acres', style: AppTypography.caption),
              ),
              errorText: _submitted ? _acresError : null,
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
        FormSection(
          title: 'Land & water',
          children: [
            const FieldLabel('Irrigation source'),
            ChoiceWrap<String>(
              options: {..._irrigationOptions, _irrigation}.toList(),
              selected: _irrigation,
              labelOf: (s) => s,
              onSelected: (s) => setState(() => _irrigation = s),
            ),
            const SizedBox(height: 6),
            const FieldLabel('Soil type'),
            ChoiceWrap<String>(
              options: {..._soilOptions, _soil}.toList(),
              selected: _soil,
              labelOf: (s) => s,
              onSelected: (s) => setState(() => _soil = s),
            ),
          ],
        ),
        FormSection(
          title: 'Cover photo',
          children: [
            ResponsiveGrid(
              minItemWidth: 96,
              minColumns: 3,
              maxColumns: 6,
              spacing: 10,
              children: [
                for (final c in Catalog.farmCovers)
                  Pressable(
                    onTap: () => setState(() => _cover = c),
                    scale: 0.95,
                    semanticLabel: 'Cover photo',
                    child: AspectRatio(
                      aspectRatio: 1.25,
                      child: AnimatedContainer(
                        duration: AppMotion.fast,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.brMd,
                          border: Border.all(
                            color: c == _cover
                                ? AppColors.primary
                                : Colors.transparent,
                            width: 2.4,
                          ),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            AppImage(
                              c,
                              borderRadius: AppRadius.brSm,
                              decodeWidth: 120,
                            ),
                            if (c == _cover)
                              const Positioned(
                                right: 6,
                                top: 6,
                                child: SelectionIndicator(
                                  selected: true,
                                  style: SelectionCheck.check,
                                  size: 20,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// The farm's saved GPS position, with buttons to capture or clear it.
class _GpsRow extends StatelessWidget {
  const _GpsRow({
    required this.lat,
    required this.lng,
    required this.locating,
    required this.onLocate,
    required this.onClear,
  });

  final double? lat;
  final double? lng;
  final bool locating;
  final VoidCallback onLocate;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final has = lat != null && lng != null;
    return Row(
      children: [
        Icon(
          has ? PhosphorIconsFill.crosshair : PhosphorIconsRegular.crosshair,
          size: 18,
          color: has ? AppColors.primary : AppColors.textTertiary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            has
                ? 'GPS ${lat!.toStringAsFixed(4)}, ${lng!.toStringAsFixed(4)}'
                : 'No GPS position — needed for local weather',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption,
          ),
        ),
        if (has && !locating) TextAction(label: 'Clear', onPressed: onClear),
        const SizedBox(width: 4),
        locating
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : TextAction(
                label: has ? 'Update' : 'Use my location',
                onPressed: onLocate,
              ),
      ],
    );
  }
}

/// Add a field to a farm, or edit one when [fieldId] is given.
class FieldFormScreen extends ConsumerWidget {
  const FieldFormScreen({super.key, required this.farmId, this.fieldId});

  final String farmId;
  final String? fieldId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final found = ref.watch(
      farmByIdProvider(farmId).select(
        (f) =>
            f != null &&
            (fieldId == null || f.fields.any((x) => x.id == fieldId)),
      ),
    );
    if (!found) {
      return FarmUnavailablePage(what: fieldId == null ? 'farm' : 'field');
    }
    final farm = ref.read(farmByIdProvider(farmId))!;
    return _FieldForm(
      farm: farm,
      existing: fieldId == null
          ? null
          : farm.fields.firstWhere((f) => f.id == fieldId),
    );
  }
}

class _FieldForm extends ConsumerStatefulWidget {
  const _FieldForm({required this.farm, required this.existing});

  final Farm farm;
  final FieldPlot? existing;

  @override
  ConsumerState<_FieldForm> createState() => _FieldFormState();
}

class _FieldFormState extends ConsumerState<_FieldForm> {
  late final FieldPlot? _existing = widget.existing;
  late final _name = TextEditingController(text: _existing?.name);
  late final _acres = TextEditingController(
    text: _existing == null ? '' : Fmt.grouped(_existing.acres),
  );
  late final _stage = TextEditingController(text: _existing?.stage);
  late FieldStatus _status = _existing?.status ?? FieldStatus.preparing;
  late CropType? _crop = _existing?.crop;
  bool _submitted = false;
  bool _saving = false;

  /// The farm as it is now (it may have changed since the form opened).
  Farm get _farm => ref.read(farmByIdProvider(widget.farm.id)) ?? widget.farm;

  @override
  void dispose() {
    _name.dispose();
    _acres.dispose();
    _stage.dispose();
    super.dispose();
  }

  double get _acreValue =>
      double.tryParse(_acres.text.replaceAll(',', '').trim()) ?? 0;

  String? get _nameError {
    if (_name.text.trim().length < 2) return 'Give the field a name';
    final taken = _farm.fields.any(
      (f) => f.id != _existing?.id && _norm(f.name) == _norm(_name.text),
    );
    return taken ? '${_farm.name} already has a field with this name' : null;
  }

  String? get _acresError {
    if (_acreValue <= 0) return 'Enter the field area';
    final farm = _farm;
    final others = farm.fields
        .where((f) => f.id != _existing?.id)
        .fold<double>(0, (a, f) => a + f.acres);
    if (others + _acreValue > farm.acres + 0.01) {
      return 'Only ${Fmt.acres(farm.acres - others)} left unmapped on this farm';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _submitted = true);
    if (_nameError != null || _acresError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() => _saving = true);
    final repo = ref.read(farmRepositoryProvider);
    final farm = _farm;
    final field = FieldPlot(
      id: _existing?.id ?? repo.orSignedOut.newId(),
      name: _name.text.trim(),
      acres: _acreValue,
      status: _status,
      crop: _crop,
      stage: _crop == null || _stage.text.trim().isEmpty
          ? null
          : _stage.text.trim(),
      progress: _crop == null ? 0 : (_existing?.progress ?? 0),
    );
    final outcome = await saveWithFeedback(
      context,
      () => repo.orSignedOut.upsertField(farm, field),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (outcome == null) return;
    final messenger = ScaffoldMessenger.of(context);
    context.closeOr(Routes.farm(farm.id));
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          savedMessage(
            outcome,
            _existing == null
                ? '${field.name} added to ${farm.name}.'
                : 'Field saved.',
          ),
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final ok = await confirmAction(
      context,
      title: 'Remove ${_existing!.name}?',
      message: 'The field is removed from the farm map.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    final farm = _farm;
    final repo = ref.read(farmRepositoryProvider);
    final outcome = await saveWithFeedback(
      context,
      () => repo.orSignedOut.removeField(farm, _existing.id),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (outcome == null) return;
    context.go(Routes.farm(farm.id));
    showToast(context, savedMessage(outcome, 'Field removed.'));
  }

  @override
  Widget build(BuildContext context) {
    final farm = ref.watch(farmByIdProvider(widget.farm.id)) ?? widget.farm;
    final crops = Catalog.selectableCrops.where((c) => c.id != 'other');
    return FormPage(
      eyebrow: farm.name,
      title: _existing == null ? 'Add a field' : 'Edit ${_existing.name}',
      subtitle: 'Fields help you plan work and see costs per block.',
      submitLabel: _existing == null ? 'Add field' : 'Save field',
      loading: _saving,
      onSubmit: _save,
      secondary: _existing == null
          ? null
          : SquareIconButton(
              icon: PhosphorIconsRegular.trash,
              tooltip: 'Delete',
              destructive: true,
              onPressed: _saving ? null : _delete,
            ),
      children: [
        FormSection(
          title: 'Field',
          children: [
            CustomTextField(
              label: 'Field name',
              hint: 'e.g. North Block',
              controller: _name,
              prefixIcon: PhosphorIconsRegular.polygon,
              textCapitalization: TextCapitalization.words,
              errorText: _submitted ? _nameError : null,
              onChanged: (_) => setState(() {}),
            ),
            CustomTextField(
              label: 'Area',
              hint: '0',
              controller: _acres,
              prefixIcon: PhosphorIconsRegular.ruler,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              suffix: Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Text('acres', style: AppTypography.caption),
              ),
              helperText:
                  '${Fmt.acres(farm.acres - farm.mappedAcres + (_existing?.acres ?? 0))} unmapped on ${farm.name}',
              errorText: _submitted ? _acresError : null,
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
        FormSection(
          title: 'Status',
          children: [
            ChoiceWrap<FieldStatus>(
              options: FieldStatus.values,
              selected: _status,
              labelOf: fieldStatusLabel,
              onSelected: (s) => setState(() => _status = s),
            ),
          ],
        ),
        FormSection(
          title: 'Crop (optional)',
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoicePill(
                  label: 'No crop',
                  selected: _crop == null,
                  onTap: () => setState(() => _crop = null),
                ),
                for (final c in crops)
                  ChoicePill(
                    label: c.name,
                    selected: _crop?.id == c.id,
                    onTap: () => setState(() {
                      _crop = c;
                      if (_status == FieldStatus.fallow ||
                          _status == FieldStatus.preparing) {
                        _status = FieldStatus.growing;
                      }
                    }),
                  ),
              ],
            ),
            if (_crop != null)
              CustomTextField(
                label: 'Current stage (optional)',
                hint: 'e.g. Tillering',
                controller: _stage,
                prefixIcon: PhosphorIconsRegular.leaf,
                textCapitalization: TextCapitalization.sentences,
              ),
          ],
        ),
      ],
    );
  }
}
