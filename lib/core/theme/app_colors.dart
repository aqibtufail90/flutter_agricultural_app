import 'package:flutter/material.dart';

/// GrowLedger colour system.
///
/// Green communicates growth and trust, white carries the surfaces.
/// Amber and red are reserved strictly for semantic statuses.
abstract final class AppColors {
  // Brand greens
  static const Color forest = Color(0xFF14532D);
  static const Color forestDeep = Color(0xFF0F3F22);
  static const Color forestSoft = Color(0xFF166534);
  static const Color primary = Color(0xFF16A34A);
  static const Color fresh = Color(0xFF22C55E);
  static const Color lightGreen = Color(0xFFDCFCE7);
  static const Color mint = Color(0xFFF0FDF4);
  static const Color sprout = Color(0xFF86EFAC);

  // Surfaces
  static const Color white = Color(0xFFFFFFFF);
  static const Color background = Color(0xFFF7FAF7);
  static const Color card = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF2F6F2);

  // Text
  static const Color textPrimary = Color(0xFF14251A);
  static const Color textSecondary = Color(0xFF718078);
  static const Color textTertiary = Color(0xFFA2AFA7);
  static const Color textOnDark = Color(0xFFFFFFFF);
  static const Color textOnDarkMuted = Color(0xB3FFFFFF);

  // Lines
  static const Color border = Color(0xFFE5EDE6);
  static const Color borderStrong = Color(0xFFD3DED5);
  static const Color divider = Color(0xFFEEF3EF);

  // Semantic
  static const Color success = Color(0xFF16A34A);
  static const Color successSurface = Color(0xFFDCFCE7);
  static const Color warning = Color(0xFFE9A23B);
  static const Color warningSurface = Color(0xFFFDF4E4);
  static const Color warningText = Color(0xFFA86A12);
  static const Color error = Color(0xFFDC5252);
  static const Color errorSurface = Color(0xFFFCECEC);
  static const Color water = Color(0xFF5B9BD5);
  static const Color waterSurface = Color(0xFFE8F1FA);

  /// A restrained, monochrome green ramp for charts (dark → light).
  static const List<Color> chartRamp = [
    Color(0xFF14532D),
    Color(0xFF16A34A),
    Color(0xFF22C55E),
    Color(0xFF4ADE80),
    Color(0xFF86EFAC),
    Color(0xFFBBF7D0),
  ];

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1B6B3A), forest],
  );

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF17643A), forest, forestDeep],
    stops: [0, 0.55, 1],
  );

  /// Scrim used on top of photography so overlaid text stays legible.
  static const LinearGradient photoScrim = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x00000000), Color(0x22000000), Color(0xB30B2414)],
    stops: [0.35, 0.6, 1],
  );
}
