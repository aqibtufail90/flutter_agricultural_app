import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import '../../state/modules_state.dart';
import '../reports/analytics_screens.dart' show ReportCsv;

/// "Export all farm records": every kind of record the account keeps, each
/// copied as a CSV table to paste into a spreadsheet, an email or a
/// message. Built from the same live records the screens show.
Future<void> showRecordsExportSheet(BuildContext context) {
  return showAppBottomSheet<void>(
    context: context,
    title: 'Export your records',
    subtitle:
        'Copy any table as CSV, then paste it into Excel, Google Sheets, an email or a message.',
    maxHeightFactor: 0.94,
    builder: (sheet) => const _RecordsExport(),
  );
}

class _RecordsExport extends ConsumerWidget {
  const _RecordsExport();

  /// Android refuses clipboard data much over 1 MB.
  static const _maxChars = 800000;

  Future<void> _copy(BuildContext context, String title, String csv) async {
    if (csv.length > _maxChars) {
      showToast(
        context,
        '$title is too large to copy in one go.',
        icon: PhosphorIconsFill.warning,
      );
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: csv));
    } catch (_) {
      if (context.mounted) {
        showToast(context, 'Couldn\'t copy $title. Please try again.');
      }
      return;
    }
    if (context.mounted) {
      showToast(
        context,
        '$title copied. Paste it into a spreadsheet.',
        icon: PhosphorIconsFill.copy,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farms = ref.watch(farmsProvider);
    final crops = ref.watch(activeCropsProvider);
    final harvests = ref.watch(harvestsProvider);
    final money = ref.watch(transactionsProvider);
    final activities = ref.watch(activitiesProvider);
    final inventory = ref.watch(inventoryProvider);
    final workers = ref.watch(workersProvider);
    final equipment = ref.watch(equipmentProvider);
    final irrigation = ref.watch(irrigationProvider);
    final tables = <(IconData, String, int, String Function())>[
      (
        PhosphorIconsRegular.barn,
        'Farms & fields',
        farms.fold<int>(0, (a, f) => a + 1 + f.fields.length),
        () => RecordsCsv.farms(farms),
      ),
      (
        PhosphorIconsRegular.plant,
        'Crops',
        crops.length,
        () => RecordsCsv.crops(crops),
      ),
      (
        PhosphorIconsRegular.basket,
        'Harvests',
        harvests.length,
        () => RecordsCsv.harvests(harvests),
      ),
      (
        PhosphorIconsRegular.wallet,
        'Income & expenses',
        money.length,
        () => ReportCsv.ledger(money),
      ),
      (
        PhosphorIconsRegular.calendarCheck,
        'Activities',
        activities.length,
        () => RecordsCsv.activities(activities),
      ),
      (
        PhosphorIconsRegular.package,
        'Inventory',
        inventory.length,
        () => RecordsCsv.inventory(inventory),
      ),
      (
        PhosphorIconsRegular.usersThree,
        'Workers',
        workers.length,
        () => RecordsCsv.workers(workers),
      ),
      (
        PhosphorIconsRegular.tractor,
        'Equipment',
        equipment.length,
        () => RecordsCsv.equipment(equipment),
      ),
      (
        PhosphorIconsRegular.drop,
        'Irrigation',
        irrigation.length,
        () => RecordsCsv.irrigation(irrigation),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (icon, title, count, build) in tables)
          SheetActionTile(
            icon: icon,
            title: title,
            subtitle: count == 0
                ? 'Nothing recorded yet'
                : '$count ${count == 1 ? 'row' : 'rows'} · tap to copy',
            onTap: count == 0 ? null : () => _copy(context, title, build()),
          ),
      ],
    );
  }
}

/// CSV tables of the account's records, one per kind.
abstract final class RecordsCsv {
  static String _cell(Object? v) {
    final s = '${v ?? ''}';
    return s.contains(RegExp(r'[",\n\r]'))
        ? '"${s.replaceAll('"', '""')}"'
        : s;
  }

  static String _rows(List<List<Object?>> rows) =>
      '${rows.map((r) => r.map(_cell).join(',')).join('\n')}\n';

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String farms(List<Farm> farms) => _rows([
    ['Farm', 'Field', 'Location', 'Acres', 'Irrigation', 'Soil', 'Crop'],
    for (final f in farms) ...[
      [f.name, '', f.location, f.acres, f.irrigation, f.soil, ''],
      for (final p in f.fields)
        [f.name, p.name, '', p.acres, '', '', p.crop?.name ?? ''],
    ],
  ]);

  static String crops(List<ActiveCrop> list) => _rows([
    [
      'Crop',
      'Variety',
      'Field',
      'Acres',
      'Sown',
      'Expected harvest',
      'Expected yield',
      'Yield unit',
      'Cost so far (PKR)',
    ],
    for (final c in list)
      [
        c.crop.name,
        c.variety,
        c.field,
        c.acres,
        _day(c.sownOn),
        _day(c.harvestOn),
        c.expectedYield,
        c.yieldUnit,
        c.costToDate,
      ],
  ]);

  static String harvests(List<HarvestRecord> list) => _rows([
    [
      'Date',
      'Crop',
      'Field',
      'Quantity',
      'Unit',
      'Price per unit (PKR)',
      'Buyer',
      'Grade',
    ],
    for (final h in list)
      [
        _day(h.date),
        h.crop.name,
        h.field,
        h.quantity,
        h.unit,
        h.pricePerUnit,
        h.buyer,
        h.grade,
      ],
  ]);

  static String activities(List<FarmActivity> list) => _rows([
    [
      'Date',
      'Task',
      'Category',
      'Farm',
      'Field',
      'Status',
      'Assigned to',
      'Cost (PKR)',
      'Notes',
    ],
    for (final a in list)
      [
        _day(a.date),
        a.title,
        a.category.label,
        a.farm,
        a.field,
        a.status.label,
        a.assignee,
        a.cost,
        a.notes,
      ],
  ]);

  static String inventory(List<InventoryItem> list) => _rows([
    [
      'Item',
      'Category',
      'Quantity',
      'Unit',
      'Reorder at',
      'Unit cost (PKR)',
      'Location',
    ],
    for (final i in list)
      [
        i.name,
        i.category,
        i.quantity,
        i.unit,
        i.reorderAt,
        i.unitCost,
        i.location,
      ],
  ]);

  static String workers(List<Worker> list) => _rows([
    ['Name', 'Role', 'Phone', 'Type', 'Wage (PKR)', 'Per', 'Joined', 'Field'],
    for (final w in list)
      [
        w.name,
        w.role,
        w.phone,
        w.type.label,
        w.wage,
        w.wageUnit,
        _day(w.joined),
        w.field,
      ],
  ]);

  static String equipment(List<Equipment> list) => _rows([
    [
      'Name',
      'Type',
      'Model',
      'Year',
      'Status',
      'Hours',
      'Service every (h)',
      'Last service at (h)',
      'Value (PKR)',
    ],
    for (final e in list)
      [
        e.name,
        e.type,
        e.model,
        e.year,
        e.status.label,
        e.hours,
        e.serviceInterval,
        e.lastServiceHours,
        e.value,
      ],
  ]);

  static String irrigation(List<IrrigationEvent> list) => _rows([
    [
      'Date',
      'Field',
      'Crop',
      'Minutes',
      'Source',
      'Method',
      'Water (m³, estimated)',
      'Status',
    ],
    for (final e in list)
      [
        _day(e.date),
        e.field,
        e.crop,
        e.durationMin,
        e.source,
        e.method,
        e.waterM3,
        e.status.label,
      ],
  ]);
}
