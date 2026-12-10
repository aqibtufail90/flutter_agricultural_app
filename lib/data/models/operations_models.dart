import 'package:flutter/widgets.dart';

// -----------------------------------------------------------------------------
// Inventory
// -----------------------------------------------------------------------------

enum StockDirection {
  stockIn('Stock in'),
  stockOut('Stock out');

  const StockDirection(this.label);
  final String label;
}

class StockMovement {
  const StockMovement({
    required this.id,
    required this.itemId,
    required this.direction,
    required this.quantity,
    required this.date,
    required this.party,
    this.note,
    this.amount,
  });

  final String id;
  final String itemId;
  final StockDirection direction;
  final double quantity;
  final DateTime date;

  /// Supplier for stock in; field or use for stock out.
  final String party;
  final String? note;

  /// Purchase value for stock in (PKR).
  final int? amount;
}

class Supplier {
  const Supplier({
    required this.id,
    required this.name,
    required this.contact,
    required this.phone,
    required this.location,
    required this.categories,
    required this.rating,
    required this.since,
    required this.totalSpend,
    required this.icon,
  });

  final String id;
  final String name;
  final String contact;
  final String phone;
  final String location;
  final List<String> categories;
  final double rating;
  final int since;
  final int totalSpend;
  final IconData icon;
}

enum PurchaseStatus {
  delivered('Delivered'),
  pending('On the way'),
  partial('Part delivered');

  const PurchaseStatus(this.label);
  final String label;
}

class Purchase {
  const Purchase({
    required this.id,
    required this.supplierId,
    required this.itemName,
    required this.quantity,
    required this.unit,
    required this.amount,
    required this.date,
    required this.status,
    this.invoice,
  });

  final String id;
  final String supplierId;
  final String itemName;
  final double quantity;
  final String unit;
  final int amount;
  final DateTime date;
  final PurchaseStatus status;
  final String? invoice;
}

// -----------------------------------------------------------------------------
// Workforce
// -----------------------------------------------------------------------------

enum WorkerType {
  permanent('Permanent'),
  seasonal('Seasonal'),
  daily('Daily wage');

  const WorkerType(this.label);
  final String label;
}

class Worker {
  const Worker({
    required this.id,
    required this.name,
    required this.role,
    required this.phone,
    required this.type,
    required this.wage,
    required this.wageUnit,
    required this.joined,
    required this.field,
    required this.skills,
    required this.attendanceRate,
    this.cnic,
    this.village,
  });

  final String id;
  final String name;
  final String role;
  final String phone;
  final WorkerType type;

  /// PKR per [wageUnit].
  final int wage;
  final String wageUnit;
  final DateTime joined;
  final String field;
  final List<String> skills;
  final double attendanceRate;
  final String? cnic;
  final String? village;
}

enum AttendanceStatus {
  present('Present'),
  halfDay('Half day'),
  absent('Absent'),
  leave('On leave');

  const AttendanceStatus(this.label);
  final String label;
}

class LaborPayment {
  const LaborPayment({
    required this.id,
    required this.workerId,
    required this.amount,
    required this.date,
    required this.period,
    required this.method,
    required this.paid,
  });

  final String id;
  final String workerId;
  final int amount;
  final DateTime date;
  final String period;
  final String method;
  final bool paid;

  LaborPayment markPaid(DateTime on) => LaborPayment(
    id: id,
    workerId: workerId,
    amount: amount,
    date: on,
    period: period,
    method: method,
    paid: true,
  );
}

// -----------------------------------------------------------------------------
// Equipment
// -----------------------------------------------------------------------------

enum EquipmentStatus {
  active('Active'),
  maintenance('In service'),
  idle('Idle');

  const EquipmentStatus(this.label);
  final String label;
}

class Equipment {
  const Equipment({
    required this.id,
    required this.name,
    required this.type,
    required this.model,
    required this.year,
    required this.status,
    required this.hours,
    required this.serviceInterval,
    required this.lastServiceHours,
    required this.icon,
    required this.value,
    required this.fuel,
    this.image,
    this.operator,
    this.registration,
  });

  final String id;
  final String name;
  final String type;
  final String model;
  final int year;
  final EquipmentStatus status;

  /// Engine hours on the meter.
  final int hours;
  final int serviceInterval;
  final int lastServiceHours;
  final IconData icon;

  /// Current estimated value (PKR).
  final int value;
  final String fuel;
  final String? image;
  final String? operator;
  final String? registration;

  int get hoursSinceService => hours - lastServiceHours;
  int get hoursToService => serviceInterval - hoursSinceService;
  double get serviceProgress =>
      (hoursSinceService / serviceInterval).clamp(0.0, 1.0);
  bool get serviceDue => hoursToService <= 25;

  Equipment copyWith({EquipmentStatus? status, int? lastServiceHours}) =>
      Equipment(
        id: id,
        name: name,
        type: type,
        model: model,
        year: year,
        status: status ?? this.status,
        hours: hours,
        serviceInterval: serviceInterval,
        lastServiceHours: lastServiceHours ?? this.lastServiceHours,
        icon: icon,
        value: value,
        fuel: fuel,
        image: image,
        operator: operator,
        registration: registration,
      );
}

enum MaintenanceKind {
  service('Service'),
  repair('Repair'),
  inspection('Inspection');

  const MaintenanceKind(this.label);
  final String label;
}

class MaintenanceRecord {
  const MaintenanceRecord({
    required this.id,
    required this.equipmentId,
    required this.title,
    required this.date,
    required this.kind,
    required this.done,
    this.cost,
    this.vendor,
    this.notes,
  });

  final String id;
  final String equipmentId;
  final String title;
  final DateTime date;
  final MaintenanceKind kind;
  final bool done;
  final int? cost;
  final String? vendor;
  final String? notes;

  MaintenanceRecord complete(DateTime on) => MaintenanceRecord(
    id: id,
    equipmentId: equipmentId,
    title: title,
    date: on,
    kind: kind,
    done: true,
    cost: cost,
    vendor: vendor,
    notes: notes,
  );
}

// -----------------------------------------------------------------------------
// Irrigation
// -----------------------------------------------------------------------------

enum IrrigationStatus {
  scheduled('Scheduled'),
  completed('Completed'),
  skipped('Skipped');

  const IrrigationStatus(this.label);
  final String label;
}

class IrrigationEvent {
  const IrrigationEvent({
    required this.id,
    required this.field,
    required this.crop,
    required this.date,
    required this.durationMin,
    required this.source,
    required this.method,
    required this.waterM3,
    required this.status,
  });

  final String id;
  final String field;
  final String crop;
  final DateTime date;
  final int durationMin;
  final String source;
  final String method;

  /// Water applied, cubic metres.
  final int waterM3;
  final IrrigationStatus status;

  IrrigationEvent withStatus(IrrigationStatus s) => IrrigationEvent(
    id: id,
    field: field,
    crop: crop,
    date: date,
    durationMin: durationMin,
    source: source,
    method: method,
    waterM3: waterM3,
    status: s,
  );
}

class SoilMoisture {
  const SoilMoisture(this.field, this.crop, this.moisture, this.lastWatered);

  final String field;
  final String crop;

  /// 0–1 of field capacity.
  final double moisture;
  final DateTime lastWatered;

  bool get needsWater => moisture < 0.4;
}
