import 'package:flutter/widgets.dart';

/// Soft, green-tinted shadows. Kept subtle so cards read as layered paper,
/// not floating plastic.
abstract final class AppShadows {
  static const List<BoxShadow> none = [];

  static const List<BoxShadow> xs = [
    BoxShadow(color: Color(0x0A14251A), blurRadius: 3, offset: Offset(0, 1)),
  ];

  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0x0D14532D), blurRadius: 24, offset: Offset(0, 8)),
    BoxShadow(color: Color(0x0614251A), blurRadius: 2, offset: Offset(0, 1)),
  ];

  static const List<BoxShadow> elevated = [
    BoxShadow(color: Color(0x1A14532D), blurRadius: 36, offset: Offset(0, 16)),
    BoxShadow(color: Color(0x0A14251A), blurRadius: 4, offset: Offset(0, 2)),
  ];

  static const List<BoxShadow> button = [
    BoxShadow(color: Color(0x3314532D), blurRadius: 20, offset: Offset(0, 8)),
  ];

  static const List<BoxShadow> nav = [
    BoxShadow(color: Color(0x1214251A), blurRadius: 30, offset: Offset(0, 10)),
    BoxShadow(color: Color(0x0814251A), blurRadius: 3, offset: Offset(0, 1)),
  ];

  static List<BoxShadow> focusRing(Color color) => [
    BoxShadow(color: color.withValues(alpha: 0.14), spreadRadius: 4),
  ];
}
