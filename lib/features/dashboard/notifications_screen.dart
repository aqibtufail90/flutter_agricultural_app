import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../data/models/models.dart';
import '../../state/alerts_state.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsState();
}

class _NotificationsState extends ConsumerState<NotificationsScreen> {
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(alertsProvider);
    final unreadCount = all.where((n) => n.unread).length;
    final shown = [
      for (var i = 0; i < all.length; i++)
        if (_filter == 0 ||
            (_filter == 1 && all[i].unread) ||
            (_filter == 2 && all[i].tone == NotificationTone.warning))
          i,
    ];
    return PremiumPage(
      eyebrow: 'Inbox',
      title: 'Notifications',
      subtitle: unreadCount == 0
          ? 'You\'re all caught up'
          : '$unreadCount unread',
      actions: [
        HeaderAction(
          icon: PhosphorIconsRegular.slidersHorizontal,
          tooltip: 'Notification settings',
          onPressed: () => context.open(Routes.notificationSettings),
        ),
      ],
      filters: FilterBar(
        fullWidth: true,
        labels: const ['All', 'Unread', 'Alerts'],
        index: _filter,
        onChanged: (i) => setState(() => _filter = i),
      ),
      children: [
        if (unreadCount > 0)
          Align(
            alignment: Alignment.centerRight,
            child: TextAction(
              label: 'Mark all as read',
              icon: PhosphorIconsBold.checks,
              onPressed: () => markAllAlertsRead(ref),
            ),
          ),
        const SizedBox(height: 8),
        if (shown.isEmpty)
          const AppCard(
            child: EmptyStateWidget(
              compact: true,
              icon: PhosphorIconsRegular.bellSlash,
              title: 'Nothing here',
              message:
                  'Overdue tasks, low stock, wages due, harvests and weather '
                  'warnings for your farm appear here.',
            ),
          )
        else
          for (final i in shown) ...[
            EntranceFade(
              index: i,
              child: _NotificationCard(
                n: all[i],
                unread: all[i].unread,
                onTap: () {
                  markAlertRead(ref, all[i].id);
                  context.open(all[i].route);
                },
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.n,
    required this.unread,
    required this.onTap,
  });

  final AppNotification n;
  final bool unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (n.tone) {
      NotificationTone.warning => (
        AppColors.warningText,
        AppColors.warningSurface,
      ),
      NotificationTone.positive => (AppColors.forest, AppColors.lightGreen),
      NotificationTone.neutral => (AppColors.forest, AppColors.mint),
    };
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      semanticLabel: n.title,
      child: AnimatedContainer(
        duration: AppMotion.medium,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: unread ? AppColors.mint : Colors.white,
          borderRadius: AppRadius.brLg,
          border: Border.all(
            color: unread ? AppColors.lightGreen : AppColors.border,
          ),
          boxShadow: unread ? AppShadows.card : AppShadows.xs,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBadge(
              icon: n.icon,
              size: 42,
              color: fg,
              background: unread ? Colors.white : bg,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(n.title, style: AppTypography.subtitle),
                      ),
                      if (unread)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.fresh,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    n.body,
                    style: AppTypography.caption.copyWith(height: 1.45),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        Fmt.relativeDay(n.at, Clock.today),
                        style: AppTypography.micro.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'View',
                        style: AppTypography.label.copyWith(
                          color: AppColors.primary,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        PhosphorIconsBold.caretRight,
                        size: 11,
                        color: AppColors.primary,
                      ),
                    ],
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
