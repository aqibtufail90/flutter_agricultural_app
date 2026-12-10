import 'package:flutter/widgets.dart';

import '../../core/icons/phosphor_icons.dart';

/// Option lists offered by forms (what a user can choose, never what they
/// have). Records store the label; the icon is looked up from it here.
abstract final class Categories {
  static const expense = <(String, IconData)>[
    ('Fertilizer', PhosphorIconsRegular.flask),
    ('Seeds', PhosphorIconsRegular.plant),
    ('Labour', PhosphorIconsRegular.usersThree),
    ('Fuel & irrigation', PhosphorIconsRegular.gasPump),
    ('Crop protection', PhosphorIconsRegular.sprayBottle),
    ('Equipment', PhosphorIconsRegular.tractor),
    ('Maintenance', PhosphorIconsRegular.wrench),
    ('Land & rent', PhosphorIconsRegular.mapTrifold),
    ('Other expense', PhosphorIconsRegular.receipt),
  ];

  static const income = <(String, IconData)>[
    ('Crop sale', PhosphorIconsRegular.handCoins),
    ('Subsidy', PhosphorIconsRegular.bank),
    ('Equipment rental', PhosphorIconsRegular.tractor),
    ('Livestock', PhosphorIconsRegular.cow),
    ('Other income', PhosphorIconsRegular.coins),
  ];

  static const paymentMethods = [
    'Cash',
    'Bank transfer',
    'Cheque',
    'JazzCash',
    'Easypaisa',
  ];

  static const inventory = <(String, IconData)>[
    ('Fertilizer', PhosphorIconsRegular.flask),
    ('Seeds', PhosphorIconsRegular.plant),
    ('Crop protection', PhosphorIconsRegular.sprayBottle),
    ('Fuel', PhosphorIconsRegular.gasPump),
    ('Supplies', PhosphorIconsRegular.archive),
  ];

  static const equipmentTypes = <(String, IconData)>[
    ('Tractor', PhosphorIconsRegular.tractor),
    ('Sprayer', PhosphorIconsRegular.sprayBottle),
    ('Tillage', PhosphorIconsRegular.gear),
    ('Irrigation', PhosphorIconsRegular.drop),
    ('Transport', PhosphorIconsRegular.truck),
    ('Harvester', PhosphorIconsRegular.grains),
  ];

  static final Map<String, IconData> _icons = {
    for (final list in [inventory, equipmentTypes, income, expense])
      for (final (label, icon) in list) label: icon,
  };

  /// The icon for a category or type label; a neutral icon for labels this
  /// version doesn't know.
  static IconData iconFor(String label, {IconData? fallback}) =>
      _icons[label] ?? fallback ?? PhosphorIconsRegular.tag;

  static Map<String, IconData> asMap(List<(String, IconData)> list) => {
    for (final (l, i) in list) l: i,
  };
}
