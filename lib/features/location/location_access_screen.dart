import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui.dart';
import '../../state/location_state.dart';

/// The location step shown right after signing in, when GrowLedger isn't
/// allowed to use the device's location yet.
///
/// It asks the system for permission as soon as it opens (no extra tap),
/// then explains whatever the answer was. The user can always continue
/// without location; the router moves on by itself once permission is
/// given or the step is skipped.
class LocationAccessScreen extends ConsumerStatefulWidget {
  const LocationAccessScreen({super.key});

  @override
  ConsumerState<LocationAccessScreen> createState() =>
      _LocationAccessScreenState();
}

class _LocationAccessScreenState extends ConsumerState<LocationAccessScreen> {
  /// The system prompt is shown once automatically; after that only when the
  /// user taps "Ask again".
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(deviceLocationProvider, (_, next) => _autoAsk(next));
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _autoAsk(ref.read(deviceLocationProvider)),
    );
  }

  void _autoAsk(DeviceLocation s) {
    if (_asked || !mounted || !s.gateOpen) return;
    if (s.access == LocationAccess.denied && !s.busy) {
      _asked = true;
      ref.read(deviceLocationProvider.notifier).requestAccess();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(deviceLocationProvider);
    final notifier = ref.read(deviceLocationProvider.notifier);
    final waiting = s.access == null || s.busy || (!_asked && _askable(s));
    final (IconData icon, String title, String message) = waiting
        ? (
            PhosphorIconsFill.mapPin,
            'Allow location access',
            'GrowLedger uses your location to show the weather where you are. '
                'Choose "While using the app" in the prompt.',
          )
        : switch (s.access) {
            LocationAccess.serviceOff => (
              PhosphorIconsFill.crosshair,
              'Location is turned off',
              'Your device\'s location is switched off, so GrowLedger can\'t '
                  'find local weather. Turn it on, then come back here.',
            ),
            LocationAccess.deniedForever => (
              PhosphorIconsFill.lockSimple,
              'Location is blocked',
              'Location access for GrowLedger is turned off in your device '
                  'settings. Open Settings, choose Permissions → Location and '
                  'allow it "While using the app".',
            ),
            _ => (
              PhosphorIconsFill.mapPin,
              'Location not allowed',
              'Without your location, weather can\'t follow where you farm. '
                  'You can allow it any time from the weather card.',
            ),
          };
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 32, 28, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: const BoxDecoration(
                      color: AppColors.mint,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 40, color: AppColors.forest),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AppTypography.h3,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMuted,
                  ),
                  const SizedBox(height: 20),
                  const _Point(
                    icon: PhosphorIconsRegular.cloudSun,
                    text: 'Live weather and forecast for your area',
                  ),
                  const _Point(
                    icon: PhosphorIconsRegular.eyeSlash,
                    text: 'Only while you use the app, never in the background',
                  ),
                  const _Point(
                    icon: PhosphorIconsRegular.lockSimple,
                    text: 'Saved only to your own account',
                  ),
                  const SizedBox(height: 24),
                  if (waiting) ...[
                    const SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(strokeWidth: 2.6),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      s.requesting
                          ? 'Waiting for your answer…'
                          : 'Checking location access…',
                      style: AppTypography.caption,
                    ),
                  ] else ...[
                    switch (s.access) {
                      LocationAccess.serviceOff => PrimaryButton(
                        label: 'Turn on location',
                        icon: PhosphorIconsBold.gear,
                        onPressed: notifier.openSettings,
                      ),
                      LocationAccess.deniedForever => PrimaryButton(
                        label: 'Open settings',
                        icon: PhosphorIconsBold.gear,
                        onPressed: notifier.openSettings,
                      ),
                      _ => PrimaryButton(
                        label: 'Allow location',
                        icon: PhosphorIconsBold.mapPin,
                        onPressed: notifier.requestAccess,
                      ),
                    },
                    const SizedBox(height: 8),
                    TextAction(
                      label: 'Continue without location',
                      onPressed: notifier.skip,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static bool _askable(DeviceLocation s) => s.access == LocationAccess.denied;
}

class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppTypography.body)),
        ],
      ),
    );
  }
}
