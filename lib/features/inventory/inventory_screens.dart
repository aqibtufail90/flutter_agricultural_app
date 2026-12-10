import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../data/catalog/categories.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import '../../state/modules_state.dart';

Supplier? supplierById(WidgetRef ref, String? id) =>
    id == null || id.isEmpty ? null : ref.watch(supplierByIdProvider(id));

String _from(Supplier? s) => s == null ? '' : ' (${s.name})';

Future<void> _copy(BuildContext context, String text, String done) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) {
    showToast(context, done, icon: PhosphorIconsFill.copy);
  }
}

/// Inventory list row with stock level.
class InventoryTile extends StatelessWidget {
  const InventoryTile({
    super.key,
    required this.item,
    this.onTap,
    this.trailing,
  });

  final InventoryItem item;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final low = item.isLow;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          IconBadge(
            icon: item.icon,
            size: 44,
            color: low ? AppColors.warningText : AppColors.forest,
            background: low ? AppColors.warningSurface : AppColors.mint,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.subtitle,
                      ),
                    ),
                    Text(
                      '${Fmt.grouped(item.quantity)} ${item.unit}',
                      style: AppTypography.numberS.copyWith(
                        color: low
                            ? AppColors.warningText
                            : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.category} · ${item.location}${low ? ' · reorder now' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    color: low ? AppColors.warningText : null,
                  ),
                ),
                const SizedBox(height: 8),
                AnimatedProgressBar(
                  value: item.level,
                  height: 5,
                  color: low ? AppColors.warning : AppColors.primary,
                  track: low ? AppColors.warningSurface : AppColors.lightGreen,
                ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      ),
    );
  }
}

class _MovementTile extends StatelessWidget {
  const _MovementTile({required this.m, required this.item});

  final StockMovement m;
  final InventoryItem? item;

  @override
  Widget build(BuildContext context) {
    final isIn = m.direction == StockDirection.stockIn;
    return PremiumListTile(
      icon: isIn
          ? PhosphorIconsBold.arrowDownLeft
          : PhosphorIconsBold.arrowUpRight,
      iconColor: isIn ? AppColors.forest : AppColors.textSecondary,
      iconBackground: isIn ? AppColors.lightGreen : AppColors.surfaceMuted,
      title: item?.name ?? 'Item',
      subtitle:
          '${isIn ? 'From' : 'To'} ${m.party}${m.note != null ? ' · ${m.note}' : ''}',
      value:
          '${isIn ? '+' : '−'}${Fmt.grouped(m.quantity)} ${item?.unit ?? ''}',
      valueColor: isIn ? AppColors.primary : AppColors.textPrimary,
      caption: Fmt.relativeDay(m.date, Clock.now()),
    );
  }
}

// -----------------------------------------------------------------------------
// Inventory dashboard
// -----------------------------------------------------------------------------
class InventoryDashboardScreen extends ConsumerWidget {
  const InventoryDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(inventoryProvider);
    final moves = ref.watch(stockMovementsProvider);
    final purchases = ref.watch(purchasesProvider);
    final value = items.fold<int>(0, (a, i) => a + i.stockValue);
    final low = items.where((i) => i.isLow).toList();
    final byCat = <String, double>{};
    for (final i in items) {
      byCat[i.category] = (byCat[i.category] ?? 0) + i.stockValue;
    }
    final monthSpend = purchases
        .where((p) => p.date.month == Clock.now().month)
        .fold<int>(0, (a, p) => a + p.amount);

    return PremiumPage(
      eyebrow: 'Inventory',
      title: 'Farm store',
      subtitle: '${items.length} items across 3 stores',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Add item',
          onPressed: () => context.open(Routes.newInventoryItem),
        ),
      ],
      children: [
        HeroSummaryCard(
          icon: PhosphorIconsFill.package,
          label: 'Stock value',
          value: Fmt.rs(value),
          caption: 'At average purchase cost',
          metrics: [
            HeroMetric('Items', '${items.length}'),
            HeroMetric('Low stock', '${low.length}'),
            HeroMetric('Bought in Dec', Fmt.rsCompact(monthSpend)),
          ],
        ),
        if (low.isNotEmpty) ...[
          const SizedBox(height: 12),
          InsightBanner(
            tone: BannerTone.warning,
            title:
                '${low.length} ${low.length == 1 ? 'item needs' : 'items need'} reordering',
            message: low.map((i) => i.name).join(', '),
            actionLabel: 'Review low stock',
            onAction: () => context.open(Routes.lowStock),
          ),
        ],
        const SizedBox(height: 22),
        ShortcutRow(
          children: [
            ShortcutButton(
              icon: PhosphorIconsRegular.listBullets,
              label: 'All items',
              onTap: () => context.open(Routes.inventoryItems),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.downloadSimple,
              label: 'Stock in',
              onTap: () => _pickItem(context, ref, StockDirection.stockIn),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.uploadSimple,
              label: 'Stock out',
              onTap: () => _pickItem(context, ref, StockDirection.stockOut),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.truck,
              label: 'Suppliers',
              onTap: () => context.open(Routes.suppliers),
            ),
          ],
        ),
        Section(
          title: 'Value by category',
          child: AppCard(
            child: DistributionBars(
              items: [
                for (final e
                    in (byCat.entries.toList()
                      ..sort((a, b) => b.value.compareTo(a.value))))
                  BarItem(
                    e.key,
                    e.value,
                    icon: Categories.iconFor(e.key),
                    trailing: Fmt.rsCompact(e.value),
                  ),
              ],
            ),
          ),
        ),
        Section(
          title: 'Recent stock movements',
          actionLabel: 'Purchases',
          onAction: () => context.open(Routes.purchases),
          child: ListCard(
            children: [
              for (final m in moves.take(5))
                _MovementTile(
                  m: m,
                  item: items.where((i) => i.id == m.itemId).firstOrNull,
                ),
            ],
          ),
        ),
        Section(
          title: 'Running low',
          actionLabel: 'See all',
          onAction: () => context.open(Routes.lowStock),
          child: low.isEmpty
              ? const AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.sealCheck,
                    title: 'All stocked up',
                    message: 'Nothing is below its reorder level.',
                  ),
                )
              : Column(
                  children: [
                    for (final i in low.take(3)) ...[
                      InventoryTile(
                        item: i,
                        onTap: () => context.open(Routes.inventoryItem(i.id)),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

void _pickItem(BuildContext context, WidgetRef ref, StockDirection dir) {
  final items = ref.read(inventoryProvider);
  showAppBottomSheet<void>(
    context: context,
    title: dir == StockDirection.stockIn ? 'Stock in' : 'Stock out',
    subtitle: 'Which item?',
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final i in items)
          SheetActionTile(
            icon: i.icon,
            title: i.name,
            subtitle: '${Fmt.grouped(i.quantity)} ${i.unit} in stock',
            onTap: () {
              Navigator.pop(sheet);
              context.open(
                dir == StockDirection.stockIn
                    ? Routes.stockIn(i.id)
                    : Routes.stockOut(i.id),
              );
            },
          ),
      ],
    ),
  );
}

// -----------------------------------------------------------------------------
// Inventory items
// -----------------------------------------------------------------------------
class InventoryItemsScreen extends ConsumerStatefulWidget {
  const InventoryItemsScreen({super.key});

  @override
  ConsumerState<InventoryItemsScreen> createState() => _ItemsState();
}

class _ItemsState extends ConsumerState<InventoryItemsScreen> {
  int _cat = 0;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(inventoryProvider);
    final cats = [
      'All',
      ...{for (final i in items) i.category},
    ];
    final q = _q.toLowerCase();
    final shown = items
        .where((i) => _cat == 0 || i.category == cats[_cat])
        .where((i) => q.isEmpty || i.name.toLowerCase().contains(q))
        .toList();
    return PremiumPage(
      eyebrow: 'Inventory',
      title: 'Inventory items',
      subtitle:
          '${items.length} items · ${items.where((i) => i.isLow).length} low',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Add item',
          onPressed: () => context.open(Routes.newInventoryItem),
        ),
      ],
      header: PremiumSearchField(
        hint: 'Search items',
        onChanged: (v) => setState(() => _q = v),
      ),
      filters: FilterBar(
        fullWidth: true,
        labels: cats,
        index: _cat.clamp(0, cats.length - 1),
        onChanged: (i) => setState(() => _cat = i),
      ),
      children: [
        if (shown.isEmpty)
          AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.package,
              title: 'No items found',
              message: 'Add an item to start tracking stock.',
              actionLabel: 'Add item',
              onAction: () => context.open(Routes.newInventoryItem),
            ),
          )
        else
          ResponsiveGrid(
            minItemWidth: 320,
            maxColumns: 2,
            spacing: 10,
            children: [
              for (var i = 0; i < shown.length; i++)
                EntranceFade(
                  key: ValueKey('${shown[i].id}-$_cat'),
                  index: i,
                  child: InventoryTile(
                    item: shown[i],
                    onTap: () =>
                        context.open(Routes.inventoryItem(shown[i].id)),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Inventory details
// -----------------------------------------------------------------------------
class InventoryDetailsScreen extends ConsumerWidget {
  const InventoryDetailsScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref
        .watch(inventoryProvider)
        .where((i) => i.id == id)
        .firstOrNull;
    if (item == null) {
      return const PremiumPage(
        title: 'Item not found',
        children: [
          EmptyStateWidget(
            icon: PhosphorIconsRegular.package,
            title: 'This item was removed',
            message: 'It may have been deleted from inventory.',
          ),
        ],
      );
    }
    final moves = ref
        .watch(stockMovementsProvider)
        .where((m) => m.itemId == id)
        .toList();
    final supplier = supplierById(ref, item.supplierId);
    final used30 = moves
        .where((m) => m.direction == StockDirection.stockOut)
        .fold<double>(0, (a, m) => a + m.quantity);
    final daysLeft = used30 == 0
        ? null
        : (item.quantity / (used30 / 30)).floor();
    return PremiumPage(
      eyebrow: item.category,
      title: item.name,
      subtitle: item.location,
      bottomBar: Row(
        children: [
          Expanded(
            child: AppButton(
              label: 'Stock out',
              icon: PhosphorIconsRegular.uploadSimple,
              variant: AppButtonVariant.secondary,
              onPressed: () => context.open(Routes.stockOut(item.id)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: PrimaryButton(
              label: 'Stock in',
              icon: PhosphorIconsRegular.downloadSimple,
              onPressed: () => context.open(Routes.stockIn(item.id)),
            ),
          ),
        ],
      ),
      children: [
        AppCard(
          child: Row(
            children: [
              ProgressRing(
                value: item.level,
                size: 86,
                stroke: 9,
                color: item.isLow ? AppColors.warning : AppColors.primary,
                track: item.isLow
                    ? AppColors.warningSurface
                    : AppColors.lightGreen,
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('In stock', style: AppTypography.caption),
                    Text(
                      '${Fmt.grouped(item.quantity)} ${item.unit}',
                      style: AppTypography.numberL,
                    ),
                    Text(
                      'of ${Fmt.grouped(item.capacity)} ${item.unit} capacity',
                      style: AppTypography.caption,
                    ),
                    const SizedBox(height: 8),
                    StatusChip(
                      label: item.isLow
                          ? 'Below reorder level'
                          : 'Healthy stock',
                      tone: item.isLow ? ChipTone.warning : ChipTone.positive,
                      dot: true,
                      dense: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        InfoGrid(
          items: [
            InfoItem(
              'Unit cost',
              Fmt.rs(item.unitCost),
              icon: PhosphorIconsRegular.tag,
            ),
            InfoItem(
              'Stock value',
              Fmt.rs(item.stockValue),
              icon: PhosphorIconsRegular.coins,
            ),
            InfoItem(
              'Reorder at',
              '${Fmt.grouped(item.reorderAt)} ${item.unit}',
              icon: PhosphorIconsRegular.bellRinging,
            ),
            InfoItem(
              'Lasts about',
              daysLeft == null ? '—' : '$daysLeft days',
              icon: PhosphorIconsRegular.hourglass,
            ),
          ],
        ),
        if (supplier != null)
          Section(
            title: 'Supplier',
            child: ListCard(
              children: [
                PremiumListTile(
                  icon: supplier.icon,
                  title: supplier.name,
                  subtitle: '${supplier.location} · rated ${supplier.rating}',
                  onTap: () => context.open(Routes.supplier(supplier.id)),
                ),
              ],
            ),
          ),
        Section(
          title: 'Movement history',
          subtitle: '${moves.length} records',
          child: moves.isEmpty
              ? const AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.arrowsDownUp,
                    title: 'No movements yet',
                    message: 'Stock in and out records appear here.',
                  ),
                )
              : ListCard(
                  children: [
                    for (final m in moves) _MovementTile(m: m, item: item),
                  ],
                ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Add inventory item
// -----------------------------------------------------------------------------
class InventoryFormScreen extends ConsumerStatefulWidget {
  const InventoryFormScreen({super.key});

  @override
  ConsumerState<InventoryFormScreen> createState() => _InventoryFormState();
}

class _InventoryFormState extends ConsumerState<InventoryFormScreen> {
  // Kept for the whole form, so saving twice can't add the item twice.
  final _id = newDocId();
  final _name = TextEditingController();
  final _cost = TextEditingController();
  String _cat = Categories.inventory.first.$1;
  String _unit = 'bags';
  String _location = 'Main store';
  String _supplier = _noSupplier;
  double _qty = 0;
  double _capacity = 40;
  double _reorder = 5;
  bool _submitted = false;
  bool _saving = false;

  static const _noSupplier = 'Not set';

  @override
  void dispose() {
    _name.dispose();
    _cost.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _submitted = true);
    if (_name.text.trim().length < 2) {
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() => _saving = true);
    final supplier = ref
        .read(suppliersProvider)
        .where((s) => s.name == _supplier)
        .firstOrNull;
    final outcome = await ref
        .read(inventoryProvider.notifier)
        .add(
          InventoryItem(
            id: _id,
            name: _name.text.trim(),
            quantity: _qty,
            unit: _unit,
            capacity: _capacity < _qty ? _qty : _capacity,
            reorderAt: _reorder,
            icon: Categories.iconFor(_cat),
            category: _cat,
            unitCost: int.tryParse(_cost.text.trim()) ?? 0,
            supplierId: supplier?.id,
            location: _location,
          ),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    if (outcome == null) return;
    final messenger = ScaffoldMessenger.of(context);
    context.closeOr(Routes.inventory);
    messenger.showSnackBar(
      SnackBar(content: Text('${_name.text.trim()} added to inventory.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FormPage(
      eyebrow: 'Inventory',
      title: 'Add an item',
      subtitle: 'Track stock levels and get reminded before you run out.',
      submitLabel: 'Add item',
      loading: _saving,
      onSubmit: _save,
      children: [
        FormSection(
          title: 'Item',
          children: [
            CustomTextField(
              label: 'Item name',
              hint: 'e.g. Zinc sulphate',
              controller: _name,
              prefixIcon: PhosphorIconsRegular.package,
              textCapitalization: TextCapitalization.sentences,
              errorText: _submitted && _name.text.trim().length < 2
                  ? 'Enter the item name'
                  : null,
              onChanged: (_) => setState(() {}),
            ),
            const FieldLabel('Category'),
            ChoiceWrap<String>(
              options: [for (final (c, _) in Categories.inventory) c],
              selected: _cat,
              labelOf: (s) => s,
              iconOf: Categories.iconFor,
              onSelected: (s) => setState(() => _cat = s),
            ),
            const SizedBox(height: 4),
            const FieldLabel('Unit'),
            ChoiceWrap<String>(
              options: const ['bags', 'kg', 'L', 'crates', 'units'],
              selected: _unit,
              labelOf: (s) => s,
              onSelected: (s) => setState(() => _unit = s),
            ),
          ],
        ),
        FormSection(
          title: 'Stock levels',
          children: [
            const FieldLabel('Current quantity'),
            QuantityStepper(
              value: _qty,
              unit: _unit,
              onChanged: (v) => setState(() => _qty = v),
            ),
            const FieldLabel('Storage capacity'),
            QuantityStepper(
              value: _capacity,
              unit: _unit,
              step: 5,
              onChanged: (v) => setState(() => _capacity = v),
            ),
            const FieldLabel('Remind me to reorder at'),
            QuantityStepper(
              value: _reorder,
              unit: _unit,
              onChanged: (v) => setState(() => _reorder = v),
            ),
          ],
        ),
        FormSection(
          title: 'Purchase',
          children: [
            CustomTextField(
              label: 'Cost per ${_unit == 'bags' ? 'bag' : _unit}',
              hint: '0',
              controller: _cost,
              prefixText: 'Rs ',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            SelectField(
              label: 'Supplier',
              value: _supplier,
              icon: PhosphorIconsRegular.storefront,
              options: [
                _noSupplier,
                for (final s in ref.watch(suppliersProvider)) s.name,
              ],
              onChanged: (v) => setState(() => _supplier = v),
            ),
            SelectField(
              label: 'Stored at',
              value: _location,
              icon: PhosphorIconsRegular.warehouse,
              options: const ['Main store', 'Equipment shed', 'Orchard store'],
              onChanged: (v) => setState(() => _location = v),
            ),
          ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Stock in / stock out
// -----------------------------------------------------------------------------
class StockMovementScreen extends ConsumerStatefulWidget {
  const StockMovementScreen({
    super.key,
    required this.itemId,
    required this.direction,
  });

  final String itemId;
  final StockDirection direction;

  @override
  ConsumerState<StockMovementScreen> createState() => _StockMovementState();
}

class _StockMovementState extends ConsumerState<StockMovementScreen> {
  late final InventoryItem? _item = ref
      .read(inventoryProvider)
      .where((i) => i.id == widget.itemId)
      .firstOrNull;
  final _id = newDocId();
  late double _qty = _isIn ? 10 : 1;
  late String _party = _isIn
      ? (ref
                .read(suppliersProvider)
                .where((s) => s.id == _item?.supplierId)
                .firstOrNull
                ?.name ??
            _otherSupplier)
      : (ref.read(allFieldsProvider).firstOrNull?.$2.name ?? 'General use');
  late final _amount = TextEditingController(
    text: _isIn && _item != null && _item.unitCost > 0
        ? '${(_item.unitCost * 10)}'
        : '',
  );
  final _note = TextEditingController();
  DateTime _date = Clock.now();
  bool _recordExpense = true;
  bool _saving = false;

  static const _otherSupplier = 'Other / not listed';

  bool get _isIn => widget.direction == StockDirection.stockIn;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final item = _item!;
    if (!_isIn && _qty > item.quantity) {
      HapticFeedback.mediumImpact();
      showToast(
        context,
        'Only ${Fmt.grouped(item.quantity)} ${item.unit} in stock.',
        icon: PhosphorIconsFill.warning,
      );
      return;
    }
    final amount = int.tryParse(_amount.text.trim());
    final supplier = _isIn
        ? ref.read(suppliersProvider).where((s) => s.name == _party).firstOrNull
        : null;
    final m = StockMovement(
      id: _id,
      itemId: item.id,
      direction: widget.direction,
      quantity: _qty,
      date: _date,
      party: _party == _otherSupplier ? 'Other supplier' : _party,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      amount: _isIn ? amount : null,
    );
    setState(() => _saving = true);
    final paid = _isIn && (amount ?? 0) > 0;
    final outcome = await recordStockMovement(
      ref,
      m,
      expense: paid && _recordExpense
          ? Transaction(
              id: 'tx-$_id',
              title: '${item.name} — ${Fmt.grouped(_qty)} ${item.unit}',
              category: item.category == 'Fuel'
                  ? 'Fuel & irrigation'
                  : item.category,
              amount: -(amount!),
              date: _date,
              icon: item.icon,
              party: m.party,
            )
          : null,
      purchase: paid && supplier != null
          ? Purchase(
              id: 'po-$_id',
              supplierId: supplier.id,
              itemName: item.name,
              quantity: _qty,
              unit: item.unit,
              amount: amount!,
              date: _date,
              status: PurchaseStatus.delivered,
              invoice: m.note,
            )
          : null,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (outcome == null) return;
    final messenger = ScaffoldMessenger.of(context);
    context.closeOr(Routes.inventory);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '${_isIn ? 'Added' : 'Issued'} ${Fmt.grouped(_qty)} ${item.unit} of ${item.name}.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    if (item == null) {
      return const Scaffold(body: Center(child: Text('Item not found')));
    }
    final fields = ref
        .watch(farmsProvider)
        .expand((f) => f.fields)
        .map((f) => f.name)
        .toList();
    if (!_isIn && !fields.contains(_party)) fields.insert(0, _party);
    final after = _isIn ? item.quantity + _qty : item.quantity - _qty;
    return FormPage(
      eyebrow: widget.direction.label,
      title: item.name,
      subtitle: '${Fmt.grouped(item.quantity)} ${item.unit} in stock now',
      submitLabel: _isIn ? 'Add to stock' : 'Issue from stock',
      submitIcon: _isIn
          ? PhosphorIconsBold.downloadSimple
          : PhosphorIconsBold.uploadSimple,
      loading: _saving,
      onSubmit: _save,
      children: [
        FormSection(
          title: 'Quantity',
          children: [
            QuantityStepper(
              value: _qty,
              unit: item.unit,
              min: 1,
              max: _isIn ? 100000 : item.quantity,
              onChanged: (v) => setState(() => _qty = v),
            ),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: after <= item.reorderAt
                    ? AppColors.warningSurface
                    : AppColors.mint,
                borderRadius: AppRadius.brMd,
              ),
              child: Row(
                children: [
                  Icon(
                    after <= item.reorderAt
                        ? PhosphorIconsFill.warning
                        : PhosphorIconsFill.package,
                    size: 18,
                    color: after <= item.reorderAt
                        ? AppColors.warning
                        : AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'After this: ${Fmt.grouped(after)} ${item.unit}${after <= item.reorderAt ? ' — below reorder level' : ''}',
                      style: AppTypography.caption.copyWith(
                        color: after <= item.reorderAt
                            ? AppColors.warningText
                            : AppColors.forest,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        FormSection(
          title: _isIn ? 'Purchase' : 'Used for',
          children: [
            SelectField(
              label: _isIn ? 'Supplier' : 'Field',
              value: _party,
              icon: _isIn
                  ? PhosphorIconsRegular.storefront
                  : PhosphorIconsRegular.mapPin,
              options: _isIn
                  ? [
                      for (final s in ref.watch(suppliersProvider)) s.name,
                      _otherSupplier,
                    ]
                  : fields,
              onChanged: (v) => setState(() => _party = v),
            ),
            if (_isIn) ...[
              CustomTextField(
                label: 'Total paid',
                controller: _amount,
                prefixText: 'Rs ',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
              SettingsTile(
                icon: PhosphorIconsRegular.receipt,
                title: 'Record as an expense',
                subtitle: 'Adds this purchase to Finance',
                showChevron: false,
                trailing: Switch(
                  value: _recordExpense,
                  onChanged: (v) => setState(() => _recordExpense = v),
                ),
              ),
            ],
            DateField(
              label: 'Date',
              value: _date,
              onChanged: (d) => setState(() => _date = d),
            ),
            CustomTextField(
              label: 'Note (optional)',
              controller: _note,
              hint: _isIn ? 'Invoice number, batch…' : 'e.g. top-dressing',
              textCapitalization: TextCapitalization.sentences,
            ),
          ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Purchase history
// -----------------------------------------------------------------------------
class PurchaseHistoryScreen extends ConsumerStatefulWidget {
  const PurchaseHistoryScreen({super.key});

  @override
  ConsumerState<PurchaseHistoryScreen> createState() => _PurchasesState();
}

class _PurchasesState extends ConsumerState<PurchaseHistoryScreen> {
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(purchasesProvider);
    final shown = switch (_filter) {
      1 => all.where((p) => p.status == PurchaseStatus.delivered).toList(),
      2 => all.where((p) => p.status != PurchaseStatus.delivered).toList(),
      _ => all,
    };
    final total = shown.fold<int>(0, (a, p) => a + p.amount);
    return PremiumPage(
      eyebrow: 'Inventory',
      title: 'Purchase history',
      subtitle:
          '${all.length} orders · ${Fmt.rsCompact(all.fold<int>(0, (a, p) => a + p.amount))} total',
      filters: FilterBar(
        fullWidth: true,
        labels: const ['All', 'Delivered', 'Pending'],
        index: _filter,
        onChanged: (i) => setState(() => _filter = i),
      ),
      children: [
        MetricGrid(
          children: [
            MetricTile(
              icon: PhosphorIconsRegular.receipt,
              value: '${shown.length}',
              label: 'Orders',
            ),
            MetricTile(
              icon: PhosphorIconsRegular.coins,
              value: Fmt.rsCompact(total),
              label: 'Spent',
            ),
            MetricTile(
              icon: PhosphorIconsRegular.truck,
              value:
                  '${all.where((p) => p.status != PurchaseStatus.delivered).length}',
              label: 'Awaiting delivery',
              tone: ChipTone.info,
            ),
          ],
        ),
        const SizedBox(height: 20),
        ListCard(
          children: [
            for (final p in shown)
              PremiumListTile(
                icon: PhosphorIconsRegular.shoppingBag,
                title: '${p.itemName} · ${Fmt.grouped(p.quantity)} ${p.unit}',
                subtitle:
                    '${supplierById(ref, p.supplierId)?.name ?? 'Supplier removed'} · ${Fmt.dayMonth(p.date)}${p.invoice != null ? ' · ${p.invoice}' : ''}',
                value: Fmt.rs(p.amount),
                caption: p.status.label,
                onTap: () => context.open(Routes.supplier(p.supplierId)),
              ),
          ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Suppliers
// -----------------------------------------------------------------------------
class SuppliersScreen extends ConsumerStatefulWidget {
  const SuppliersScreen({super.key});

  @override
  ConsumerState<SuppliersScreen> createState() => _SuppliersState();
}

class _SuppliersState extends ConsumerState<SuppliersScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(suppliersProvider);
    final loading = ref.watch(suppliersData.stream).isLoading;
    final q = _q.toLowerCase();
    final shown = all
        .where(
          (s) =>
              q.isEmpty ||
              s.name.toLowerCase().contains(q) ||
              s.categories.any((c) => c.toLowerCase().contains(q)),
        )
        .toList();
    return PremiumPage(
      eyebrow: 'Inventory',
      title: 'Suppliers',
      subtitle: all.isEmpty
          ? 'Dealers and shops you buy inputs from'
          : '${all.length} ${all.length == 1 ? 'supplier' : 'suppliers'}',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Add supplier',
          onPressed: () => showSupplierSheet(context),
        ),
      ],
      header: all.length < 2
          ? null
          : PremiumSearchField(
              hint: 'Search name or category',
              onChanged: (v) => setState(() => _q = v),
            ),
      children: [
        if (loading && all.isEmpty)
          const LoadingStateWidget(cards: 2)
        else if (shown.isEmpty)
          AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.storefront,
              title: all.isEmpty ? 'No suppliers yet' : 'No supplier found',
              message: all.isEmpty
                  ? 'Add the dealers you buy seed, fertilizer and sprays from to track what you spend with each.'
                  : 'Try a different name.',
              actionLabel: all.isEmpty ? 'Add supplier' : null,
              onAction: all.isEmpty ? () => showSupplierSheet(context) : null,
            ),
          )
        else
          ResponsiveGrid(
            minItemWidth: 320,
            maxColumns: 2,
            spacing: 12,
            children: [
              for (var i = 0; i < shown.length; i++)
                EntranceFade(
                  index: i,
                  child: AppCard(
                    onTap: () => context.open(Routes.supplier(shown[i].id)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            IconBadge(icon: shown[i].icon, size: 44),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    shown[i].name,
                                    style: AppTypography.subtitle,
                                  ),
                                  if (shown[i].location.isNotEmpty)
                                    Text(
                                      shown[i].location,
                                      style: AppTypography.caption,
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final c in shown[i].categories)
                                    StatusChip(label: c, dense: true),
                                ],
                              ),
                            ),
                            Text(
                              Fmt.rsCompact(shown[i].totalSpend),
                              style: AppTypography.numberS,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Adds a supplier, or edits [supplier].
Future<void> showSupplierSheet(BuildContext context, {Supplier? supplier}) =>
    showAppBottomSheet<void>(
      context: context,
      title: supplier == null ? 'Add supplier' : 'Edit supplier',
      builder: (sheet) =>
          _SupplierForm(supplier: supplier, onDone: () => Navigator.pop(sheet)),
    );

class _SupplierForm extends ConsumerStatefulWidget {
  const _SupplierForm({required this.supplier, required this.onDone});

  final Supplier? supplier;
  final VoidCallback onDone;

  @override
  ConsumerState<_SupplierForm> createState() => _SupplierFormState();
}

class _SupplierFormState extends ConsumerState<_SupplierForm> {
  late final _id = widget.supplier?.id ?? newDocId();
  late final _name = TextEditingController(text: widget.supplier?.name);
  late final _contact = TextEditingController(text: widget.supplier?.contact);
  late final _phone = TextEditingController(text: widget.supplier?.phone);
  late final _location = TextEditingController(text: widget.supplier?.location);
  late final Set<String> _cats = {...?widget.supplier?.categories};
  bool _submitted = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _contact.dispose();
    _phone.dispose();
    _location.dispose();
    super.dispose();
  }

  String? get _nameError =>
      _name.text.trim().length < 2 ? 'Enter the supplier\'s name' : null;

  Future<void> _save() async {
    setState(() => _submitted = true);
    if (_nameError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() => _saving = true);
    final s = Supplier(
      id: _id,
      name: _name.text.trim(),
      contact: _contact.text.trim(),
      phone: _phone.text.trim(),
      location: _location.text.trim(),
      categories: [
        for (final (c, _) in Categories.inventory)
          if (_cats.contains(c)) c,
      ],
      rating: 0,
      since: Clock.now().year,
      totalSpend: 0,
      icon: PhosphorIconsRegular.storefront,
    );
    final n = ref.read(suppliersData.list.notifier);
    final outcome = widget.supplier == null
        ? await n.add(s)
        : await n.replace(s);
    if (!mounted) return;
    setState(() => _saving = false);
    if (outcome != null) widget.onDone();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      CustomTextField(
        label: 'Name',
        hint: 'e.g. Kisan Agro Traders',
        controller: _name,
        textCapitalization: TextCapitalization.words,
        errorText: _submitted ? _nameError : null,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      CustomTextField(
        label: 'Contact person (optional)',
        controller: _contact,
        textCapitalization: TextCapitalization.words,
      ),
      const SizedBox(height: 12),
      CustomTextField(
        label: 'Phone (optional)',
        controller: _phone,
        keyboardType: TextInputType.phone,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9+ -]')),
        ],
      ),
      const SizedBox(height: 12),
      CustomTextField(
        label: 'Location (optional)',
        controller: _location,
        textCapitalization: TextCapitalization.words,
      ),
      const FieldLabel('Supplies'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (c, icon) in Categories.inventory)
            FilterChip(
              avatar: Icon(icon, size: 16),
              label: Text(c),
              selected: _cats.contains(c),
              onSelected: (v) =>
                  setState(() => v ? _cats.add(c) : _cats.remove(c)),
            ),
        ],
      ),
      const SizedBox(height: 18),
      PrimaryButton(
        label: widget.supplier == null ? 'Add supplier' : 'Save changes',
        icon: PhosphorIconsBold.check,
        loading: _saving,
        onPressed: _save,
      ),
    ],
  );
}

class SupplierDetailsScreen extends ConsumerWidget {
  const SupplierDetailsScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = supplierById(ref, id);
    if (s == null) {
      return const PremiumPage(
        title: 'Supplier not found',
        children: [
          EmptyStateWidget(
            icon: PhosphorIconsRegular.storefront,
            title: 'Supplier not found',
            message: 'This supplier is no longer in your list.',
          ),
        ],
      );
    }
    final items = ref
        .watch(inventoryProvider)
        .where((i) => i.supplierId == id)
        .toList();
    final orders = ref
        .watch(purchasesProvider)
        .where((p) => p.supplierId == id)
        .toList();
    return PremiumPage(
      eyebrow: 'Supplier',
      title: s.name,
      subtitle: [
        if (s.location.isNotEmpty) s.location,
        'added ${s.since}',
      ].join(' · '),
      actions: [
        HeaderAction(
          icon: PhosphorIconsRegular.pencilSimple,
          tooltip: 'Edit supplier',
          onPressed: () => showSupplierSheet(context, supplier: s),
        ),
        HeaderAction(
          icon: PhosphorIconsRegular.trash,
          tooltip: 'Delete supplier',
          onPressed: () async {
            final ok = await confirmAction(
              context,
              title: 'Delete ${s.name}?',
              message:
                  'Past purchases stay in your records. Items keep their stock.',
              confirmLabel: 'Delete',
              destructive: true,
            );
            if (!ok || !context.mounted) return;
            final outcome = await ref
                .read(suppliersData.list.notifier)
                .remove(s.id);
            if (outcome != null && context.mounted) {
              context.closeOr(Routes.suppliers);
            }
          },
        ),
      ],
      bottomBar: s.phone.isEmpty
          ? null
          : PrimaryButton(
              label: 'Copy ${s.phone}',
              icon: PhosphorIconsRegular.phone,
              onPressed: () => _copy(context, s.phone, '${s.phone} copied.'),
            ),
      children: [
        AppCard(
          child: Row(
            children: [
              IconBadge(icon: s.icon, size: 56, iconSize: 26),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.name, style: AppTypography.subtitle),
                    const SizedBox(height: 4),
                    Text(
                      '${Fmt.rs(s.totalSpend)} spent with this supplier',
                      style: AppTypography.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        InfoGrid(
          items: [
            InfoItem(
              'Contact',
              s.contact.isEmpty ? 'Not set' : s.contact,
              icon: PhosphorIconsRegular.user,
            ),
            InfoItem(
              'Phone',
              s.phone.isEmpty ? 'Not set' : s.phone,
              icon: PhosphorIconsRegular.phone,
            ),
            InfoItem(
              'Supplies',
              s.categories.isEmpty ? 'Not set' : s.categories.join(', '),
              icon: PhosphorIconsRegular.package,
            ),
            InfoItem(
              'Orders',
              '${orders.length}',
              icon: PhosphorIconsRegular.receipt,
            ),
          ],
        ),
        if (items.isNotEmpty)
          Section(
            title: 'Items from ${s.name.split(' ').first}',
            child: Column(
              children: [
                for (final i in items) ...[
                  InventoryTile(
                    item: i,
                    onTap: () => context.open(Routes.inventoryItem(i.id)),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        Section(
          title: 'Order history',
          child: orders.isEmpty
              ? const AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.receipt,
                    title: 'No orders yet',
                    message: 'Purchases from this supplier appear here.',
                  ),
                )
              : ListCard(
                  children: [
                    for (final p in orders)
                      PremiumListTile(
                        icon: PhosphorIconsRegular.shoppingBag,
                        title:
                            '${p.itemName} · ${Fmt.grouped(p.quantity)} ${p.unit}',
                        subtitle: Fmt.fullDate(p.date),
                        value: Fmt.rs(p.amount),
                        caption: p.status.label,
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Low stock
// -----------------------------------------------------------------------------
class LowStockScreen extends ConsumerWidget {
  const LowStockScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(inventoryProvider);
    final low = items.where((i) => i.isLow).toList()
      ..sort((a, b) => a.level.compareTo(b.level));
    final soon = items
        .where((i) => !i.isLow && i.quantity <= i.reorderAt * 1.5)
        .toList();
    final reorderCost = low.fold<int>(
      0,
      (a, i) => a + ((i.capacity - i.quantity) * i.unitCost).round(),
    );
    return PremiumPage(
      eyebrow: 'Inventory',
      title: 'Low stock',
      subtitle: low.isEmpty
          ? 'Everything is above its reorder level'
          : '${low.length} items at or below reorder level',
      children: [
        if (low.isNotEmpty) ...[
          InsightBanner(
            tone: BannerTone.warning,
            title:
                'Refilling everything costs about ${Fmt.rsCompact(reorderCost)}',
            message: 'Based on each item\'s capacity and last purchase price.',
            actionLabel: 'Copy order list',
            onAction: () => _copy(
              context,
              [
                'Order list',
                for (final i in low)
                  '- ${i.name}: ${Fmt.grouped(i.capacity - i.quantity)} ${i.unit}${_from(supplierById(ref, i.supplierId))}',
              ].join('\n'),
              'Order list copied. Paste it into a message.',
            ),
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < low.length; i++) ...[
            EntranceFade(
              index: i,
              child: InventoryTile(
                item: low[i],
                onTap: () => context.open(Routes.inventoryItem(low[i].id)),
                trailing: AppButton(
                  label: 'Reorder',
                  size: AppButtonSize.small,
                  variant: AppButtonVariant.tonal,
                  expand: false,
                  onPressed: () => context.open(Routes.stockIn(low[i].id)),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ] else
          const AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.sealCheck,
              title: 'All stocked up',
              message: 'We\'ll let you know when something runs low.',
            ),
          ),
        if (soon.isNotEmpty)
          Section(
            title: 'Running low soon',
            subtitle: 'Within 50% of the reorder level',
            child: Column(
              children: [
                for (final i in soon) ...[
                  InventoryTile(
                    item: i,
                    onTap: () => context.open(Routes.inventoryItem(i.id)),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
