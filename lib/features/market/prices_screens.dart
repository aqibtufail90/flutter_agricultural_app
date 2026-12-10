import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../data/catalog/catalog.dart';
import '../../data/catalog/market_catalog.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import '../../state/modules_state.dart';

// There is no free, reliable public API for Pakistani mandi rates, so the
// price screens work from quotes the farmer records (at the mandi, from a
// dealer or arthi) and from their own harvest sales. Nothing is estimated.

String _changeLabel(double c) =>
    '${c >= 0 ? '+' : '−'}${Fmt.percent(c.abs(), decimals: 1)}';

class PriceTile extends StatelessWidget {
  const PriceTile({super.key, required this.p, this.onTap});

  final CropPrices p;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final change = p.change;
    final up = (change ?? 0) >= 0;
    final series = p.series;
    return PremiumListTile(
      leading: ClipOval(
        child: SizedBox(
          width: 42,
          height: 42,
          child: CropImage(crop: p.crop, decodeWidth: 42),
        ),
      ),
      title: p.crop.name,
      subtitle:
          '${p.latest.market} · ${Fmt.relativeDay(p.latest.date, Clock.today)}',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (MediaQuery.sizeOf(context).width >= 360 && series.length > 2) ...[
            Sparkline(
              values: [
                for (final n in series.skip(
                  series.length > 14 ? series.length - 14 : 0,
                ))
                  n.price.toDouble(),
              ],
              width: 54,
              height: 26,
              color: up ? AppColors.primary : AppColors.error,
              strokeWidth: 1.6,
            ),
            const SizedBox(width: 12),
          ],
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(Fmt.rs(p.latest.price), style: AppTypography.numberS),
              Text(
                change == null ? 'per ${p.latest.unit}' : _changeLabel(change),
                style: AppTypography.micro.copyWith(
                  color: change == null
                      ? AppColors.textSecondary
                      : up
                      ? AppColors.primary
                      : AppColors.error,
                ),
              ),
            ],
          ),
        ],
      ),
      chevron: true,
      onTap: onTap,
    );
  }
}

// -----------------------------------------------------------------------------
// Market price overview
// -----------------------------------------------------------------------------
class MarketPricesScreen extends ConsumerStatefulWidget {
  const MarketPricesScreen({super.key});

  @override
  ConsumerState<MarketPricesScreen> createState() => _MarketPricesState();
}

class _MarketPricesState extends ConsumerState<MarketPricesScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(priceNotesData.stream).isLoading;
    final all = ref.watch(cropPricesProvider);
    final q = _q.toLowerCase();
    final shown = all
        .where((p) => q.isEmpty || p.crop.name.toLowerCase().contains(q))
        .toList();
    final latest = all.isEmpty ? null : all.first.latest;
    return PremiumPage(
      eyebrow: 'Market prices',
      title: 'Mandi rates',
      subtitle: latest == null
          ? 'Rates you note at the mandi, kept in one place'
          : 'Last noted ${Fmt.relativeDay(latest.date, Clock.today).toLowerCase()} at ${latest.market}',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Note a price',
          onPressed: () => showPriceNoteSheet(context),
        ),
      ],
      header: all.length < 2
          ? null
          : PremiumSearchField(
              hint: 'Search crops',
              onChanged: (v) => setState(() => _q = v),
            ),
      children: [
        ShortcutRow(
          children: [
            ShortcutButton(
              icon: PhosphorIconsRegular.plusCircle,
              label: 'Note a price',
              onTap: () => showPriceNoteSheet(context),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.scales,
              label: 'Compare markets',
              onTap: () => context.open(Routes.marketComparison),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.storefront,
              label: 'Your markets',
              onTap: () => context.open(Routes.savedMarkets),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.megaphone,
              label: 'Buyer requests',
              onTap: () => context.open(Routes.buyerRequests),
            ),
          ],
        ),
        if (loading && all.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 18),
            child: LoadingStateWidget(cards: 2),
          )
        else if (all.isEmpty)
          Section(
            title: 'Your price log',
            child: AppCard(
              child: EmptyStateWidget(
                compact: true,
                icon: PhosphorIconsRegular.chartLine,
                title: 'No prices noted yet',
                message:
                    'Note the rate whenever you visit the mandi or get a quote. You\'ll see trends and which market pays best.',
                actionLabel: 'Note a price',
                onAction: () => showPriceNoteSheet(context),
              ),
            ),
          )
        else
          Section(
            title: q.isEmpty ? 'Latest rates' : 'Results',
            subtitle: 'From your price log',
            child: shown.isEmpty
                ? const AppCard(
                    child: EmptyStateWidget(
                      compact: true,
                      icon: PhosphorIconsRegular.magnifyingGlass,
                      title: 'No crop found',
                      message: 'Try a different name.',
                    ),
                  )
                : ListCard(
                    dividerIndent: 72,
                    children: [
                      for (final p in shown)
                        PriceTile(
                          p: p,
                          onTap: () =>
                              context.open(Routes.cropPrice(p.crop.id)),
                        ),
                    ],
                  ),
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Crop price details
// -----------------------------------------------------------------------------
CropPrices? _pricesFor(WidgetRef ref, String cropId) =>
    ref.watch(cropPricesProvider).where((p) => p.crop.id == cropId).firstOrNull;

class CropPriceScreen extends ConsumerWidget {
  const CropPriceScreen({super.key, required this.cropId});

  final String cropId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = _pricesFor(ref, cropId);
    final crop = Catalog.cropById(cropId);
    if (p == null) {
      return PremiumPage(
        title: crop?.name ?? 'Prices',
        children: [
          EmptyStateWidget(
            icon: PhosphorIconsRegular.chartLine,
            title: 'No prices noted',
            message: 'Note a rate for ${crop?.name ?? 'this crop'} to start.',
            actionLabel: 'Note a price',
            onAction: () => showPriceNoteSheet(context, crop: crop),
          ),
        ],
      );
    }
    final series = p.series;
    final recent = series
        .where(
          (n) =>
              !n.date.isBefore(Clock.today.subtract(const Duration(days: 30))),
        )
        .toList();
    final window = recent.isEmpty ? series : recent;
    final high = window.map((n) => n.price).reduce((a, b) => a > b ? a : b);
    final low = window.map((n) => n.price).reduce((a, b) => a < b ? a : b);
    final change = p.change;
    final up = (change ?? 0) >= 0;
    final markets = p.byMarket;
    final lastSale = ref
        .watch(harvestsProvider)
        .where((h) => h.crop.id == cropId)
        .firstOrNull;
    return PremiumPage(
      eyebrow: 'Market price',
      title: p.crop.name,
      subtitle: '${p.latest.market} · per ${p.latest.unit}',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Note a price',
          onPressed: () => showPriceNoteSheet(context, crop: p.crop),
        ),
      ],
      children: [
        HeroSummaryCard(
          icon: PhosphorIconsFill.chartLineUp,
          label:
              'Latest price · ${Fmt.relativeDay(p.latest.date, Clock.today)}',
          value: Fmt.rs(p.latest.price),
          badge: change == null
              ? null
              : TrendBadge(
                  label: Fmt.percent(change.abs(), decimals: 1),
                  up: up,
                  onDark: true,
                ),
          caption: change == null
              ? 'Note another price at ${p.latest.market} to see the change.'
              : '${up ? 'Up' : 'Down'} ${Fmt.rs((p.latest.price - p.previous!.price).abs())} since ${Fmt.dayMonth(p.previous!.date)}',
          metrics: [
            HeroMetric(recent.isEmpty ? 'High' : '30-day high', Fmt.rs(high)),
            HeroMetric(recent.isEmpty ? 'Low' : '30-day low', Fmt.rs(low)),
            HeroMetric('Records', '${p.notes.length}'),
          ],
        ),
        if (series.length > 1)
          Section(
            title: 'Price trend',
            subtitle: 'per ${p.latest.unit}',
            actionLabel: 'History',
            onAction: () => context.open(Routes.priceHistory(cropId)),
            child: AppCard(
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
              child: AreaChart(
                height: 190,
                labels: [for (final n in series) Fmt.dayMonth(n.date)],
                initialSelection: series.length - 1,
                valueFormatter: (v) => Fmt.rs(v),
                fitRange: true,
                series: [
                  ChartSeries(
                    name: p.crop.name,
                    values: [for (final n in series) n.price],
                    color: up ? AppColors.forest : AppColors.error,
                    filled: true,
                  ),
                ],
              ),
            ),
          ),
        if (markets.length > 1)
          Section(
            title: 'Across markets',
            subtitle: 'Latest rate you noted at each',
            actionLabel: 'Compare',
            onAction: () => context.open(Routes.marketComparison),
            child: ListCard(
              children: [
                for (final (i, n) in markets.indexed)
                  PremiumListTile(
                    icon: PhosphorIconsRegular.storefront,
                    title: n.market,
                    subtitle: Fmt.relativeDay(n.date, Clock.today),
                    value: Fmt.rs(n.price),
                    valueColor: i == 0 ? AppColors.primary : null,
                    caption: i == 0 ? 'Highest' : null,
                  ),
              ],
            ),
          ),
        if (lastSale != null && lastSale.unit == p.latest.unit) ...[
          const SizedBox(height: 12),
          InsightBanner(
            tone: lastSale.pricePerUnit >= p.latest.price
                ? BannerTone.positive
                : BannerTone.info,
            title:
                'Your last sale: ${Fmt.rs(lastSale.pricePerUnit)} / ${lastSale.unit}',
            message:
                '${Fmt.fullDate(lastSale.date)} to ${lastSale.buyer}. The latest rate you noted is ${Fmt.rs(p.latest.price)}.',
          ),
        ],
        Section(
          title: 'Records',
          child: ListCard(
            children: [
              PremiumListTile(
                icon: PhosphorIconsRegular.listBullets,
                title: 'All ${p.crop.name} prices',
                subtitle: '${p.notes.length} noted · tap a record to delete it',
                chevron: true,
                onTap: () => context.open(Routes.priceHistory(cropId)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Price history
// -----------------------------------------------------------------------------
class PriceHistoryScreen extends ConsumerStatefulWidget {
  const PriceHistoryScreen({super.key, required this.cropId});

  final String cropId;

  @override
  ConsumerState<PriceHistoryScreen> createState() => _PriceHistoryState();
}

class _PriceHistoryState extends ConsumerState<PriceHistoryScreen> {
  int _range = 1;

  @override
  Widget build(BuildContext context) {
    final p = _pricesFor(ref, widget.cropId);
    if (p == null) {
      return const PremiumPage(
        title: 'Price history',
        children: [
          EmptyStateWidget(
            icon: PhosphorIconsRegular.chartLine,
            title: 'No history',
            message: 'No prices noted for this crop.',
          ),
        ],
      );
    }
    final days = const [30, 90, 365][_range];
    final from = Clock.today.subtract(Duration(days: days));
    final notes = p.notes.where((n) => !n.date.isBefore(from)).toList();
    final series = notes
        .where((n) => n.unit == p.latest.unit)
        .toList()
        .reversed
        .toList();
    final change = series.length < 2 || series.first.price == 0
        ? null
        : series.last.price / series.first.price - 1;
    return PremiumPage(
      eyebrow: '${p.crop.name} · per ${p.latest.unit}',
      title: 'Price history',
      subtitle: 'Every rate you noted',
      header: SegmentedTabs(
        labels: const ['30 days', '90 days', '1 year'],
        index: _range,
        onChanged: (i) => setState(() => _range = i),
      ),
      children: [
        if (series.length > 1)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Change over the period',
                        style: AppTypography.caption,
                      ),
                    ),
                    if (change != null)
                      TrendBadge(
                        label: Fmt.percent(change.abs(), decimals: 1),
                        up: change >= 0,
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                AreaChart(
                  key: ValueKey(days),
                  height: 180,
                  labels: [for (final n in series) Fmt.dayMonth(n.date)],
                  initialSelection: series.length - 1,
                  valueFormatter: (v) => Fmt.rs(v),
                  fitRange: true,
                  series: [
                    ChartSeries(
                      name: 'Price',
                      values: [for (final n in series) n.price],
                      color: AppColors.forest,
                      filled: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
        Section(
          title: 'Records',
          child: notes.isEmpty
              ? const AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.calendarBlank,
                    title: 'Nothing in this period',
                    message: 'Pick a longer period to see older records.',
                  ),
                )
              : ListCard(
                  dividerIndent: 16,
                  children: [
                    for (final n in notes)
                      PremiumListTile(
                        title:
                            '${Fmt.weekday(n.date)}, ${Fmt.dayMonth(n.date)}',
                        subtitle: [
                          n.market,
                          if (n.note != null) n.note!,
                        ].join(' · '),
                        value: Fmt.rs(n.price),
                        caption: 'per ${n.unit}',
                        onTap: () => _confirmDelete(context, n),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, PriceNote n) =>
      showAppBottomSheet<void>(
        context: context,
        title: '${Fmt.rs(n.price)} / ${n.unit}',
        subtitle: '${n.market} · ${Fmt.fullDate(n.date)}',
        builder: (sheet) => SheetActionTile(
          icon: PhosphorIconsRegular.trash,
          title: 'Delete this record',
          destructive: true,
          onTap: () {
            Navigator.pop(sheet);
            ref.read(priceNotesProvider.notifier).remove(n.id);
          },
        ),
      );
}

// -----------------------------------------------------------------------------
// Market comparison
// -----------------------------------------------------------------------------
class MarketComparisonScreen extends ConsumerStatefulWidget {
  const MarketComparisonScreen({super.key});

  @override
  ConsumerState<MarketComparisonScreen> createState() =>
      _MarketComparisonState();
}

class _MarketComparisonState extends ConsumerState<MarketComparisonScreen> {
  int _crop = 0;

  @override
  Widget build(BuildContext context) {
    final crops = ref.watch(cropPricesProvider);
    if (crops.isEmpty) {
      return PremiumPage(
        eyebrow: 'Market prices',
        title: 'Compare markets',
        children: [
          AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.scales,
              title: 'Nothing to compare yet',
              message:
                  'Note the rate for the same crop at two or more markets to see which pays best.',
              actionLabel: 'Note a price',
              onAction: () => showPriceNoteSheet(context),
            ),
          ),
        ],
      );
    }
    final index = _crop.clamp(0, crops.length - 1);
    final c = crops[index];
    final rows = c.byMarket;
    final best = rows.first;
    return PremiumPage(
      eyebrow: 'Market prices',
      title: 'Compare markets',
      subtitle: 'Latest rate you noted at each market, per ${c.latest.unit}',
      filters: crops.length < 2
          ? null
          : FilterBar(
              fullWidth: true,
              labels: [for (final c in crops) c.crop.name],
              index: index,
              onChanged: (i) => setState(() => _crop = i),
            ),
      children: [
        if (rows.length > 1)
          AppCard(
            child: GroupedBarChart(
              key: ValueKey(c.crop.id),
              height: 170,
              colors: const [AppColors.forest],
              seriesNames: const ['Price'],
              valueFormatter: (v) => Fmt.rs(v),
              groups: [
                for (final r in rows) BarGroup(r.market, [r.price.toDouble()]),
              ],
            ),
          ),
        const SizedBox(height: 12),
        InsightBanner(
          title: rows.length > 1
              ? 'Best rate for ${c.crop.name}: ${best.market}'
              : 'Only ${best.market} noted so far',
          message: rows.length > 1
              ? '${Fmt.rs(best.price)} per ${best.unit}, ${Fmt.rs(best.price - rows.last.price)} more than ${rows.last.market}. Remember to allow for transport.'
              : 'Note ${c.crop.name} rates at other markets to compare them.',
          actionLabel: 'Note a price',
          onAction: () => showPriceNoteSheet(context, crop: c.crop),
        ),
        Section(
          title: 'Ranked by price',
          child: ListCard(
            children: [
              for (final (i, r) in rows.indexed)
                PremiumListTile(
                  leading: Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == 0 ? AppColors.forest : AppColors.surfaceMuted,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: AppTypography.label.copyWith(
                        color: i == 0 ? Colors.white : AppColors.textSecondary,
                      ),
                    ),
                  ),
                  title: r.market,
                  subtitle:
                      'Noted ${Fmt.relativeDay(r.date, Clock.today).toLowerCase()}',
                  value: Fmt.rs(r.price),
                  valueColor: i == 0 ? AppColors.primary : null,
                  caption: 'per ${r.unit}',
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Your markets
// -----------------------------------------------------------------------------
class SavedMarketsScreen extends ConsumerWidget {
  const SavedMarketsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final markets = ref.watch(notedMarketsProvider);
    return PremiumPage(
      eyebrow: 'Market prices',
      title: 'Your markets',
      subtitle: markets.isEmpty
          ? 'Markets appear here once you note a price there'
          : '${markets.length} ${markets.length == 1 ? 'market' : 'markets'} in your price log',
      children: [
        if (markets.isEmpty)
          AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.storefront,
              title: 'No markets yet',
              message: 'Note a rate at the mandi you sell at to see it here.',
              actionLabel: 'Note a price',
              onAction: () => showPriceNoteSheet(context),
            ),
          )
        else
          for (final e in markets.entries) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconBadge(
                        icon: PhosphorIconsRegular.storefront,
                        size: 40,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.key, style: AppTypography.subtitle),
                            Text(
                              '${e.value.length} ${e.value.length == 1 ? 'crop' : 'crops'} noted',
                              style: AppTypography.caption,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final n in e.value)
                        Pressable(
                          onTap: () =>
                              context.open(Routes.cropPrice(n.crop.id)),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: AppRadius.brSm,
                            ),
                            child: Text.rich(
                              TextSpan(
                                text: '${n.crop.name}  ',
                                style: AppTypography.micro,
                                children: [
                                  TextSpan(
                                    text: Fmt.rs(n.price),
                                    style: AppTypography.numberS.copyWith(
                                      fontSize: 12,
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
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Note a price
// -----------------------------------------------------------------------------
Future<void> showPriceNoteSheet(BuildContext context, {CropType? crop}) =>
    showAppBottomSheet<void>(
      context: context,
      title: 'Note a price',
      subtitle: 'A rate you saw at the mandi or were quoted',
      builder: (sheet) => _PriceNoteForm(
        crop: crop,
        onDone: () {
          Navigator.pop(sheet);
          showToast(context, 'Price saved.', icon: PhosphorIconsFill.chartLine);
        },
      ),
    );

class _PriceNoteForm extends ConsumerStatefulWidget {
  const _PriceNoteForm({required this.crop, required this.onDone});

  final CropType? crop;
  final VoidCallback onDone;

  @override
  ConsumerState<_PriceNoteForm> createState() => _PriceNoteFormState();
}

class _PriceNoteFormState extends ConsumerState<_PriceNoteForm> {
  final _id = newDocId();
  final _price = TextEditingController();
  final _note = TextEditingController();
  late final _market = TextEditingController(
    text: ref.read(priceNotesProvider).firstOrNull?.market ?? '',
  );
  late CropType _crop =
      widget.crop ??
      ref.read(priceNotesProvider).firstOrNull?.crop ??
      Catalog.wheat;
  String _unit = MarketCatalog.priceUnits.first;
  DateTime _date = Clock.today;
  bool _submitted = false;
  bool _saving = false;

  @override
  void dispose() {
    _price.dispose();
    _note.dispose();
    _market.dispose();
    super.dispose();
  }

  String? get _priceError =>
      (int.tryParse(_price.text) ?? 0) <= 0 ? 'Enter the price' : null;
  String? get _marketError =>
      _market.text.trim().isEmpty ? 'Which market or dealer?' : null;

  Future<void> _save() async {
    setState(() => _submitted = true);
    if (_priceError != null || _marketError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() => _saving = true);
    final outcome = await ref
        .read(priceNotesProvider.notifier)
        .add(
          PriceNote(
            id: _id,
            crop: _crop,
            market: _market.text.trim(),
            price: int.parse(_price.text),
            unit: _unit,
            date: _date,
            note: _note.text,
          ),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    if (outcome != null) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final markets = ref.watch(notedMarketsProvider).keys.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SelectField(
          label: 'Crop',
          value: _crop.name,
          options: [for (final c in Catalog.allCrops) c.name],
          onChanged: (v) => setState(
            () => _crop = Catalog.allCrops.firstWhere((c) => c.name == v),
          ),
        ),
        const SizedBox(height: 12),
        CustomTextField(
          label: 'Market or dealer',
          hint: 'e.g. Sahiwal Grain Market',
          controller: _market,
          textCapitalization: TextCapitalization.words,
          errorText: _submitted ? _marketError : null,
          onChanged: (_) => setState(() {}),
        ),
        if (markets.length > 1) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in markets.take(6))
                ChoiceChip(
                  label: Text(m),
                  selected: _market.text.trim() == m,
                  onSelected: (_) => setState(() => _market.text = m),
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: CustomTextField(
                label: 'Price',
                controller: _price,
                prefixText: 'Rs ',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                errorText: _submitted ? _priceError : null,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SelectField(
                label: 'Per',
                value: _unit,
                options: MarketCatalog.priceUnits,
                onChanged: (v) => setState(() => _unit = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        DateField(
          label: 'Date',
          value: _date,
          lastDate: Clock.today,
          onChanged: (d) => setState(() => _date = d),
        ),
        const SizedBox(height: 12),
        CustomTextField(
          label: 'Note (optional)',
          hint: 'Quality, moisture, arthi…',
          controller: _note,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 18),
        PrimaryButton(
          label: 'Save price',
          icon: PhosphorIconsBold.check,
          loading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}
