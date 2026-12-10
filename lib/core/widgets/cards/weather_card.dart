import 'package:flutter/material.dart';

import '../../../data/models/models.dart';
import '../../icons/phosphor_icons.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_shadows.dart';
import '../../theme/app_typography.dart';
import '../../utils/formatters.dart';
import '../pressable.dart';

/// The one deep-green hero surface on the dashboard: current conditions
/// at the weather place, today's range and a farming advisory worked out
/// from the forecast.
class WeatherCard extends StatelessWidget {
  const WeatherCard({
    super.key,
    required this.report,
    required this.placeLabel,
    this.refreshing = false,
    this.refreshError,
    this.onTap,
  });

  final WeatherReport report;
  final String placeLabel;

  /// A newer forecast is downloading.
  final bool refreshing;

  /// The last refresh failed: the card still shows [report], marked as old.
  final String? refreshError;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final now = report.current;
    final today = report.today;
    final updated = 'Updated ${Fmt.time(report.fetchedAt)}';
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      semanticLabel:
          'Weather in $placeLabel: ${now.temperature.round()} degrees, ${now.condition}',
      child: Container(
        decoration: BoxDecoration(
          gradient: AppColors.heroGradient,
          borderRadius: AppRadius.brXl,
          boxShadow: AppShadows.elevated,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Decorative field contours
            Positioned.fill(child: CustomPaint(painter: _ContourPainter())),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        PhosphorIconsFill.mapPin,
                        size: 14,
                        color: AppColors.sprout,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          placeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption.copyWith(
                            color: AppColors.textOnDarkMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (refreshing)
                        const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child: SizedBox(
                            width: 10,
                            height: 10,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.6,
                              color: AppColors.sprout,
                            ),
                          ),
                        ),
                      Text(
                        updated,
                        style: AppTypography.caption.copyWith(
                          color: AppColors.textOnDarkMuted,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                              '${now.temperature.round()}°',
                              style: AppTypography.display.copyWith(
                                color: Colors.white,
                                fontSize: 50,
                                height: 1.05,
                                letterSpacing: -2,
                              ),
                            ),
                            Text(
                              now.condition,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.title.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [
                                'Feels ${now.feelsLike.round()}°',
                                if (today != null)
                                  'H ${today.high.round()}°  ·  L ${today.low.round()}°',
                              ].join('  ·  '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(
                                color: AppColors.textOnDarkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 8, right: 6),
                        child: Icon(
                          now.icon,
                          size: 76,
                          color: now.isDay
                              ? const Color(0xFFFFD27A)
                              : Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _Metric(
                        icon: PhosphorIconsRegular.dropHalfBottom,
                        label: 'Humidity',
                        value: '${now.humidity}%',
                      ),
                      const SizedBox(width: 8),
                      _Metric(
                        icon: PhosphorIconsRegular.wind,
                        label: 'Wind',
                        value: '${now.windKmh.round()} km/h',
                      ),
                      const SizedBox(width: 8),
                      _Metric(
                        icon: PhosphorIconsRegular.cloudRain,
                        label: 'Rain today',
                        value: today?.rainChance == null
                            ? '${today?.rainMm.toStringAsFixed(1) ?? '0'} mm'
                            : '${today!.rainChance}%',
                      ),
                    ],
                  ),
                  if (today?.sunrise != null && today?.sunset != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          PhosphorIconsRegular.sunHorizon,
                          size: 15,
                          color: AppColors.sprout,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Sunrise ${Fmt.time(today!.sunrise!)}  ·  Sunset ${Fmt.time(today.sunset!)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption.copyWith(
                              color: AppColors.textOnDarkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (today != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius: AppRadius.brSm,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            PhosphorIconsFill.plant,
                            size: 16,
                            color: AppColors.sprout,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              today.advisory,
                              style: AppTypography.caption.copyWith(
                                color: Colors.white,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (refreshError != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          PhosphorIconsRegular.warningCircle,
                          size: 14,
                          color: Color(0xFFFFD27A),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Couldn\'t refresh: $refreshError',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.micro.copyWith(
                              color: AppColors.textOnDarkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The weather card's frame without a forecast: locating, loading, or a
/// problem with an action to fix it.
class WeatherStatusCard extends StatelessWidget {
  const WeatherStatusCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.busy = false,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String title;
  final String message;
  final bool busy;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: AppRadius.brXl,
        boxShadow: AppShadows.elevated,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _ContourPainter())),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (busy)
                      const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColors.sprout,
                        ),
                      )
                    else
                      Icon(icon, size: 24, color: AppColors.sprout),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: AppTypography.title.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.textOnDarkMuted,
                    height: 1.4,
                  ),
                ),
                if (actionLabel != null || secondaryLabel != null) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (actionLabel != null)
                        _DarkButton(
                          label: actionLabel!,
                          filled: true,
                          onTap: onAction,
                        ),
                      if (secondaryLabel != null)
                        _DarkButton(label: secondaryLabel!, onTap: onSecondary),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DarkButton extends StatelessWidget {
  const _DarkButton({required this.label, this.onTap, this.filled = false});

  final String label;
  final VoidCallback? onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: filled ? Colors.white : Colors.white.withValues(alpha: 0.10),
          borderRadius: AppRadius.brPill,
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        ),
        child: Text(
          label,
          style: AppTypography.subtitle.copyWith(
            color: filled ? AppColors.forest : Colors.white,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: AppRadius.brSm,
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 17, color: AppColors.sprout),
            const SizedBox(width: 5),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: AppTypography.numberS.copyWith(
                        color: Colors.white,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: AppTypography.micro.copyWith(
                        color: AppColors.textOnDarkMuted,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContourPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.05);
    for (var i = 0; i < 7; i++) {
      final y = size.height * 0.15 + i * 26;
      final path = Path()
        ..moveTo(size.width * 0.35, y + 40)
        ..quadraticBezierTo(
          size.width * 0.7,
          y - 30,
          size.width * 1.05,
          y + 10,
        );
      canvas.drawPath(path, p);
    }
    canvas.drawCircle(
      Offset(size.width * 0.95, -10),
      120,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                AppColors.fresh.withValues(alpha: 0.22),
                AppColors.fresh.withValues(alpha: 0),
              ],
            ).createShader(
              Rect.fromCircle(
                center: Offset(size.width * 0.95, -10),
                radius: 120,
              ),
            ),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
