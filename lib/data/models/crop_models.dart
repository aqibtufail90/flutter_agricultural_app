import 'package:flutter/widgets.dart';

import 'models.dart';

/// One stage in a crop's growth cycle.
class CropStage {
  const CropStage(this.name, this.startDay, this.description, this.icon);

  final String name;

  /// Day after sowing on which the stage typically begins.
  final int startDay;
  final String description;
  final IconData icon;
}

/// A recorded harvest, with its sale value.
class HarvestRecord {
  const HarvestRecord({
    required this.id,
    required this.crop,
    required this.field,
    required this.date,
    required this.quantity,
    required this.unit,
    required this.pricePerUnit,
    required this.buyer,
    this.grade = 'A',
    this.cropId,
  });

  final String id;
  final CropType crop;
  final String? cropId;
  final String field;
  final DateTime date;
  final double quantity;
  final String unit;

  /// PKR per [unit].
  final int pricePerUnit;
  final String buyer;
  final String grade;

  int get value => (quantity * pricePerUnit).round();
}

/// Yield per acre for one crop in one season, against the district average.
class YieldRecord {
  const YieldRecord(
    this.crop,
    this.season,
    this.perAcre,
    this.districtAvg,
    this.unit,
  );

  final CropType crop;
  final String season;
  final double perAcre;
  final double districtAvg;
  final String unit;

  double get vsDistrict => districtAvg == 0 ? 0 : perAcre / districtAvg - 1;
}
