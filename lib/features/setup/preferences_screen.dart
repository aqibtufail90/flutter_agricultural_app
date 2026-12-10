import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_shadows.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_chips.dart';
import '../../core/widgets/premium/premium_tiles.dart';
import '../../core/widgets/save_feedback.dart';
import '../../data/firestore/data_failure.dart';
import '../../state/setup_state.dart';
import 'setup_scaffold.dart';

class NotificationPref {
  const NotificationPref(this.key, this.title, this.body, this.icon);

  final String key;
  final String title;
  final String body;
  final IconData icon;
}

const notificationPrefs = [
  NotificationPref(
    'activity',
    'Farming activity reminders',
    'Sowing, fertilizer, spraying and harvest tasks.',
    PhosphorIconsRegular.calendarCheck,
  ),
  NotificationPref(
    'irrigation',
    'Irrigation reminders',
    'Canal turns and watering schedules by field.',
    PhosphorIconsRegular.drop,
  ),
  NotificationPref(
    'weather',
    'Weather alerts',
    'Frost, heat, heavy rain and wind warnings.',
    PhosphorIconsRegular.cloudLightning,
  ),
  NotificationPref(
    'crop',
    'Crop management',
    'Stage changes and timely crop-care tips.',
    PhosphorIconsRegular.plant,
  ),
  NotificationPref(
    'finance',
    'Financial reminders',
    'Pending payments, bills and monthly summaries.',
    PhosphorIconsRegular.wallet,
  ),
];

class PreferencesScreen extends ConsumerStatefulWidget {
  const PreferencesScreen({super.key});

  @override
  ConsumerState<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends ConsumerState<PreferencesScreen> {
  bool _saving = false;

  /// Saves the profile, workspace and first farm, then celebrates.
  Future<void> _finish() async {
    if (_saving) return;
    setState(() => _saving = true);
    final outcome = await saveWithFeedback(
      context,
      () => ref.read(setupProvider.notifier).complete(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (outcome == null) return;
    if (outcome == WriteOutcome.queuedOffline) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "You're offline. Your farm is saved on this device and will sync when you're back online.",
          ),
        ),
      );
    }
    context.go(Routes.setupComplete);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(setupProvider);
    final n = ref.read(setupProvider.notifier);
    // The master switch reads "on" while anything is enabled; flipping it
    // turns every category on or off together.
    final anyOn = s.notifications.values.any((v) => v);

    return SetupScaffold(
      step: 5,
      title: 'Stay Connected With Your Farm',
      subtitle:
          'Choose what GrowLedger reminds you about. You can fine-tune this anytime.',
      ctaLabel: 'Finish Setup',
      ctaIcon: PhosphorIconsBold.check,
      onCta: _finish,
      ctaLoading: _saving,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          decoration: BoxDecoration(
            gradient: AppColors.heroGradient,
            borderRadius: AppRadius.brLg,
            boxShadow: AppShadows.card,
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: AppRadius.brSm,
                ),
                child: const Icon(
                  PhosphorIconsFill.bellRinging,
                  color: AppColors.sprout,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'All notifications',
                      style: AppTypography.subtitle.copyWith(
                        color: Colors.white,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      '${s.notifications.values.where((v) => v).length} of ${notificationPrefs.length} enabled',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.textOnDarkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: anyOn,
                activeTrackColor: AppColors.fresh,
                inactiveTrackColor: Colors.white.withValues(alpha: 0.25),
                onChanged: (v) => n.update(
                  (s) => s.copyWith(
                    notifications: {
                      for (final p in notificationPrefs) p.key: v,
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final p in notificationPrefs) ...[
          _PrefCard(
            pref: p,
            value: s.notifications[p.key] ?? false,
            onChanged: (v) => n.setNotification(p.key, v),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 8),
        const InsightBanner(
          tone: BannerTone.info,
          icon: PhosphorIconsFill.bell,
          title: 'Alerts appear in the app',
          message:
              'Open the bell on your dashboard to see them. GrowLedger '
              'doesn\'t send SMS, WhatsApp or email messages.',
        ),
      ],
    );
  }
}

class _PrefCard extends StatelessWidget {
  const _PrefCard({
    required this.pref,
    required this.value,
    required this.onChanged,
  });

  final NotificationPref pref;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => onChanged(!value),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: value ? AppColors.lightGreen : AppColors.surfaceMuted,
              borderRadius: AppRadius.brSm,
            ),
            child: Icon(
              pref.icon,
              size: 21,
              color: value ? AppColors.forest : AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pref.title,
                  style: AppTypography.subtitle.copyWith(fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(pref.body, style: AppTypography.caption),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            label: pref.title,
            toggled: value,
            child: Switch(value: value, onChanged: onChanged),
          ),
        ],
      ),
    );
  }
}

/// The reminder switches, for the notification settings screen.
class NotificationPrefList extends StatelessWidget {
  const NotificationPrefList({
    super.key,
    required this.values,
    required this.onChanged,
  });

  final Map<String, bool> values;
  final void Function(String key, bool value) onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final p in notificationPrefs) ...[
          _PrefCard(
            pref: p,
            value: values[p.key] ?? false,
            onChanged: (v) => onChanged(p.key, v),
          ),
          const SizedBox(height: 10),
        ],
        const Align(
          alignment: Alignment.centerLeft,
          child: StatusChip(
            label: 'Saved to your account',
            icon: PhosphorIconsRegular.checkCircle,
            tone: ChipTone.positive,
          ),
        ),
      ],
    );
  }
}
