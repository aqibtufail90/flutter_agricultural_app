import 'package:flutter/animation.dart';

/// Shared animation timings so every interaction moves with the same rhythm.
abstract final class AppMotion {
  /// Taps, toggles and colour changes.
  static const Duration fast = Duration(milliseconds: 160);

  /// Selection changes, chips, small layout shifts.
  static const Duration medium = Duration(milliseconds: 260);

  /// Tab indicator slides, cards entering, sheet content.
  static const Duration slow = Duration(milliseconds: 380);

  /// Charts drawing in, hero imagery settling.
  static const Duration chart = Duration(milliseconds: 900);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutQuart;
  static const Curve spring = Curves.easeOutBack;
}

/// Icon sizes used across the app.
abstract final class AppIconSize {
  static const double xs = 14;
  static const double sm = 16;
  static const double md = 20;
  static const double lg = 24;
  static const double xl = 28;
}
