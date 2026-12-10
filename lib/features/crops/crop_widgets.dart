import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui.dart';
import '../../data/catalog/crop_stages.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import '../../state/modules_state.dart';

/// The user's most recent sale of a crop type (from their own harvest
/// records), or null if they have never recorded one.
final lastSaleProvider = Provider.family<HarvestRecord?, String>((
  ref,
  cropType,
) {
  HarvestRecord? latest;
  for (final h in ref.watch(harvestsProvider)) {
    if (h.crop.id != cropType || h.pricePerUnit <= 0) continue;
    if (latest == null || h.date.isAfter(latest.date)) latest = h;
  }
  return latest;
});

/// Price used for projections: what the user last sold this crop for.
int? projectionPrice(WidgetRef ref, ActiveCrop c) =>
    ref.watch(lastSaleProvider(c.crop.id))?.pricePerUnit;

/// Expected yield × area × last sale price; null when either the expected
/// yield or a sale price is unknown (no guessing).
int? projectedRevenue(WidgetRef ref, ActiveCrop c) {
  final price = projectionPrice(ref, c);
  if (price == null || c.expectedYield <= 0) return null;
  return (c.expectedYield * c.acres * price).round();
}

/// Money recorded against a crop (see [ActiveCropsNotifier]).
final cropTransactionsProvider = Provider.family<List<Transaction>, String>((
  ref,
  cropId,
) {
  final c = ref
      .watch(activeCropsProvider)
      .where((c) => c.id == cropId)
      .firstOrNull;
  if (c == null) return const [];
  return [
    for (final t in ref.watch(transactionsProvider))
      if (ActiveCropsNotifier.isFor(t, c)) t,
  ];
});

/// List row for a crop in the ground.
class CropListTile extends StatelessWidget {
  const CropListTile({super.key, required this.crop, this.onTap});

  final ActiveCrop crop;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final soon = crop.daysToHarvest <= 30;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: CropImage(
              crop: crop.crop,
              borderRadius: AppRadius.brMd,
              decodeWidth: 64,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        crop.crop.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.subtitle.copyWith(fontSize: 15),
                      ),
                    ),
                    StatusChip(
                      label: crop.stage,
                      tone: soon ? ChipTone.warning : ChipTone.active,
                      dot: true,
                      dense: true,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${crop.field} · ${Fmt.acres(crop.acres)} · ${crop.variety}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: AnimatedProgressBar(
                        value: crop.progress,
                        height: 5,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      soon
                          ? '${crop.daysToHarvest}d to harvest'
                          : Fmt.percent(crop.progress),
                      style: AppTypography.micro.copyWith(
                        color: soon
                            ? AppColors.warningText
                            : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal stage stepper for a crop.
class StageStepper extends StatelessWidget {
  const StageStepper({super.key, required this.crop});

  final ActiveCrop crop;

  @override
  Widget build(BuildContext context) {
    final stages = CropStages.stagesFor(crop.crop.id);
    final current = CropStages.currentStage(crop);
    return SizedBox(
      height: 74,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: stages.length,
        itemBuilder: (context, i) {
          final done = i < current;
          final now = i == current;
          return SizedBox(
            width: 92,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: done
                            ? AppColors.forest
                            : (now
                                  ? AppColors.lightGreen
                                  : AppColors.surfaceMuted),
                        shape: BoxShape.circle,
                        border: now
                            ? Border.all(color: AppColors.primary, width: 2)
                            : null,
                      ),
                      child: Icon(
                        done ? PhosphorIconsBold.check : stages[i].icon,
                        size: 13,
                        color: done
                            ? Colors.white
                            : (now ? AppColors.forest : AppColors.textTertiary),
                      ),
                    ),
                    if (i < stages.length - 1)
                      Expanded(
                        child: Container(
                          height: 2,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          color: done ? AppColors.primary : AppColors.border,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  stages[i].name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.micro.copyWith(
                    color: now ? AppColors.forest : AppColors.textSecondary,
                    fontWeight: now ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
                Text(
                  'Day ${stages[i].startDay}',
                  style: AppTypography.micro.copyWith(
                    color: AppColors.textTertiary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Row for a recorded harvest.
class HarvestTile extends StatelessWidget {
  const HarvestTile({super.key, required this.harvest, this.onTap});

  final HarvestRecord harvest;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return PremiumListTile(
      leading: ClipOval(
        child: SizedBox(
          width: 42,
          height: 42,
          child: CropImage(crop: harvest.crop, decodeWidth: 42),
        ),
      ),
      title: '${harvest.crop.name} · ${harvest.field}',
      subtitle:
          '${Fmt.grouped(harvest.quantity)} ${harvest.unit} · ${harvest.buyer}',
      value: Fmt.rsCompact(harvest.value),
      valueColor: AppColors.primary,
      caption: Fmt.dayMonth(harvest.date),
      onTap: onTap,
    );
  }
}

// -----------------------------------------------------------------------------
// Record harvest
// -----------------------------------------------------------------------------
Future<void> showRecordHarvestSheet(
  BuildContext context, {
  ActiveCrop? crop,
}) async {
  if (crop == null &&
      ProviderScope.containerOf(context).read(activeCropsProvider).isEmpty) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Add a crop first, then record its harvest.'),
        ),
      );
    return;
  }
  return showAppBottomSheet<void>(
    context: context,
    title: 'Record harvest',
    subtitle: 'Log what you picked or cut, and what it sold for.',
    maxHeightFactor: 0.94,
    builder: (context) => _RecordHarvest(initial: crop),
  );
}

class _RecordHarvest extends ConsumerStatefulWidget {
  const _RecordHarvest({this.initial});

  final ActiveCrop? initial;

  @override
  ConsumerState<_RecordHarvest> createState() => _RecordHarvestState();
}

class _RecordHarvestState extends ConsumerState<_RecordHarvest> {
  late ActiveCrop _crop = widget.initial ?? ref.read(activeCropsProvider).first;
  final _qty = TextEditingController();
  late final _price = TextEditingController(text: _lastPrice(_crop));
  final _buyer = TextEditingController();
  final String _id = newDocId();
  DateTime _date = Clock.today;
  bool _submitted = false;
  bool _saving = false;

  /// The price the user last sold this crop for, as a starting value.
  String _lastPrice(ActiveCrop c) {
    final p = ref.read(lastSaleProvider(c.crop.id))?.pricePerUnit;
    return p == null ? '' : '$p';
  }

  @override
  void dispose() {
    _qty.dispose();
    _price.dispose();
    _buyer.dispose();
    super.dispose();
  }

  String get _unit => _crop.yieldUnit.split('/').first;
  String get _unitOne =>
      _unit.endsWith('s') ? _unit.substring(0, _unit.length - 1) : _unit;
  double get _q => double.tryParse(_qty.text.trim()) ?? 0;
  int get _p => int.tryParse(_price.text.trim()) ?? 0;

  Future<void> _save() async {
    setState(() => _submitted = true);
    if (_q <= 0 || _p <= 0) {
      HapticFeedback.mediumImpact();
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    final buyer = _buyer.text.trim().isEmpty
        ? 'Local market'
        : _buyer.text.trim();
    final date = Clock.isSameDay(_date, Clock.today) ? Clock.now() : _date;
    final h = HarvestRecord(
      id: _id,
      crop: _crop.crop,
      cropId: _crop.id,
      field: _crop.field,
      date: date,
      quantity: _q,
      unit: _unit,
      pricePerUnit: _p,
      buyer: buyer,
    );
    // The harvest and its sale are saved together, or not at all.
    final saved = await ref.read(dataWriterProvider).batch((b) {
      b.add(harvestsData, h);
      b.add(
        transactionsData,
        Transaction(
          id: 'sale-$_id',
          title: '${_crop.crop.name} — ${Fmt.grouped(_q)} $_unit',
          category: 'Crop sale',
          amount: h.value,
          date: date,
          icon: PhosphorIconsRegular.handCoins,
          party: buyer,
          field: _crop.field,
          cropId: _crop.id,
        ),
      );
    });
    if (!mounted) return;
    if (saved == null) {
      setState(() => _saving = false);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Harvest recorded · ${Fmt.rs(h.value)} added to income.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final crops = ref.watch(activeCropsProvider);
    final total = (_q * _p).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SelectField(
          label: 'Crop',
          value: '${_crop.crop.name} · ${_crop.field}',
          icon: PhosphorIconsRegular.plant,
          options: [for (final c in crops) '${c.crop.name} · ${c.field}'],
          onChanged: (v) => setState(() {
            _crop = crops.firstWhere((c) => '${c.crop.name} · ${c.field}' == v);
            _price.text = _lastPrice(_crop);
          }),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: CustomTextField(
                label: 'Quantity',
                hint: '0',
                controller: _qty,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                suffix: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text(_unit, style: AppTypography.caption),
                ),
                errorText: _submitted && _q <= 0 ? 'Required' : null,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CustomTextField(
                label: 'Price per $_unitOne',
                hint: '0',
                controller: _price,
                prefixText: 'Rs ',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                errorText: _submitted && _p <= 0 ? 'Required' : null,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        DateField(
          label: 'Harvest date',
          value: _date,
          lastDate: Clock.today,
          onChanged: (d) => setState(() => _date = d),
        ),
        const SizedBox(height: 16),
        CustomTextField(
          label: 'Buyer (optional)',
          hint: 'e.g. Sahiwal Grain Market',
          controller: _buyer,
          prefixIcon: PhosphorIconsRegular.storefront,
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.mint,
            borderRadius: AppRadius.brMd,
          ),
          child: Row(
            children: [
              const Icon(
                PhosphorIconsFill.handCoins,
                color: AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Sale value',
                  style: AppTypography.label.copyWith(color: AppColors.forest),
                ),
              ),
              AnimatedSwitcher(
                duration: AppMotion.fast,
                child: Text(
                  Fmt.rs(total),
                  key: ValueKey(total),
                  style: AppTypography.numberM.copyWith(
                    color: AppColors.forest,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        PrimaryButton(
          label: 'Save harvest',
          loading: _saving,
          icon: PhosphorIconsBold.basket,
          onPressed: _save,
        ),
      ],
    );
  }
}
