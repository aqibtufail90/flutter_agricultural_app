import 'dart:math' show max;

import 'package:flutter/widgets.dart';

import '../../core/utils/clock.dart';
import '../catalog/crop_stages.dart';

export '../../core/utils/clock.dart';

export 'account_models.dart';
export 'crop_models.dart';
export 'market_models.dart';
export 'operations_models.dart';
export 'user_profile.dart';
export 'weather_models.dart';

/// Crops that have no photograph are drawn with a custom illustration.
enum CropArt { cotton, sugarcane }

class CropType {
  const CropType({
    required this.id,
    required this.name,
    required this.season,
    this.image,
    this.art,
  }) : assert(image != null || art != null);

  final String id;
  final String name;
  final String season;
  final String? image;
  final CropArt? art;
}

enum FieldStatus { growing, harvesting, preparing, fallow }

class FieldPlot {
  const FieldPlot({
    required this.id,
    required this.name,
    required this.acres,
    required this.status,
    this.crop,
    this.stage,
    this.progress = 0,
  });

  final String id;
  final String name;
  final double acres;
  final FieldStatus status;
  final CropType? crop;
  final String? stage;
  final double progress;

  FieldPlot copyWith({
    String? name,
    double? acres,
    FieldStatus? status,
    CropType? crop,
    bool clearCrop = false,
    String? stage,
    double? progress,
  }) => FieldPlot(
    id: id,
    name: name ?? this.name,
    acres: acres ?? this.acres,
    status: status ?? this.status,
    crop: clearCrop ? null : (crop ?? this.crop),
    stage: stage ?? this.stage,
    progress: progress ?? this.progress,
  );
}

class Farm {
  const Farm({
    required this.id,
    required this.name,
    required this.location,
    required this.acres,
    required this.coverImage,
    required this.fields,
    required this.irrigation,
    required this.soil,
    this.ownership,
    this.lat,
    this.lng,
    this.createdAt,
  });

  final String id;
  final String name;
  final String location;
  final double acres;

  /// A bundled cover photo (see `Catalog.farmCovers`).
  final String coverImage;
  final List<FieldPlot> fields;
  final String irrigation;
  final String soil;

  /// Owned, leased, sharecropping… (null when never set).
  final String? ownership;

  /// GPS position, when the user captured it. Drives local weather.
  final double? lat;
  final double? lng;

  /// When the farm was added (null until the server confirms the write).
  final DateTime? createdAt;

  bool get hasPosition => lat != null && lng != null;

  int get activeCrops => fields.where((f) => f.crop != null).length;

  double get mappedAcres => fields.fold(0, (a, f) => a + f.acres);

  Farm copyWith({
    String? name,
    String? location,
    double? acres,
    String? coverImage,
    List<FieldPlot>? fields,
    String? irrigation,
    String? soil,
    String? ownership,
    double? lat,
    double? lng,
    bool clearPosition = false,
  }) => Farm(
    id: id,
    name: name ?? this.name,
    location: location ?? this.location,
    acres: acres ?? this.acres,
    coverImage: coverImage ?? this.coverImage,
    fields: fields ?? this.fields,
    irrigation: irrigation ?? this.irrigation,
    soil: soil ?? this.soil,
    ownership: ownership ?? this.ownership,
    lat: clearPosition ? null : (lat ?? this.lat),
    lng: clearPosition ? null : (lng ?? this.lng),
    createdAt: createdAt,
  );
}

class ActiveCrop {
  const ActiveCrop({
    required this.id,
    required this.crop,
    required this.variety,
    required this.field,
    required this.acres,
    required this.sownOn,
    required this.harvestOn,
    this.farmId = '',
    this.expectedYield = 0,
    this.yieldUnit = 'maunds/acre',
    this.costToDate = 0,
  });

  final String id;
  final String farmId;

  /// Expected yield per acre in [yieldUnit]; 0 when the user hasn't said.
  final double expectedYield;
  final String yieldUnit;

  /// Money spent on this crop so far (PKR), added up from the expenses
  /// recorded against it (never stored).
  final int costToDate;
  final CropType crop;
  final String variety;
  final String field;
  final double acres;
  final DateTime sownOn;

  /// When the user expects to harvest.
  final DateTime harvestOn;

  int get totalDays => max(1, harvestOn.difference(sownOn).inDays);

  int get daysSinceSowing =>
      Clock.today.difference(_day(sownOn)).inDays.clamp(0, 100000);

  int get daysToHarvest =>
      max(0, _day(harvestOn).difference(Clock.today).inDays);

  /// Share of the season gone by (0–1).
  double get progress => (daysSinceSowing / totalDays).clamp(0.0, 1.0);

  /// The growth stage it should be in by now (agronomic reference).
  String get stage =>
      CropStages.stagesFor(crop.id)[CropStages.currentStage(this)].name;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  ActiveCrop withCost(int cost) => ActiveCrop(
    id: id,
    crop: crop,
    variety: variety,
    field: field,
    acres: acres,
    sownOn: sownOn,
    harvestOn: harvestOn,
    farmId: farmId,
    expectedYield: expectedYield,
    yieldUnit: yieldUnit,
    costToDate: cost,
  );
}

enum ActivityCategory {
  irrigation('Irrigation'),
  fertilizer('Fertilizer'),
  spraying('Spraying'),
  harvesting('Harvest'),
  sowing('Sowing'),
  tillage('Tillage'),
  labor('Labour'),
  maintenance('Maintenance');

  const ActivityCategory(this.label);
  final String label;
}

enum ActivityStatus {
  scheduled('Scheduled'),
  inProgress('In progress'),
  completed('Completed'),
  overdue('Overdue');

  const ActivityStatus(this.label);
  final String label;
}

class FarmActivity {
  const FarmActivity({
    required this.id,
    required this.title,
    required this.category,
    required this.farm,
    required this.field,
    required this.date,
    required this.status,
    this.assignee,
    this.notes,
    this.cost,
  });

  final String id;
  final String title;
  final ActivityCategory category;
  final String farm;
  final String field;
  final DateTime date;
  final ActivityStatus status;
  final String? assignee;
  final String? notes;
  final int? cost;

  FarmActivity copyWith({
    ActivityStatus? status,
    String? title,
    ActivityCategory? category,
    String? field,
    DateTime? date,
    String? assignee,
    String? notes,
    int? cost,
  }) => FarmActivity(
    id: id,
    title: title ?? this.title,
    category: category ?? this.category,
    farm: farm,
    field: field ?? this.field,
    date: date ?? this.date,
    status: status ?? this.status,
    assignee: assignee ?? this.assignee,
    notes: notes ?? this.notes,
    cost: cost ?? this.cost,
  );
}

/// A season budget the user set for one expense category, stored at
/// `budgets/{id}` where the id is made from the category (one per category).
class Budget {
  const Budget({required this.category, required this.amount});

  final String category;

  /// PKR for one crop season.
  final int amount;

  String get id => idFor(category);

  static String idFor(String category) =>
      category.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
}

/// A category's budget next to what was spent on it this season.
class CategoryBudget {
  const CategoryBudget(this.label, this.icon, this.budget, this.spent);

  final String label;
  final IconData icon;

  /// Season budget (0 = none set) and spend so far (PKR).
  final int budget;
  final int spent;

  bool get hasBudget => budget > 0;
  double get used => budget == 0 ? 0 : spent / budget;
  bool get over => hasBudget && spent > budget;
}

class MonthlyFinance {
  const MonthlyFinance(this.month, this.revenue, this.expenses);

  final String month;

  /// Values in PKR.
  final int revenue;
  final int expenses;

  int get profit => revenue - expenses;
}

class ExpenseSlice {
  const ExpenseSlice(this.label, this.amount, this.icon);

  final String label;
  final int amount;
  final IconData icon;
}

class CropProfit {
  const CropProfit(this.crop, this.revenue, this.cost, this.acres);

  final CropType crop;
  final int revenue;
  final int cost;
  final double acres;

  int get profit => revenue - cost;
  double get margin => revenue == 0 ? 0 : profit / revenue;
}

class SeasonSummary {
  const SeasonSummary(this.label, this.revenue, this.expenses);

  final String label;
  final int revenue;
  final int expenses;

  int get profit => revenue - expenses;
}

/// An alert about the user's own farm, worked out from their records
/// (never stored as a record itself).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.at,
    required this.icon,
    required this.route,
    this.unread = false,
    this.tone = NotificationTone.neutral,
  });

  /// Stable id (e.g. `overdue:<activityId>`), used to remember it was read.
  final String id;
  final String title;
  final String body;

  /// When it became relevant (the task's date, today for current state).
  final DateTime at;
  final IconData icon;

  /// Where tapping it leads.
  final String route;
  final bool unread;
  final NotificationTone tone;

  AppNotification read() => AppNotification(
    id: id,
    title: title,
    body: body,
    at: at,
    icon: icon,
    route: route,
    tone: tone,
  );
}

enum NotificationTone { neutral, positive, warning }

class Transaction {
  const Transaction({
    required this.id,
    required this.title,
    required this.category,
    required this.amount,
    required this.date,
    required this.icon,
    this.party,
    this.method = 'Cash',
    this.field,
    this.note,
    this.reference,
    this.cropId,
  });

  final String id;
  final String title;
  final String category;

  /// The crop this money was for, when recorded against one.
  final String? cropId;

  /// Who was paid, or who paid us.
  final String? party;
  final String method;
  final String? field;
  final String? note;
  final String? reference;

  /// Positive = income, negative = expense (PKR).
  final int amount;
  final DateTime date;
  final IconData icon;

  bool get isIncome => amount > 0;
}

class InventoryItem {
  const InventoryItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.capacity,
    required this.reorderAt,
    required this.icon,
    this.category = 'Fertilizer',
    this.unitCost = 0,
    this.supplierId,
    this.location = 'Main store',
  });

  final String id;
  final String category;

  /// Average cost per unit (PKR).
  final int unitCost;
  final String? supplierId;
  final String location;
  final String name;
  final double quantity;
  final String unit;
  final double capacity;
  final double reorderAt;
  final IconData icon;

  bool get isLow => quantity <= reorderAt;
  double get level => capacity == 0 ? 0 : (quantity / capacity).clamp(0, 1);
  int get stockValue => (quantity * unitCost).round();

  InventoryItem copyWith({double? quantity, String? name, double? reorderAt}) =>
      InventoryItem(
        id: id,
        name: name ?? this.name,
        quantity: quantity ?? this.quantity,
        unit: unit,
        capacity: capacity,
        reorderAt: reorderAt ?? this.reorderAt,
        icon: icon,
        category: category,
        unitCost: unitCost,
        supplierId: supplierId,
        location: location,
      );
}
