import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../core/widgets/cards/weather_card.dart';
import '../../state/location_state.dart';
import '../../state/weather_state.dart';

/// The dashboard's weather: the live forecast card, or what is needed to
/// get one (location access, a connection). Never blocks the rest of the
/// dashboard, and never shows weather it doesn't have.
class WeatherPanel extends ConsumerWidget {
  const WeatherPanel({super.key, this.onTap});

  /// Opens the full forecast; defaults to the weather screen.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(weatherProvider);
    final report = w.report;
    final place = w.place;
    if (report != null && place != null) {
      return WeatherCard(
        report: report,
        placeLabel: place.display,
        refreshing: w.loading,
        refreshError: w.error?.message,
        onTap: onTap ?? () => context.open(Routes.weather),
      );
    }
    final weather = ref.read(weatherProvider.notifier);
    if (place != null) {
      if (w.error != null && !w.loading) {
        return WeatherStatusCard(
          icon: PhosphorIconsFill.cloudSlash,
          title: 'Weather unavailable',
          message: w.error!.message,
          actionLabel: 'Try again',
          onAction: () => weather.refresh(force: true),
        );
      }
      return WeatherStatusCard(
        icon: PhosphorIconsFill.cloudSun,
        busy: true,
        title: 'Loading weather…',
        message: 'Getting the forecast for ${place.display}.',
      );
    }
    return const LocationNeededCard();
  }
}

/// Shown where weather would be when no place is known yet: explains why
/// and offers the one action that fixes it.
class LocationNeededCard extends ConsumerWidget {
  const LocationNeededCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(deviceLocationProvider);
    final notifier = ref.read(deviceLocationProvider.notifier);
    if (loc.busy || loc.access == null) {
      return const WeatherStatusCard(
        icon: PhosphorIconsFill.mapPin,
        busy: true,
        title: 'Finding your location…',
        message: 'Local weather appears as soon as your position is known.',
      );
    }
    return switch (loc.access!) {
      LocationAccess.granted => WeatherStatusCard(
        icon: PhosphorIconsFill.crosshair,
        title: 'Couldn\'t find your location',
        message:
            loc.failure?.message ??
            'Your position isn\'t available right now. Please try again.',
        actionLabel: 'Try again',
        onAction: notifier.locate,
      ),
      LocationAccess.denied => WeatherStatusCard(
        icon: PhosphorIconsFill.mapPin,
        title: 'See your local weather',
        message:
            'Allow location access to see the weather where you are. '
            'It is only used while you use the app.',
        actionLabel: 'Allow location',
        onAction: notifier.requestAccess,
      ),
      LocationAccess.deniedForever => WeatherStatusCard(
        icon: PhosphorIconsFill.lockSimple,
        title: 'Location is blocked',
        message:
            'Location access for GrowLedger is off in your device settings. '
            'Allow it "While using the app" to see local weather.',
        actionLabel: 'Open settings',
        onAction: notifier.openSettings,
      ),
      LocationAccess.serviceOff => WeatherStatusCard(
        icon: PhosphorIconsFill.crosshair,
        title: 'Location is turned off',
        message:
            'Turn on your device\'s location to see the weather where you are.',
        actionLabel: 'Turn on location',
        onAction: notifier.openSettings,
      ),
    };
  }
}
