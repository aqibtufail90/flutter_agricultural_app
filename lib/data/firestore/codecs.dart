import '../catalog/catalog.dart';
import '../catalog/categories.dart';
import '../models/models.dart';
import 'workspace_collection.dart';

/// How each kind of farm record is stored under `workspaces/{wsId}/…`.
///
/// Conventions: dates are Timestamps, money is whole PKR, enums are stored
/// by name, crops by catalog id; icons are never stored (they follow from
/// the category). `createdBy`, `createdAt` and `updatedAt` are added by
/// [WorkspaceCollection].
abstract final class Codecs {
  static String? _blank(String? s) =>
      s == null || s.trim().isEmpty ? null : s.trim();

  // ------------------------------------------------------------- activities
  static final activities = DocCodec<FarmActivity>(
    collection: 'activities',
    idOf: (a) => a.id,
    compare: (a, b) => a.date.compareTo(b.date),
    encode: (a) => {
      'title': a.title.trim(),
      'category': a.category.name,
      'farm': a.farm,
      'field': a.field,
      'date': ts(a.date),
      // "Overdue" is worked out from the date, never stored.
      'status': a.status == ActivityStatus.overdue
          ? ActivityStatus.scheduled.name
          : a.status.name,
      'assignee': _blank(a.assignee),
      'notes': _blank(a.notes),
      'cost': a.cost,
    },
    decode: (id, m) {
      final d = DocData(m);
      return FarmActivity(
        id: id,
        title: d.str('title'),
        category: d.enumOf(
          'category',
          ActivityCategory.values,
          ActivityCategory.maintenance,
        ),
        farm: d.str('farm'),
        field: d.str('field'),
        date: d.date('date'),
        status: d.enumOf(
          'status',
          ActivityStatus.values,
          ActivityStatus.scheduled,
        ),
        assignee: d.strOrNull('assignee'),
        notes: d.strOrNull('notes'),
        cost: d.intOrNull('cost'),
      );
    },
  );

  // ------------------------------------------------------------------ crops
  static final crops = DocCodec<ActiveCrop>(
    collection: 'crops',
    idOf: (c) => c.id,
    compare: (a, b) => a.harvestOn.compareTo(b.harvestOn),
    encode: (c) => {
      'cropId': c.crop.id,
      'farmId': c.farmId,
      'variety': c.variety.trim(),
      'field': c.field,
      'acres': c.acres,
      'sownOn': ts(c.sownOn),
      'harvestOn': ts(c.harvestOn),
      'expectedYield': c.expectedYield,
      'yieldUnit': c.yieldUnit,
    },
    decode: (id, m) {
      final d = DocData(m);
      final sown = d.date('sownOn');
      return ActiveCrop(
        id: id,
        crop: Catalog.cropById(d.strOrNull('cropId')) ?? Catalog.other,
        farmId: d.str('farmId'),
        variety: d.str('variety'),
        field: d.str('field'),
        acres: d.dbl('acres'),
        sownOn: sown,
        harvestOn:
            d.dateOrNull('harvestOn') ?? sown.add(const Duration(days: 120)),
        expectedYield: d.dbl('expectedYield'),
        yieldUnit: d.str('yieldUnit', 'maunds/acre'),
      );
    },
  );

  static final harvests = DocCodec<HarvestRecord>(
    collection: 'harvests',
    idOf: (h) => h.id,
    compare: (a, b) => b.date.compareTo(a.date),
    encode: (h) => {
      'crop': h.crop.id,
      'cropId': h.cropId,
      'field': h.field,
      'date': ts(h.date),
      'quantity': h.quantity,
      'unit': h.unit,
      'pricePerUnit': h.pricePerUnit,
      'buyer': h.buyer.trim(),
      'grade': h.grade,
    },
    decode: (id, m) {
      final d = DocData(m);
      return HarvestRecord(
        id: id,
        crop: Catalog.cropById(d.strOrNull('crop')) ?? Catalog.other,
        cropId: d.strOrNull('cropId'),
        field: d.str('field'),
        date: d.date('date'),
        quantity: d.dbl('quantity'),
        unit: d.str('unit', 'maunds'),
        pricePerUnit: d.integer('pricePerUnit'),
        buyer: d.str('buyer'),
        grade: d.str('grade', 'A'),
      );
    },
  );

  // ---------------------------------------------------------------- finance
  static final transactions = DocCodec<Transaction>(
    collection: 'transactions',
    idOf: (t) => t.id,
    compare: (a, b) => b.date.compareTo(a.date),
    encode: (t) => {
      'title': t.title.trim(),
      'category': t.category,
      'amount': t.amount,
      'date': ts(t.date),
      'party': _blank(t.party),
      'method': t.method,
      'field': _blank(t.field),
      'note': _blank(t.note),
      'reference': _blank(t.reference),
      'cropId': t.cropId,
    },
    decode: (id, m) {
      final d = DocData(m);
      final category = d.str('category');
      return Transaction(
        id: id,
        title: d.str('title', category),
        category: category,
        amount: d.integer('amount'),
        date: d.date('date'),
        icon: Categories.iconFor(category),
        party: d.strOrNull('party'),
        method: d.str('method', 'Cash'),
        field: d.strOrNull('field'),
        note: d.strOrNull('note'),
        reference: d.strOrNull('reference'),
        cropId: d.strOrNull('cropId'),
      );
    },
  );

  static final budgets = DocCodec<Budget>(
    collection: 'budgets',
    idOf: (b) => b.id,
    encode: (b) => {'category': b.category, 'amount': b.amount},
    decode: (id, m) {
      final d = DocData(m);
      return Budget(category: d.str('category'), amount: d.integer('amount'));
    },
  );

  // -------------------------------------------------------------- inventory
  static final inventory = DocCodec<InventoryItem>(
    collection: 'inventory',
    idOf: (i) => i.id,
    compare: (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    encode: (i) => {
      'name': i.name.trim(),
      'category': i.category,
      'quantity': i.quantity,
      'unit': i.unit,
      'capacity': i.capacity,
      'reorderAt': i.reorderAt,
      'unitCost': i.unitCost,
      'supplierId': i.supplierId,
      'location': i.location,
    },
    decode: (id, m) {
      final d = DocData(m);
      final category = d.str('category', 'Supplies');
      return InventoryItem(
        id: id,
        name: d.str('name'),
        category: category,
        quantity: d.dbl('quantity'),
        unit: d.str('unit'),
        capacity: d.dbl('capacity'),
        reorderAt: d.dbl('reorderAt'),
        unitCost: d.integer('unitCost'),
        supplierId: d.strOrNull('supplierId'),
        location: d.str('location', 'Main store'),
        icon: Categories.iconFor(category),
      );
    },
  );

  static final stockMovements = DocCodec<StockMovement>(
    collection: 'stockMovements',
    idOf: (s) => s.id,
    compare: (a, b) => b.date.compareTo(a.date),
    encode: (s) => {
      'itemId': s.itemId,
      'direction': s.direction.name,
      'quantity': s.quantity,
      'date': ts(s.date),
      'party': s.party.trim(),
      'note': _blank(s.note),
      'amount': s.amount,
    },
    decode: (id, m) {
      final d = DocData(m);
      return StockMovement(
        id: id,
        itemId: d.str('itemId'),
        direction: d.enumOf(
          'direction',
          StockDirection.values,
          StockDirection.stockIn,
        ),
        quantity: d.dbl('quantity'),
        date: d.date('date'),
        party: d.str('party'),
        note: d.strOrNull('note'),
        amount: d.intOrNull('amount'),
      );
    },
  );

  static final purchases = DocCodec<Purchase>(
    collection: 'purchases',
    idOf: (p) => p.id,
    compare: (a, b) => b.date.compareTo(a.date),
    encode: (p) => {
      'supplierId': p.supplierId,
      'itemName': p.itemName.trim(),
      'quantity': p.quantity,
      'unit': p.unit,
      'amount': p.amount,
      'date': ts(p.date),
      'status': p.status.name,
      'invoice': _blank(p.invoice),
    },
    decode: (id, m) {
      final d = DocData(m);
      return Purchase(
        id: id,
        supplierId: d.str('supplierId'),
        itemName: d.str('itemName'),
        quantity: d.dbl('quantity'),
        unit: d.str('unit'),
        amount: d.integer('amount'),
        date: d.date('date'),
        status: d.enumOf(
          'status',
          PurchaseStatus.values,
          PurchaseStatus.delivered,
        ),
        invoice: d.strOrNull('invoice'),
      );
    },
  );

  static final suppliers = DocCodec<Supplier>(
    collection: 'suppliers',
    idOf: (s) => s.id,
    compare: (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    encode: (s) => {
      'name': s.name.trim(),
      'contact': s.contact.trim(),
      'phone': s.phone.trim(),
      'location': s.location.trim(),
      'categories': s.categories,
    },
    decode: (id, m) {
      final d = DocData(m);
      final categories = d.strings('categories');
      return Supplier(
        id: id,
        name: d.str('name'),
        contact: d.str('contact'),
        phone: d.str('phone'),
        location: d.str('location'),
        categories: categories,
        // Totals and "since" are worked out from purchases and dates.
        rating: 0,
        since: (d.dateOrNull('createdAt') ?? Clock.now()).year,
        totalSpend: 0,
        icon: categories.isEmpty
            ? Categories.iconFor('Supplies')
            : Categories.iconFor(categories.first),
      );
    },
  );

  // -------------------------------------------------------------- workforce
  static final workers = DocCodec<Worker>(
    collection: 'workers',
    idOf: (w) => w.id,
    compare: (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    encode: (w) => {
      'name': w.name.trim(),
      'role': w.role.trim(),
      'phone': w.phone.trim(),
      'type': w.type.name,
      'wage': w.wage,
      'wageUnit': w.wageUnit,
      'joined': ts(w.joined),
      'field': w.field,
      'skills': w.skills,
      'cnic': _blank(w.cnic),
      'village': _blank(w.village),
    },
    decode: (id, m) {
      final d = DocData(m);
      return Worker(
        id: id,
        name: d.str('name'),
        role: d.str('role'),
        phone: d.str('phone'),
        type: d.enumOf('type', WorkerType.values, WorkerType.daily),
        wage: d.integer('wage'),
        wageUnit: d.str('wageUnit', 'day'),
        joined: d.date('joined'),
        field: d.str('field'),
        skills: d.strings('skills'),
        // Worked out from attendance records.
        attendanceRate: 0,
        cnic: d.strOrNull('cnic'),
        village: d.strOrNull('village'),
      );
    },
  );

  static final laborPayments = DocCodec<LaborPayment>(
    collection: 'laborPayments',
    idOf: (p) => p.id,
    compare: (a, b) => b.date.compareTo(a.date),
    encode: (p) => {
      'workerId': p.workerId,
      'amount': p.amount,
      'date': ts(p.date),
      'period': p.period,
      'method': p.method,
      'paid': p.paid,
    },
    decode: (id, m) {
      final d = DocData(m);
      return LaborPayment(
        id: id,
        workerId: d.str('workerId'),
        amount: d.integer('amount'),
        date: d.date('date'),
        period: d.str('period'),
        method: d.str('method', 'Cash'),
        paid: d.flag('paid'),
      );
    },
  );

  // -------------------------------------------------------------- equipment
  static final equipment = DocCodec<Equipment>(
    collection: 'equipment',
    idOf: (e) => e.id,
    compare: (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    encode: (e) => {
      'name': e.name.trim(),
      'type': e.type,
      'model': e.model.trim(),
      'year': e.year,
      'status': e.status.name,
      'hours': e.hours,
      'serviceInterval': e.serviceInterval,
      'lastServiceHours': e.lastServiceHours,
      'value': e.value,
      'fuel': e.fuel,
      'operator': _blank(e.operator),
      'registration': _blank(e.registration),
    },
    decode: (id, m) {
      final d = DocData(m);
      final type = d.str('type', 'Tractor');
      return Equipment(
        id: id,
        name: d.str('name'),
        type: type,
        model: d.str('model'),
        year: d.integer('year', Clock.now().year),
        status: d.enumOf(
          'status',
          EquipmentStatus.values,
          EquipmentStatus.active,
        ),
        hours: d.integer('hours'),
        serviceInterval: d.integer('serviceInterval', 250).clamp(1, 100000),
        lastServiceHours: d.integer('lastServiceHours'),
        icon: Categories.iconFor(type),
        value: d.integer('value'),
        fuel: d.str('fuel', 'Diesel'),
        operator: d.strOrNull('operator'),
        registration: d.strOrNull('registration'),
      );
    },
  );

  static final maintenance = DocCodec<MaintenanceRecord>(
    collection: 'maintenance',
    idOf: (r) => r.id,
    compare: (a, b) => b.date.compareTo(a.date),
    encode: (r) => {
      'equipmentId': r.equipmentId,
      'title': r.title.trim(),
      'date': ts(r.date),
      'kind': r.kind.name,
      'done': r.done,
      'cost': r.cost,
      'vendor': _blank(r.vendor),
      'notes': _blank(r.notes),
    },
    decode: (id, m) {
      final d = DocData(m);
      return MaintenanceRecord(
        id: id,
        equipmentId: d.str('equipmentId'),
        title: d.str('title'),
        date: d.date('date'),
        kind: d.enumOf('kind', MaintenanceKind.values, MaintenanceKind.service),
        done: d.flag('done'),
        cost: d.intOrNull('cost'),
        vendor: d.strOrNull('vendor'),
        notes: d.strOrNull('notes'),
      );
    },
  );

  // ------------------------------------------------------------- irrigation
  static final irrigation = DocCodec<IrrigationEvent>(
    collection: 'irrigation',
    idOf: (e) => e.id,
    compare: (a, b) => b.date.compareTo(a.date),
    encode: (e) => {
      'field': e.field,
      'crop': e.crop,
      'date': ts(e.date),
      'durationMin': e.durationMin,
      'source': e.source,
      'method': e.method,
      'waterM3': e.waterM3,
      'status': e.status.name,
    },
    decode: (id, m) {
      final d = DocData(m);
      return IrrigationEvent(
        id: id,
        field: d.str('field'),
        crop: d.str('crop'),
        date: d.date('date'),
        durationMin: d.integer('durationMin'),
        source: d.str('source'),
        method: d.str('method'),
        waterM3: d.integer('waterM3'),
        status: d.enumOf(
          'status',
          IrrigationStatus.values,
          IrrigationStatus.scheduled,
        ),
      );
    },
  );

  // ------------------------------------------------------------ price notes
  static final priceNotes = DocCodec<PriceNote>(
    collection: 'priceNotes',
    idOf: (p) => p.id,
    compare: (a, b) => b.date.compareTo(a.date),
    encode: (p) => {
      'crop': p.crop.id,
      'market': p.market.trim(),
      'price': p.price,
      'unit': p.unit,
      'date': ts(p.date),
      'note': _blank(p.note),
    },
    decode: (id, m) {
      final d = DocData(m);
      return PriceNote(
        id: id,
        crop: Catalog.cropById(d.strOrNull('crop')) ?? Catalog.other,
        market: d.str('market'),
        price: d.integer('price'),
        unit: d.str('unit', '40 kg'),
        date: d.date('date'),
        note: d.strOrNull('note'),
      );
    },
  );

  // --------------------------------------------- saved marketplace listings
  /// Listings the user hearted; the document id is the listing id.
  static final savedListings = DocCodec<String>(
    collection: 'savedListings',
    idOf: (id) => id,
    encode: (_) => const {},
    decode: (id, _) => id,
  );
}
