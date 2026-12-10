import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../data/models/models.dart';
import '../../state/app_state.dart';
import '../../state/modules_state.dart';
import '../../state/location_state.dart';
import '../../state/weather_state.dart';
import '../farms/farm_widgets.dart';
import 'weather_panel.dart';

// -----------------------------------------------------------------------------
// Weather dashboard
// -----------------------------------------------------------------------------

/// Weather at the user's location (or their farm): live from Open-Meteo,
/// refreshed every 30 minutes, with the time it was last updated.
class WeatherScreen extends ConsumerWidget {
  const WeatherScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(weatherProvider);
    final report = w.report;
    final notifier = ref.read(weatherProvider.notifier);
    final location = ref.watch(deviceLocationProvider);
    final locate = ref.read(deviceLocationProvider.notifier);

    final placeLine = switch (w.place?.source) {
      WeatherPlaceSource.device => 'Your current location',
      WeatherPlaceSource.saved => 'Your last known location',
      WeatherPlaceSource.farm => 'Your farm\'s location',
      null => 'Location needed',
    };
    final updateLocation = HeaderAction(
      icon: PhosphorIconsRegular.crosshair,
      tooltip: 'Update my location',
      onPressed: location.busy
          ? null
          : () => location.access == LocationAccess.granted
                ? locate.locate()
                : locate.requestAccess(),
    );

    if (report == null) {
      return PremiumPage(
        eyebrow: 'Weather',
        title: w.place?.display ?? 'Weather',
        subtitle: placeLine,
        actions: [updateLocation],
        onRefresh: () => notifier.refresh(force: true),
        children: const [WeatherPanel(), _Attribution()],
      );
    }

    final days = report.daily;
    final minLow = days.map((d) => d.low).reduce((a, b) => a < b ? a : b);
    final maxHigh = days.map((d) => d.high).reduce((a, b) => a > b ? a : b);
    final sprayDays = days.where((d) => d.sprayWindow).toList();
    final frost = days.where((d) => d.frostRisk).toList();
    final rain = days.where((d) => d.rainLikely).toList();
    final hot = days.where((d) => d.high >= 40).toList();
    return PremiumPage(
      eyebrow: 'Weather',
      title: w.place!.display,
      subtitle:
          '$placeLine · Updated ${Fmt.time(report.fetchedAt)} · ${days.length}-day forecast',
      actions: [updateLocation],
      onRefresh: () => notifier.refresh(force: true),
      children: [
        WeatherPanel(onTap: () => context.open(Routes.weatherDay(0))),
        if (report.hourly.isNotEmpty)
          Section(
            title: 'Next ${report.hourly.length} hours',
            child: SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: report.hourly.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final h = report.hourly[i];
                  final now = i == 0;
                  return Container(
                    width: 64,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: now ? AppColors.forest : Colors.white,
                      borderRadius: AppRadius.brLg,
                      border: Border.all(
                        color: now ? AppColors.forest : AppColors.border,
                      ),
                      boxShadow: now ? AppShadows.card : AppShadows.xs,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          now ? 'Now' : Fmt.time(h.time).replaceAll(':00', ''),
                          style: AppTypography.micro.copyWith(
                            color: now
                                ? AppColors.sprout
                                : AppColors.textSecondary,
                          ),
                        ),
                        Icon(
                          h.icon,
                          size: 22,
                          color: now
                              ? Colors.white
                              : (h.isDay
                                    ? const Color(0xFFE9A23B)
                                    : AppColors.textSecondary),
                        ),
                        Text(
                          '${h.temperature.round()}°',
                          style: AppTypography.numberS.copyWith(
                            color: now ? Colors.white : null,
                          ),
                        ),
                        Text(
                          (h.rainChance ?? 0) > 0 ? '${h.rainChance}%' : ' ',
                          style: AppTypography.micro.copyWith(
                            color: now ? AppColors.sprout : AppColors.water,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        Section(
          title: '${days.length}-day forecast',
          child: ListCard(
            dividerIndent: 16,
            children: [
              for (var i = 0; i < days.length; i++)
                Pressable(
                  onTap: () => context.open(Routes.weatherDay(i)),
                  scale: 0.99,
                  semanticLabel:
                      '${Fmt.weekdayLong(days[i].date)}, ${days[i].condition}',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 56,
                          child: Text(
                            i == 0 ? 'Today' : Fmt.weekday(days[i].date),
                            style: AppTypography.subtitle,
                          ),
                        ),
                        Icon(
                          days[i].icon,
                          size: 22,
                          color: days[i].rainLikely
                              ? AppColors.water
                              : const Color(0xFFE9A23B),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 38,
                          child: Text(
                            (days[i].rainChance ?? 0) > 0
                                ? '${days[i].rainChance}%'
                                : '',
                            style: AppTypography.micro.copyWith(
                              color: AppColors.water,
                            ),
                          ),
                        ),
                        Text(
                          '${days[i].low.round()}°',
                          style: AppTypography.caption,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, c) {
                              final span = (maxHigh - minLow) <= 0
                                  ? 1.0
                                  : (maxHigh - minLow);
                              final left =
                                  (days[i].low - minLow) / span * c.maxWidth;
                              final width =
                                  ((days[i].high - days[i].low) /
                                          span *
                                          c.maxWidth)
                                      .clamp(4.0, c.maxWidth);
                              return Stack(
                                children: [
                                  Container(
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceMuted,
                                      borderRadius: AppRadius.brPill,
                                    ),
                                  ),
                                  Positioned(
                                    left: left.clamp(0.0, c.maxWidth - width),
                                    width: width,
                                    child: Container(
                                      height: 6,
                                      decoration: BoxDecoration(
                                        borderRadius: AppRadius.brPill,
                                        gradient: const LinearGradient(
                                          colors: [
                                            AppColors.sprout,
                                            Color(0xFFE9A23B),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${days[i].high.round()}°',
                          style: AppTypography.numberS,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        Section(
          title: 'Farm advisories',
          subtitle: 'From this week\'s forecast',
          child: Column(
            children: [
              if (rain.isNotEmpty) ...[
                InsightBanner(
                  tone: BannerTone.info,
                  icon: PhosphorIconsFill.cloudRain,
                  title:
                      'Rain likely ${_dayName(rain.first, days)} · ${rain.first.rainMm.toStringAsFixed(1)} mm',
                  message:
                      'Hold fertilizer and sprays until it clears. Skip a planned irrigation if it rains.',
                  actionLabel: 'Irrigation schedule',
                  onAction: () => context.open(Routes.irrigationSchedule),
                ),
                const SizedBox(height: 10),
              ],
              if (frost.isNotEmpty) ...[
                InsightBanner(
                  tone: BannerTone.warning,
                  icon: PhosphorIconsFill.snowflake,
                  title:
                      'Frost risk ${_dayName(frost.first, days)} (low ${frost.first.low.round()}°)',
                  message:
                      'A light irrigation the evening before protects sensitive crops.',
                ),
                const SizedBox(height: 10),
              ],
              if (hot.isNotEmpty) ...[
                InsightBanner(
                  tone: BannerTone.warning,
                  icon: PhosphorIconsFill.thermometerHot,
                  title:
                      'Heat ${_dayName(hot.first, days)} (${hot.first.high.round()}°)',
                  message:
                      'Water early or late in the day and avoid midday field work.',
                ),
                const SizedBox(height: 10),
              ],
              InsightBanner(
                icon: PhosphorIconsFill.sprayBottle,
                title: sprayDays.isEmpty
                    ? 'No calm, dry spray days this week'
                    : '${sprayDays.length} good spray ${sprayDays.length == 1 ? 'day' : 'days'} this week',
                message: sprayDays.isEmpty
                    ? 'Wind or rain is expected every day. Check again tomorrow.'
                    : sprayDays.map((d) => _dayName(d, days)).join(' · '),
              ),
            ],
          ),
        ),
        const _SeasonRainfall(),
        const _Attribution(),
      ],
    );
  }

  static String _dayName(DailyForecast d, List<DailyForecast> days) =>
      identical(d, days.first) ? 'today' : Fmt.weekdayLong(d.date);
}

/// Rain that actually fell here month by month (Open-Meteo archive).
class _SeasonRainfall extends ConsumerWidget {
  const _SeasonRainfall();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rainfall = ref.watch(seasonRainfallProvider);
    return Section(
      title: 'Rainfall',
      subtitle: 'mm per month, last 6 months',
      child: AppCard(
        child: rainfall.when(
          skipLoadingOnRefresh: true,
          data: (months) => months.isEmpty
              ? const EmptyStateWidget(
                  compact: true,
                  icon: PhosphorIconsRegular.cloudRain,
                  title: 'No rainfall history',
                  message: 'There is no rainfall record for this place yet.',
                )
              : GroupedBarChart(
                  height: 140,
                  colors: const [AppColors.water],
                  valueFormatter: (v) => '${v.round()} mm',
                  groups: [
                    for (final m in months)
                      BarGroup(
                        m.complete
                            ? Fmt.monthShort(m.month.month)
                            : '${Fmt.monthShort(m.month.month)}*',
                        [m.mm],
                      ),
                  ],
                ),
          loading: () => const SizedBox(
            height: 140,
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
            ),
          ),
          error: (e, _) => ErrorStateWidget(
            title: 'Rainfall didn\'t load',
            message: e is WeatherFailure
                ? e.message
                : 'Check your connection and try again.',
            onRetry: () => ref.invalidate(seasonRainfallProvider),
          ),
        ),
      ),
    );
  }
}

class _Attribution extends StatelessWidget {
  const _Attribution();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Text(
        OpenMeteoClient.attribution,
        textAlign: TextAlign.center,
        style: AppTypography.micro.copyWith(color: AppColors.textTertiary),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Weather details for one day
// -----------------------------------------------------------------------------
class WeatherDayScreen extends ConsumerWidget {
  const WeatherDayScreen({super.key, required this.index});

  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(weatherProvider);
    final report = w.report;
    if (report == null || report.daily.isEmpty) {
      return const PremiumPage(
        eyebrow: 'Weather',
        title: 'Forecast',
        children: [WeatherPanel(), _Attribution()],
      );
    }
    final days = report.daily;
    final i = index.clamp(0, days.length - 1);
    final d = days[i];
    final good = {
      'Spraying': d.sprayWindow,
      'Irrigation': !d.rainLikely,
      'Harvesting': (d.rainChance ?? 0) < 30 && d.rainMm < 1,
      'Fertilizer': !d.rainLikely && d.windKmh < 15,
    };
    final feels = i == 0 ? report.current.feelsLike.round() : null;
    return PremiumPage(
      eyebrow: i == 0 ? 'Today' : Fmt.weekdayLong(d.date),
      title: d.condition,
      subtitle: '${Fmt.fullDate(d.date)} · ${w.place?.display ?? ''}',
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: AppColors.heroGradient,
            borderRadius: AppRadius.brXl,
            boxShadow: AppShadows.elevated,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${d.high.round()}°',
                      style: AppTypography.numberXL.copyWith(
                        color: Colors.white,
                        fontSize: 56,
                      ),
                    ),
                    Text(
                      [
                        'Low ${d.low.round()}°',
                        if (feels != null) 'feels $feels° now',
                      ].join(' · '),
                      style: AppTypography.body.copyWith(
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(d.icon, size: 76, color: const Color(0xFFFFD27A)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        InfoGrid(
          items: [
            InfoItem(
              'Rain chance',
              d.rainChance == null ? '—' : '${d.rainChance}%',
              icon: PhosphorIconsRegular.cloudRain,
            ),
            InfoItem(
              'Rainfall',
              '${d.rainMm.toStringAsFixed(1)} mm',
              icon: PhosphorIconsRegular.drop,
            ),
            InfoItem(
              'Max wind',
              '${d.windKmh.round()} km/h',
              icon: PhosphorIconsRegular.wind,
            ),
            InfoItem(
              'Humidity',
              d.humidity == null ? '—' : '${d.humidity}%',
              icon: PhosphorIconsRegular.dropHalfBottom,
            ),
            InfoItem(
              'UV index',
              d.uv == null ? '—' : d.uv!.toStringAsFixed(0),
              icon: PhosphorIconsRegular.sun,
            ),
            InfoItem(
              'Daylight',
              d.sunrise == null || d.sunset == null
                  ? '—'
                  : '${Fmt.time(d.sunrise!)} – ${Fmt.time(d.sunset!)}',
              icon: PhosphorIconsRegular.sunHorizon,
            ),
          ],
        ),
        const SizedBox(height: 12),
        InsightBanner(
          tone: d.rainLikely
              ? BannerTone.info
              : (d.frostRisk || d.high >= 40
                    ? BannerTone.warning
                    : BannerTone.positive),
          title: 'Advice for the day',
          message: d.advisory,
        ),
        Section(
          title: 'Good day for…',
          child: ResponsiveGrid(
            minItemWidth: 140,
            minColumns: 2,
            children: [
              for (final e in good.entries)
                AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(
                        e.value
                            ? PhosphorIconsFill.checkCircle
                            : PhosphorIconsFill.xCircle,
                        color: e.value ? AppColors.primary : AppColors.error,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(e.key, style: AppTypography.subtitle),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Previous day',
                icon: PhosphorIconsBold.caretLeft,
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.medium,
                onPressed: i == 0
                    ? null
                    : () => context.open(Routes.weatherDay(i - 1)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                label: 'Next day',
                trailingIcon: PhosphorIconsBold.caretRight,
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.medium,
                onPressed: i == days.length - 1
                    ? null
                    : () => context.open(Routes.weatherDay(i + 1)),
              ),
            ),
          ],
        ),
        Text(
          'Updated ${Fmt.time(report.fetchedAt)} · ${OpenMeteoClient.attribution}',
          textAlign: TextAlign.center,
          style: AppTypography.micro.copyWith(color: AppColors.textTertiary),
        ).paddingTop(20),
      ],
    );
  }
}

extension on Widget {
  Widget paddingTop(double v) => Padding(
    padding: EdgeInsets.only(top: v),
    child: this,
  );
}

// -----------------------------------------------------------------------------
// Irrigation
// -----------------------------------------------------------------------------
class IrrigationTile extends StatelessWidget {
  const IrrigationTile({super.key, required this.e, this.trailing});

  final IrrigationEvent e;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (e.status) {
      IrrigationStatus.scheduled => (AppColors.water, AppColors.waterSurface),
      IrrigationStatus.completed => (AppColors.forest, AppColors.mint),
      IrrigationStatus.skipped => (
        AppColors.textSecondary,
        AppColors.surfaceMuted,
      ),
    };
    return PremiumListTile(
      icon: e.status == IrrigationStatus.skipped
          ? PhosphorIconsRegular.xCircle
          : PhosphorIconsRegular.drop,
      iconColor: fg,
      iconBackground: bg,
      title: '${e.field} · ${e.crop}',
      subtitle:
          '${Fmt.relativeDay(e.date, Clock.now())}, ${Fmt.time(e.date)} · ${e.source} · ${e.method}',
      value: trailing != null
          ? null
          : (e.waterM3 == 0 ? '—' : '${Fmt.grouped(e.waterM3)} m³'),
      caption: trailing != null
          ? null
          : (e.durationMin == 0
                ? e.status.label
                : '${e.durationMin ~/ 60}h ${e.durationMin % 60}m'),
      trailing: trailing,
    );
  }
}

Future<void> showIrrigationSheet(
  BuildContext context, {
  required bool schedule,
}) async {
  final fields = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(allFieldsProvider);
  if (fields.isEmpty) {
    farmWithFieldsOrExplain(context);
    return;
  }
  return showAppBottomSheet<void>(
    context: context,
    title: schedule ? 'Schedule irrigation' : 'Log irrigation',
    subtitle: schedule
        ? 'Plan the next watering for a field.'
        : 'Record a watering that just happened.',
    maxHeightFactor: 0.94,
    builder: (context) => _IrrigationForm(schedule: schedule),
  );
}

class _IrrigationForm extends ConsumerStatefulWidget {
  const _IrrigationForm({required this.schedule});

  final bool schedule;

  @override
  ConsumerState<_IrrigationForm> createState() => _IrrigationFormState();
}

class _IrrigationFormState extends ConsumerState<_IrrigationForm> {
  // The sheet only opens when at least one field exists.
  late String _field = ref.read(allFieldsProvider).first.$2.name;
  String _source = 'Tubewell';
  String _method = 'Flood';
  double _hours = 3;
  late DateTime _date = widget.schedule
      ? Clock.now().add(const Duration(days: 1))
      : Clock.now();

  @override
  Widget build(BuildContext context) {
    final fields = ref.watch(farmsProvider).expand((f) => f.fields).toList();
    final f = fields.firstWhere(
      (x) => x.name == _field,
      orElse: () => fields.first,
    );
    final water =
        (_hours *
                (_source == 'Canal' ? 250 : 140) *
                (_method == 'Drip' ? 0.5 : 1))
            .round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SelectField(
          label: 'Field',
          value: _field,
          icon: PhosphorIconsRegular.mapPin,
          options: [for (final x in fields) x.name],
          onChanged: (v) => setState(() => _field = v),
        ),
        const SizedBox(height: 16),
        const FieldLabel('Water source'),
        ChoiceWrap<String>(
          options: const ['Canal', 'Tubewell', 'Rain-fed'],
          selected: _source,
          labelOf: (s) => s,
          onSelected: (s) => setState(() => _source = s),
        ),
        const SizedBox(height: 16),
        const FieldLabel('Method'),
        ChoiceWrap<String>(
          options: const ['Flood', 'Furrow', 'Basin', 'Drip'],
          selected: _method,
          labelOf: (s) => s,
          onSelected: (s) => setState(() => _method = s),
        ),
        const SizedBox(height: 16),
        const FieldLabel('Duration'),
        QuantityStepper(
          value: _hours,
          unit: 'hours',
          min: 0.5,
          max: 24,
          step: 0.5,
          onChanged: (v) => setState(() => _hours = v),
        ),
        if (widget.schedule) ...[
          const SizedBox(height: 16),
          DateField(
            label: 'Date',
            value: _date,
            onChanged: (d) => setState(() => _date = d),
          ),
        ],
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.waterSurface,
            borderRadius: AppRadius.brMd,
          ),
          child: Row(
            children: [
              const Icon(
                PhosphorIconsFill.drop,
                color: AppColors.water,
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'About ${Fmt.grouped(water)} m³ on ${Fmt.acres(f.acres)}',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        PrimaryButton(
          label: widget.schedule ? 'Add to schedule' : 'Save irrigation',
          icon: PhosphorIconsBold.drop,
          onPressed: () {
            ref
                .read(irrigationProvider.notifier)
                .add(
                  IrrigationEvent(
                    id: newDocId(),
                    field: _field,
                    crop: f.crop?.name ?? '—',
                    date: DateTime(_date.year, _date.month, _date.day, 7),
                    durationMin: (_hours * 60).round(),
                    source: _source,
                    method: _method,
                    waterM3: water,
                    status: widget.schedule
                        ? IrrigationStatus.scheduled
                        : IrrigationStatus.completed,
                  ),
                );
            Navigator.pop(context);
            showToast(
              context,
              widget.schedule
                  ? 'Irrigation scheduled for $_field.'
                  : 'Irrigation logged for $_field.',
              icon: PhosphorIconsFill.drop,
            );
          },
        ),
      ],
    );
  }
}

class IrrigationScreen extends ConsumerWidget {
  const IrrigationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(irrigationProvider);
    final today = Clock.today;
    final upcoming =
        events
            .where(
              (e) =>
                  e.status == IrrigationStatus.scheduled &&
                  !e.date.isBefore(today),
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    final done = events.where((e) => e.status == IrrigationStatus.completed);
    final thisMonth = DateTime(today.year, today.month);
    final monthUse = done
        .where((e) => !e.date.isBefore(thisMonth))
        .fold<int>(0, (a, e) => a + e.waterM3);
    // Each field with the last time it was watered, longest ago first.
    final lastWatered = <String, DateTime>{};
    for (final e in done) {
      final prev = lastWatered[e.field];
      if (prev == null || e.date.isAfter(prev)) lastWatered[e.field] = e.date;
    }
    final fields =
        [
          for (final (_, f) in ref.watch(allFieldsProvider))
            (f.name, f.crop, lastWatered[f.name]),
        ]..sort((a, b) {
          if (a.$3 == null) return -1;
          if (b.$3 == null) return 1;
          return a.$3!.compareTo(b.$3!);
        });
    int? daysSince(DateTime? d) => d == null
        ? null
        : today.difference(DateTime(d.year, d.month, d.day)).inDays;
    final overTen = fields.where((f) => (daysSince(f.$3) ?? 999) > 10).length;
    final months = [
      for (var i = 5; i >= 0; i--) DateTime(today.year, today.month - i),
    ];
    final byMonth = [
      for (final m in months)
        done
            .where((e) => e.date.year == m.year && e.date.month == m.month)
            .fold<int>(0, (a, e) => a + e.waterM3),
    ];
    return PremiumPage(
      eyebrow: 'Water management',
      title: 'Irrigation',
      subtitle: 'Canal turns and tubewell runs, field by field',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Log irrigation',
          onPressed: () => showIrrigationSheet(context, schedule: false),
        ),
      ],
      children: [
        HeroSummaryCard(
          icon: PhosphorIconsFill.drop,
          label: 'Next watering',
          value: upcoming.isEmpty ? 'None planned' : upcoming.first.field,
          caption: upcoming.isEmpty
              ? 'Schedule one from the planner'
              : '${Fmt.relativeDay(upcoming.first.date, today)}, ${Fmt.time(upcoming.first.date)} · ${upcoming.first.source}',
          metrics: [
            HeroMetric(
              'Used in ${Fmt.monthShort(today.month)}',
              '${Fmt.grouped(monthUse)} m³',
            ),
            HeroMetric('Planned', '${upcoming.length}'),
            HeroMetric('Dry 10+ days', '$overTen'),
          ],
        ),
        const SizedBox(height: 22),
        ShortcutRow(
          children: [
            ShortcutButton(
              icon: PhosphorIconsRegular.calendarPlus,
              label: 'Schedule',
              onTap: () => context.open(Routes.irrigationSchedule),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.clockCounterClockwise,
              label: 'History',
              onTap: () => context.open(Routes.irrigationHistory),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.cloudSun,
              label: 'Weather',
              onTap: () => context.open(Routes.weather),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.drop,
              label: 'Log now',
              onTap: () => showIrrigationSheet(context, schedule: false),
            ),
          ],
        ),
        Section(
          title: 'Fields',
          subtitle: 'When each field was last watered',
          child: fields.isEmpty
              ? const AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.mapTrifold,
                    title: 'No fields yet',
                    message: 'Add fields to your farm to track their watering.',
                  ),
                )
              : ListCard(
                  children: [
                    for (final (name, crop, last) in fields)
                      PremiumListTile(
                        icon: PhosphorIconsRegular.drop,
                        title: name,
                        subtitle: [
                          if (crop != null) crop.name,
                          last == null
                              ? 'No watering logged'
                              : 'Last watered ${Fmt.dayMonth(last)}',
                        ].join(' · '),
                        trailing: last == null
                            ? null
                            : (daysSince(last)! > 10
                                  ? StatusChip(
                                      label: '${daysSince(last)} days',
                                      tone: ChipTone.warning,
                                      dense: true,
                                    )
                                  : Text(
                                      daysSince(last) == 0
                                          ? 'Today'
                                          : '${daysSince(last)}d ago',
                                      style: AppTypography.numberS.copyWith(
                                        fontSize: 13,
                                      ),
                                    )),
                      ),
                  ],
                ),
        ),
        Section(
          title: 'Upcoming',
          actionLabel: 'Schedule',
          onAction: () => context.open(Routes.irrigationSchedule),
          child: upcoming.isEmpty
              ? AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.calendarBlank,
                    title: 'Nothing scheduled',
                    message: 'Plan canal turns and tubewell runs ahead.',
                    actionLabel: 'Schedule',
                    onAction: () =>
                        showIrrigationSheet(context, schedule: true),
                  ),
                )
              : ListCard(
                  children: [
                    for (final e in upcoming.take(3)) IrrigationTile(e: e),
                  ],
                ),
        ),
        if (byMonth.any((v) => v > 0))
          Section(
            title: 'Water used',
            subtitle: 'm³ per month, from your logs',
            child: AppCard(
              child: GroupedBarChart(
                height: 140,
                colors: const [AppColors.water],
                valueFormatter: (v) => '${Fmt.grouped(v)} m³',
                groups: [
                  for (var i = 0; i < months.length; i++)
                    BarGroup(Fmt.monthShort(months[i].month), [
                      byMonth[i].toDouble(),
                    ]),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class IrrigationScheduleScreen extends ConsumerWidget {
  const IrrigationScheduleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list =
        ref
            .watch(irrigationProvider)
            .where((e) => e.status == IrrigationStatus.scheduled)
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    final n = ref.read(irrigationProvider.notifier);
    final rainDay = ref
        .watch(weatherProvider)
        .report
        ?.daily
        .where((d) => d.rainLikely)
        .firstOrNull;
    return PremiumPage(
      eyebrow: 'Irrigation',
      title: 'Irrigation schedule',
      subtitle: '${list.length} waterings planned',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Schedule irrigation',
          onPressed: () => showIrrigationSheet(context, schedule: true),
        ),
      ],
      children: [
        if (rainDay != null) ...[
          InsightBanner(
            tone: BannerTone.info,
            icon: PhosphorIconsFill.cloudRain,
            title: 'Rain expected ${Fmt.weekdayLong(rainDay.date)}',
            message:
                'Waterings planned around ${Fmt.dayMonth(rainDay.date)} may not be needed.',
          ),
          const SizedBox(height: 16),
        ],
        if (list.isEmpty)
          AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.drop,
              title: 'Nothing scheduled',
              message: 'Plan the next watering for your fields.',
              actionLabel: 'Schedule irrigation',
              onAction: () => showIrrigationSheet(context, schedule: true),
            ),
          )
        else
          for (final (i, e) in list.indexed) ...[
            EntranceFade(
              index: i,
              child: AppCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    IrrigationTile(e: e),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              label: 'Skip',
                              size: AppButtonSize.small,
                              variant: AppButtonVariant.secondary,
                              onPressed: () {
                                n.replace(
                                  e.withStatus(IrrigationStatus.skipped),
                                );
                                showToast(
                                  context,
                                  'Skipped ${e.field}.',
                                  icon: PhosphorIconsFill.info,
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: AppButton(
                              label: 'Mark done',
                              size: AppButtonSize.small,
                              icon: PhosphorIconsBold.check,
                              onPressed: () {
                                n.replace(
                                  e.withStatus(IrrigationStatus.completed),
                                );
                                showToast(
                                  context,
                                  '${e.field} watered.',
                                  icon: PhosphorIconsFill.drop,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class IrrigationHistoryScreen extends ConsumerStatefulWidget {
  const IrrigationHistoryScreen({super.key});

  @override
  ConsumerState<IrrigationHistoryScreen> createState() =>
      _IrrigationHistoryState();
}

class _IrrigationHistoryState extends ConsumerState<IrrigationHistoryScreen> {
  int _field = 0;

  @override
  Widget build(BuildContext context) {
    final past =
        ref
            .watch(irrigationProvider)
            .where((e) => e.status != IrrigationStatus.scheduled)
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    final fields = [
      'All fields',
      ...{for (final e in past) e.field},
    ];
    final shown = _field == 0
        ? past
        : past.where((e) => e.field == fields[_field]).toList();
    final water = shown.fold<int>(0, (a, e) => a + e.waterM3);
    final hours = shown.fold<int>(0, (a, e) => a + e.durationMin) / 60;
    return PremiumPage(
      eyebrow: 'Irrigation',
      title: 'Irrigation history',
      subtitle: '${past.length} waterings recorded',
      filters: FilterBar(
        fullWidth: true,
        labels: fields,
        index: _field.clamp(0, fields.length - 1),
        onChanged: (i) => setState(() => _field = i),
      ),
      children: [
        MetricGrid(
          children: [
            MetricTile(
              icon: PhosphorIconsRegular.drop,
              value: '${Fmt.grouped(water)} m³',
              label: 'Water applied',
              tone: ChipTone.info,
            ),
            MetricTile(
              icon: PhosphorIconsRegular.timer,
              value: '${hours.toStringAsFixed(1)} h',
              label: 'Pumping time',
            ),
            MetricTile(
              icon: PhosphorIconsRegular.xCircle,
              value:
                  '${shown.where((e) => e.status == IrrigationStatus.skipped).length}',
              label: 'Skipped',
            ),
          ],
        ),
        const SizedBox(height: 20),
        shown.isEmpty
            ? const AppCard(
                child: EmptyStateWidget(
                  compact: true,
                  icon: PhosphorIconsRegular.drop,
                  title: 'No history yet',
                  message: 'Completed waterings appear here.',
                ),
              )
            : ListCard(children: [for (final e in shown) IrrigationTile(e: e)]),
      ],
    );
  }
}
