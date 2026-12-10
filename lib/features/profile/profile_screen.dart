import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../core/widgets/brand.dart';
import '../../state/app_state.dart';
import '../../state/auth_state.dart';
import '../../data/models/models.dart';
import '../../state/account_state.dart';
import '../auth/legal_sheet.dart';
import '../setup/preferences_screen.dart';
import '../setup/profile_setup_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(currentProfileProvider);
    final farm = ref.watch(selectedFarmProvider);
    final farms = ref.watch(farmsProvider);
    final enabled = s.notifications.values.where((v) => v).length;
    final totalAcres = farms.fold<double>(0, (a, f) => a + f.acres);
    final side = Responsive.sidePadding(context);

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: _ProfileHeader(
              state: s,
              onEdit: () => context.open(Routes.editProfile),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: side),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Stats strip
                  Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: AppRadius.brLg,
                        border: Border.all(
                          color: AppColors.border.withValues(alpha: 0.7),
                        ),
                        boxShadow: AppShadows.elevated,
                      ),
                      child: Row(
                        children: [
                          _Stat(value: '${farms.length}', label: 'Farms'),
                          const _Sep(),
                          _Stat(value: Fmt.grouped(totalAcres), label: 'Acres'),
                          const _Sep(),
                          _Stat(value: '${s.crops.length}', label: 'Crops'),
                          const _Sep(),
                          _Stat(
                            value: s.experience.isEmpty
                                ? '–'
                                : s.experience.replaceAll(' yrs', ''),
                            label: 'Years',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SettingsGroup(
                    title: 'Personal details',
                    children: [
                      SettingsTile(
                        icon: PhosphorIconsRegular.identificationCard,
                        title: 'Full name & role',
                        subtitle: '${s.fullName} · ${s.role.label}',
                        onTap: () => context.open(Routes.editProfile),
                      ),
                      SettingsTile(
                        icon: PhosphorIconsRegular.envelopeSimple,
                        title: 'Email',
                        value: s.email,
                        onTap: () => context.open(Routes.editProfile),
                      ),
                      SettingsTile(
                        icon: PhosphorIconsRegular.phone,
                        title: 'Phone',
                        value: s.phone,
                        onTap: () => context.open(Routes.editProfile),
                      ),
                      SettingsTile(
                        icon: PhosphorIconsRegular.userGear,
                        title: 'Account settings',
                        subtitle: 'Sign-in, connected accounts, your data',
                        onTap: () => context.open(Routes.accountSettings),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SettingsGroup(
                    title: 'Farm information',
                    children: [
                      SettingsTile(
                        icon: PhosphorIconsRegular.barn,
                        title: 'My farms',
                        subtitle: farm?.name ?? 'Add your first farm',
                        value:
                            '${farms.length} ${farms.length == 1 ? 'farm' : 'farms'}',
                        onTap: () => context.open(Routes.farms),
                      ),
                      if (farm != null) ...[
                        SettingsTile(
                          icon: PhosphorIconsRegular.ruler,
                          title: 'Farm size',
                          value: Fmt.acres(farm.acres),
                          onTap: () => context.open(Routes.editFarm(farm.id)),
                        ),
                        SettingsTile(
                          icon: PhosphorIconsRegular.mapPin,
                          title: 'Farm location',
                          value: farm.location,
                          onTap: () => context.open(Routes.farmMap(farm.id)),
                        ),
                      ],
                      SettingsTile(
                        icon: PhosphorIconsRegular.usersThree,
                        title: 'Farm members',
                        subtitle: 'Only you',
                        onTap: () => context.open(Routes.members),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SettingsGroup(
                    title: 'Preferences',
                    children: [
                      SettingsTile(
                        icon: PhosphorIconsRegular.bell,
                        title: 'Notifications',
                        value: '$enabled of ${notificationPrefs.length} on',
                        onTap: () => context.open(Routes.notificationSettings),
                      ),
                      SettingsTile(
                        icon: PhosphorIconsRegular.globeHemisphereEast,
                        title: 'Language',
                        value: s.language,
                        onTap: () => context.open(Routes.language),
                      ),
                      SettingsTile(
                        icon: PhosphorIconsRegular.ruler,
                        title: 'Measurement units',
                        value: 'Acres · Rs',
                        onTap: () => context.open(Routes.units),
                      ),
                      const SettingsTile(
                        icon: PhosphorIconsRegular.sun,
                        title: 'Appearance',
                        subtitle: 'Dark theme is not available yet',
                        value: 'Light',
                        showChevron: false,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SettingsGroup(
                    title: 'Account & support',
                    children: [
                      SettingsTile(
                        icon: PhosphorIconsRegular.crown,
                        title: 'Your plan',
                        trailing: const StatusChip(
                          label: 'FREE',
                          tone: ChipTone.positive,
                          dense: true,
                        ),
                        onTap: () => context.open(Routes.plans),
                      ),
                      SettingsTile(
                        icon: PhosphorIconsRegular.shieldCheck,
                        title: 'Privacy & security',
                        subtitle: 'Password, devices, data export',
                        onTap: () => context.open(Routes.security),
                      ),
                      SettingsTile(
                        icon: PhosphorIconsRegular.headset,
                        title: 'Help & support',
                        subtitle: 'Guides, FAQs and contact',
                        onTap: () => context.open(Routes.help),
                      ),
                      SettingsTile(
                        icon: PhosphorIconsRegular.lockSimple,
                        title: 'Privacy policy',
                        onTap: () => showLegalSheet(context, LegalDoc.privacy),
                      ),
                      SettingsTile(
                        icon: PhosphorIconsRegular.info,
                        title: 'About GrowLedger',
                        value: 'v1.0.0',
                        onTap: () => context.open(Routes.about),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SettingsGroup(
                    children: [
                      SettingsTile(
                        icon: PhosphorIconsRegular.signOut,
                        title: 'Sign out',
                        destructive: true,
                        onTap: () async {
                          final ok = await confirmAction(
                            context,
                            title: 'Sign out of GrowLedger?',
                            message:
                                'You can sign back in anytime to pick up where you left off.',
                            confirmLabel: 'Sign out',
                            destructive: true,
                            icon: PhosphorIconsRegular.signOut,
                          );
                          if (!ok || !context.mounted) return;
                          // Ends the Firebase session; the router then
                          // returns to Welcome.
                          try {
                            await ref.read(authProvider.notifier).signOut();
                          } on AuthFailure catch (failure) {
                            if (context.mounted) {
                              showToast(context, failure.message);
                            }
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Center(
                    child: Column(
                      children: [
                        const GrowLedgerMark(size: 30),
                        const SizedBox(height: 8),
                        Text(
                          'GrowLedger · Version 1.0.0',
                          style: AppTypography.caption,
                        ),
                        Text(
                          'Know your farm. Grow your profits.',
                          style: AppTypography.micro.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const NavClearance(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.state, required this.onEdit});

  final UserProfile state;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.viewPaddingOf(context).top;
    final side = Responsive.sidePadding(context);
    return Container(
      padding: EdgeInsets.fromLTRB(side, top + 12, side, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.lightGreen, AppColors.mint, AppColors.background],
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Eyebrow('My profile'),
              const Spacer(),
              CircleIconButton(
                icon: PhosphorIconsRegular.pencilSimple,
                tooltip: 'Edit profile',
                onPressed: onEdit,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Hero(
            tag: 'profile-avatar',
            child: UserAvatar(
              name: state.fullName,
              photo: state.photo,
              size: 104,
              ring: true,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            state.fullName,
            style: AppTypography.h2,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              StatusChip(
                label: state.role.label,
                tone: ChipTone.active,
                icon: roleIcon(state.role),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    PhosphorIconsRegular.mapPin,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    state.location.isEmpty
                        ? 'Location not set'
                        : state.location,
                    style: AppTypography.caption,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          AppButton(
            label: 'Edit Profile',
            icon: PhosphorIconsRegular.pencilSimple,
            onPressed: onEdit,
            variant: AppButtonVariant.light,
            size: AppButtonSize.medium,
            expand: false,
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: AppTypography.numberM),
          ),
          const SizedBox(height: 2),
          Text(label, style: AppTypography.micro),
        ],
      ),
    );
  }
}

class _Sep extends StatelessWidget {
  const _Sep();

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 28, color: AppColors.divider);
}
