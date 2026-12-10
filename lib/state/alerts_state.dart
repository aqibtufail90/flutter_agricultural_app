import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/icons/phosphor_icons.dart';
import '../core/router/routes.dart';
import '../core/utils/formatters.dart';
import '../data/models/models.dart';
import 'account_state.dart';
import 'app_state.dart';
import 'modules_state.dart';
import 'weather_state.dart';

/// In-app alerts, worked out live from the farm's own records and the
/// forecast: overdue and today's tasks, irrigation due, crops close to
/// harvest, low stock, unpaid wages, machines due for service, and rain or
/// frost tomorrow. Each kind follows the user's notification settings.
///
/// Nothing is invented and nothing is stored except which alerts were read.
final alertsProvider = Provider<List<AppNotification>>((ref) {
  final prefs = ref.watch(
    currentProfileProvider.select((p) => p.notifications),
  );
  final read = ref.watch(currentProfileProvider.select((p) => p.readAlerts));
  bool on(String key) => prefs[key] ?? true;
  final today = Clock.today;
  final tomorrow = today.add(const Duration(days: 1));
  final out = <AppNotification>[];

  if (on('activity')) {
    for (final a in ref.watch(activitiesProvider)) {
      if (a.status == ActivityStatus.overdue) {
        out.add(
          AppNotification(
            id: 'overdue:${a.id}',
            title: 'Overdue: ${a.title}',
            body:
                '${a.field} · was due ${Fmt.relativeDay(a.date, today).toLowerCase()}.',
            at: a.date,
            icon: PhosphorIconsFill.warningCircle,
            tone: NotificationTone.warning,
            route: Routes.activity(a.id),
          ),
        );
      } else if (a.status != ActivityStatus.completed &&
          Clock.isSameDay(a.date, today)) {
        out.add(
          AppNotification(
            id: 'today:${a.id}',
            title: 'Today: ${a.title}',
            body: '${a.field} · ${Fmt.time(a.date)}',
            at: a.date,
            icon: PhosphorIconsFill.calendarCheck,
            route: Routes.activity(a.id),
          ),
        );
      }
    }
    for (final i in ref.watch(inventoryProvider).where((i) => i.isLow)) {
      out.add(
        AppNotification(
          id: 'low:${i.id}:${i.quantity}',
          title: '${i.name} is running low',
          body:
              '${Fmt.grouped(i.quantity)} ${i.unit} left (reorder at ${Fmt.grouped(i.reorderAt)}).',
          at: today,
          icon: PhosphorIconsFill.package,
          tone: NotificationTone.warning,
          route: Routes.inventoryItem(i.id),
        ),
      );
    }
    for (final e
        in ref
            .watch(equipmentProvider)
            .where(
              (e) => e.serviceDue && e.status != EquipmentStatus.maintenance,
            )) {
      out.add(
        AppNotification(
          id: 'service:${e.id}:${e.lastServiceHours}',
          title: '${e.name} is due for service',
          body: e.hoursToService <= 0
              ? '${-e.hoursToService} hours past its service interval.'
              : 'Service in ${e.hoursToService} engine hours.',
          at: today,
          icon: PhosphorIconsFill.wrench,
          tone: NotificationTone.warning,
          route: Routes.equipmentItem(e.id),
        ),
      );
    }
  }

  if (on('irrigation')) {
    for (final e in ref.watch(irrigationProvider)) {
      if (e.status == IrrigationStatus.scheduled &&
          !e.date.isAfter(tomorrow.add(const Duration(days: 1))) &&
          !e.date.isBefore(today)) {
        out.add(
          AppNotification(
            id: 'irrigation:${e.id}',
            title:
                'Irrigation ${Fmt.relativeDay(e.date, today).toLowerCase()}: ${e.field}',
            body: '${Fmt.time(e.date)} · ${e.durationMin} min · ${e.source}',
            at: e.date,
            icon: PhosphorIconsFill.drop,
            route: Routes.irrigationSchedule,
          ),
        );
      }
    }
  }

  if (on('crop')) {
    for (final c in ref.watch(activeCropsProvider)) {
      if (c.daysToHarvest <= 7) {
        out.add(
          AppNotification(
            id: 'harvest:${c.id}',
            title: c.daysToHarvest == 0
                ? '${c.crop.name} is due for harvest'
                : '${c.crop.name} harvest in ${c.daysToHarvest} days',
            body: '${c.field} · ${Fmt.acres(c.acres)}',
            at: c.harvestOn,
            icon: PhosphorIconsFill.plant,
            tone: NotificationTone.positive,
            route: Routes.crop(c.id),
          ),
        );
      }
    }
  }

  if (on('finance')) {
    final workers = {for (final w in ref.watch(workersProvider)) w.id: w};
    for (final p in ref.watch(laborPaymentsProvider).where((p) => !p.paid)) {
      out.add(
        AppNotification(
          id: 'wages:${p.id}',
          title: 'Wages due: ${workers[p.workerId]?.name ?? 'worker'}',
          body: '${Fmt.rs(p.amount)} for ${p.period}.',
          at: p.date,
          icon: PhosphorIconsFill.money,
          route: Routes.laborPayments,
        ),
      );
    }
  }

  if (on('weather')) {
    final days = ref.watch(weatherProvider).report?.daily ?? const [];
    final next = days
        .where((d) => Clock.isSameDay(d.date, tomorrow))
        .firstOrNull;
    if (next != null && next.rainLikely) {
      out.add(
        AppNotification(
          id: 'rain:${Fmt.dayMonth(next.date)}',
          title: 'Rain likely tomorrow',
          body:
              '${next.rainChance ?? 0}% chance, ${next.rainMm.toStringAsFixed(1)} mm. Hold sprays and fertilizer.',
          at: today,
          icon: PhosphorIconsFill.cloudRain,
          route: Routes.weatherDay(1),
        ),
      );
    }
    if (next != null && next.frostRisk) {
      out.add(
        AppNotification(
          id: 'frost:${Fmt.dayMonth(next.date)}',
          title: 'Frost risk tomorrow night',
          body:
              'Low of ${next.low.round()}°. A light evening irrigation protects sensitive crops.',
          at: today,
          icon: PhosphorIconsFill.snowflake,
          tone: NotificationTone.warning,
          route: Routes.weatherDay(1),
        ),
      );
    }
  }

  out.sort((a, b) => b.at.compareTo(a.at));
  return [
    for (final n in out)
      read.contains(n.id)
          ? n
          : AppNotification(
              id: n.id,
              title: n.title,
              body: n.body,
              at: n.at,
              icon: n.icon,
              route: n.route,
              tone: n.tone,
              unread: true,
            ),
  ];
});

final unreadAlertsProvider = Provider<int>(
  (ref) => ref.watch(alertsProvider).where((n) => n.unread).length,
);

/// Marks every current alert as read (saved to the profile, so it holds on
/// every device).
Future<void> markAllAlertsRead(WidgetRef ref) async {
  final repo = ref.read(profileRepositoryProvider);
  if (repo == null) return;
  final ids = {for (final n in ref.read(alertsProvider)) n.id};
  try {
    await repo.saveReadAlerts(ids);
  } on DataFailure catch (e) {
    reportWriteError(e);
  }
}

/// Marks one alert as read, keeping only ids that are still current.
Future<void> markAlertRead(WidgetRef ref, String id) async {
  final repo = ref.read(profileRepositoryProvider);
  if (repo == null) return;
  final current = {for (final n in ref.read(alertsProvider)) n.id};
  final read = ref.read(currentProfileProvider).readAlerts;
  if (read.contains(id)) return;
  try {
    await repo.saveReadAlerts({...read.intersection(current), id});
  } on DataFailure catch (e) {
    reportWriteError(e);
  }
}
