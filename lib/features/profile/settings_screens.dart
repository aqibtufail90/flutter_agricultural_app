import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../core/widgets/brand.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show FieldValue;

import '../../data/models/models.dart';
import '../../state/app_state.dart';
import '../../state/auth_state.dart';
import '../../state/account_state.dart';
import 'profile_actions.dart';
import 'records_export.dart';
import '../auth/legal_sheet.dart';
import '../setup/preferences_screen.dart';

// -----------------------------------------------------------------------------
// Account settings
// -----------------------------------------------------------------------------
class AccountSettingsScreen extends ConsumerWidget {
  const AccountSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(currentProfileProvider);
    final user = ref.watch(authProvider).user;
    final google = user?.providerIds.contains('google.com') ?? false;
    return PremiumPage(
      eyebrow: 'Settings',
      title: 'Account',
      subtitle: 'Sign-in details, connected accounts and your data',
      children: [
        AppCard(
          onTap: () => context.open(Routes.editProfile),
          child: Row(
            children: [
              UserAvatar(
                name: s.fullName,
                photo: s.photo,
                size: 54,
                ring: true,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.fullName, style: AppTypography.title),
                    Text(
                      s.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption,
                    ),
                  ],
                ),
              ),
              const Icon(
                PhosphorIconsRegular.pencilSimple,
                size: 18,
                color: AppColors.forest,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SettingsGroup(
          title: 'Sign-in',
          children: [
            SettingsTile(
              icon: PhosphorIconsRegular.envelopeSimple,
              title: 'Email',
              value: s.email,
              showChevron: false,
            ),
            SettingsTile(
              icon: PhosphorIconsRegular.phone,
              title: 'Mobile number',
              value: s.phone.isEmpty ? 'Add' : s.phone,
              onTap: () => context.open(Routes.editProfile),
            ),
            if (user?.hasPasswordSignIn ?? false)
              SettingsTile(
                icon: PhosphorIconsRegular.password,
                title: 'Change password',
                onTap: () => showChangePasswordSheet(context),
              ),
          ],
        ),
        const SizedBox(height: 24),
        SettingsGroup(
          title: 'Sign-in methods',
          children: [
            SettingsTile(
              icon: PhosphorIconsRegular.googleLogo,
              title: 'Google',
              subtitle: google
                  ? 'You can sign in with Google'
                  : 'Not linked to this account',
              trailing: google
                  ? const StatusChip(
                      label: 'Linked',
                      tone: ChipTone.positive,
                      dense: true,
                    )
                  : null,
              showChevron: false,
            ),
            SettingsTile(
              icon: PhosphorIconsRegular.key,
              title: 'Email & password',
              subtitle: (user?.hasPasswordSignIn ?? false)
                  ? 'You can sign in with your password'
                  : 'Not set up for this account',
              trailing: (user?.hasPasswordSignIn ?? false)
                  ? const StatusChip(
                      label: 'On',
                      tone: ChipTone.positive,
                      dense: true,
                    )
                  : null,
              showChevron: false,
            ),
          ],
        ),
        const SizedBox(height: 24),
        SettingsGroup(
          title: 'Your data',
          children: [
            SettingsTile(
              icon: PhosphorIconsRegular.downloadSimple,
              title: 'Export all farm records',
              subtitle: 'Copy farms, crops, money and stock as spreadsheets',
              onTap: () => showRecordsExportSheet(context),
            ),
            SettingsTile(
              icon: PhosphorIconsRegular.fileText,
              title: 'Financial statements',
              onTap: () => context.open(Routes.financialReports),
            ),
            SettingsTile(
              icon: PhosphorIconsRegular.trash,
              title: 'Delete account',
              subtitle: 'Permanently remove your account and records',
              destructive: true,
              onTap: () => showDeleteAccountSheet(context),
            ),
          ],
        ),
        const SizedBox(height: 24),
        SettingsGroup(
          title: 'This device',
          children: [
            SettingsTile(
              icon: PhosphorIconsRegular.signOut,
              title: 'Sign out',
              subtitle: 'Your records stay safe in your account',
              destructive: true,
              onTap: () async {
                final ok = await confirmAction(
                  context,
                  title: 'Sign out?',
                  message:
                      'Your farms and records are kept in your account. Sign in any time to see them again.',
                  confirmLabel: 'Sign out',
                  destructive: true,
                  icon: PhosphorIconsRegular.signOut,
                );
                if (!ok || !context.mounted) return;
                try {
                  await ref.read(authProvider.notifier).signOut();
                } on AuthFailure catch (failure) {
                  if (context.mounted) showToast(context, failure.message);
                }
              },
            ),
          ],
        ),
      ],
    );
  }
}

Future<void> showChangePasswordSheet(BuildContext context) {
  return showAppBottomSheet<void>(
    context: context,
    title: 'Change password',
    subtitle: 'Use at least 8 characters with a mix of letters and numbers.',
    builder: (sheet) => const _ChangePassword(),
  );
}

class _ChangePassword extends ConsumerStatefulWidget {
  const _ChangePassword();

  @override
  ConsumerState<_ChangePassword> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends ConsumerState<_ChangePassword> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  bool _submitted = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final weak = PasswordStrength.of(_next.text).level < 2;
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (_current.text.isEmpty || weak) {
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .changePassword(current: _current.text, next: _next.text);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Password updated.')));
    } on AuthFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.kind == AuthErrorKind.invalidCredentials
            ? 'Your current password isn\'t right.'
            : e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final weak = PasswordStrength.of(_next.text).level < 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        PasswordField(
          controller: _current,
          label: 'Current password',
          errorText:
              _error ??
              (_submitted && _current.text.isEmpty
                  ? 'Enter your current password'
                  : null),
          onChanged: (_) => setState(() => _error = null),
        ),
        const SizedBox(height: 16),
        PasswordField(
          controller: _next,
          label: 'New password',
          errorText: _submitted && weak ? 'Choose a stronger password' : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        PasswordStrengthMeter(password: _next.text),
        const SizedBox(height: 22),
        PrimaryButton(
          label: 'Update password',
          icon: PhosphorIconsBold.lockSimple,
          loading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Delete account
// -----------------------------------------------------------------------------

/// Permanently deletes the account and everything it stored, after the
/// user confirms who they are (password, or the Google account picker).
Future<void> showDeleteAccountSheet(BuildContext context) {
  return showAppBottomSheet<void>(
    context: context,
    title: 'Delete account',
    subtitle: 'Permanently remove your account and all your farm records.',
    maxHeightFactor: 0.94,
    builder: (sheet) => const _DeleteAccount(),
  );
}

class _DeleteAccount extends ConsumerStatefulWidget {
  const _DeleteAccount();

  @override
  ConsumerState<_DeleteAccount> createState() => _DeleteAccountState();
}

class _DeleteAccountState extends ConsumerState<_DeleteAccount> {
  final _password = TextEditingController();
  bool _submitted = false;
  bool _deleting = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final usesPassword =
        ref.read(authProvider).user?.hasPasswordSignIn ?? false;
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (usesPassword && _password.text.isEmpty) {
      HapticFeedback.mediumImpact();
      return;
    }
    final deletion = ref.read(accountDeletionProvider);
    if (deletion == null) {
      setState(() => _error = 'You\'re signed out. Sign in again first.');
      return;
    }
    // Read everything needed up front: once the account is gone the router
    // leaves this screen and its ref can no longer be used.
    final auth = ref.read(authProvider.notifier);
    final closing = ref.read(accountClosingProvider.notifier);
    setState(() => _deleting = true);
    try {
      await auth.deleteAccount(
        password: usesPassword ? _password.text : null,
        deleteData: () async {
          closing.set(true);
          await deletion.run();
        },
      );
      appMessengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Your account and farm records were deleted.'),
          ),
        );
    } on AuthFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _error = switch (e.kind) {
          AuthErrorKind.cancelled => null,
          AuthErrorKind.invalidCredentials when usesPassword =>
            'That password isn\'t right.',
          _ => e.message,
        };
      });
    } on DataFailure catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Your account was not deleted. ${e.message}');
    } finally {
      closing.set(false);
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final usesPassword = user?.hasPasswordSignIn ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const InsightBanner(
          tone: BannerTone.danger,
          icon: PhosphorIconsFill.warning,
          title: 'This can\'t be undone',
          message:
              'Your profile, farms, fields, crops, harvests, money records, '
              'stock, workers, equipment, irrigation and price notes are '
              'deleted, together with your marketplace listings, buyer '
              'requests and the offers you sent. You can\'t sign in to this '
              'account again.',
        ),
        const SizedBox(height: 18),
        if (usesPassword)
          PasswordField(
            controller: _password,
            label: 'Your password',
            hint: 'Enter your password to confirm',
            errorText:
                _error ??
                (_submitted && _password.text.isEmpty
                    ? 'Enter your password to confirm'
                    : null),
            onChanged: (_) => setState(() => _error = null),
          )
        else ...[
          Text(
            'To confirm, choose your Google account '
            '${user?.email == null ? '' : '(${user!.email}) '}'
            'when asked.',
            style: AppTypography.bodyMuted,
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: AppTypography.caption.copyWith(color: AppColors.error),
            ),
          ],
        ],
        const SizedBox(height: 10),
        Text(
          'You need an internet connection. If anything fails, your account '
          'is kept and you can try again.',
          style: AppTypography.caption,
        ),
        const SizedBox(height: 22),
        PrimaryButton(
          label: _deleting ? 'Deleting…' : 'Delete my account',
          icon: PhosphorIconsBold.trash,
          loading: _deleting,
          onPressed: _deleting ? null : _delete,
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Farm members
// -----------------------------------------------------------------------------
class MembersScreen extends ConsumerWidget {
  const MembersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(currentProfileProvider);
    return PremiumPage(
      eyebrow: 'Team',
      title: 'Farm members',
      subtitle: 'Who can see and change your farm records',
      children: [
        ListCard(
          children: [
            PremiumListTile(
              leading: UserAvatar(name: s.fullName, photo: s.photo, size: 44),
              title: s.fullName,
              subtitle: '${MemberRole.owner.label} · ${s.email}',
              trailing: const StatusChip(
                label: 'You',
                tone: ChipTone.positive,
                dense: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const InsightBanner(
          tone: BannerTone.info,
          icon: PhosphorIconsFill.lockSimple,
          title: 'Your records are private to you',
          message:
              'Only your account can see or change your farms, crops, money and stock. Sharing a farm with workers or family isn\'t available yet.',
        ),
      ],
    );
  }
}

/// Kept for old links: inviting isn't available, so this shows the team.
class InviteMemberScreen extends StatelessWidget {
  const InviteMemberScreen({super.key});

  @override
  Widget build(BuildContext context) => const MembersScreen();
}

// -----------------------------------------------------------------------------
// Plan
// -----------------------------------------------------------------------------
class PlansScreen extends StatelessWidget {
  const PlansScreen({super.key});

  static const _included = [
    (PhosphorIconsRegular.barn, 'Farms, fields and crops'),
    (PhosphorIconsRegular.wallet, 'Income, expenses, budgets and reports'),
    (PhosphorIconsRegular.package, 'Inventory, purchases and suppliers'),
    (PhosphorIconsRegular.usersThree, 'Workers, attendance and wages'),
    (PhosphorIconsRegular.tractor, 'Equipment and maintenance'),
    (PhosphorIconsRegular.cloudSun, 'Local weather and irrigation'),
    (PhosphorIconsRegular.storefront, 'Marketplace and price log'),
  ];

  @override
  Widget build(BuildContext context) {
    return PremiumPage(
      eyebrow: 'Settings',
      title: 'Your plan',
      subtitle: 'GrowLedger is free to use',
      children: [
        const HeroSummaryCard(
          icon: PhosphorIconsFill.plant,
          label: 'Current plan',
          value: 'Free',
          caption: 'Every feature is included. There are no paid plans.',
        ),
        Section(
          title: 'Included',
          child: ListCard(
            children: [
              for (final (icon, t) in _included)
                PremiumListTile(icon: icon, title: t),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Notification settings
// -----------------------------------------------------------------------------
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(currentProfileProvider);
    return PremiumPage(
      eyebrow: 'Settings',
      title: 'Notifications',
      subtitle: 'Choose what GrowLedger alerts you about',
      children: [
        Text('WHAT TO NOTIFY', style: AppTypography.overline),
        const SizedBox(height: 10),
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: NotificationPrefList(
            values: s.notifications,
            onChanged: (key, v) => updateProfile(
              context,
              ref,
              (p) => p.copyWith(notifications: {...p.notifications, key: v}),
            ),
          ),
        ),
        const SizedBox(height: 24),
        const InsightBanner(
          tone: BannerTone.info,
          icon: PhosphorIconsFill.bell,
          title: 'Alerts appear in the app',
          message:
              'Open the bell on your dashboard to see them. Phone, SMS and email notifications aren\'t available yet.',
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Language
// -----------------------------------------------------------------------------
class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key});

  static const _langs = [
    ('English', 'English'),
    ('Urdu', 'اردو'),
    ('Punjabi', 'پنجابی'),
    ('Sindhi', 'سنڌي'),
    ('Pashto', 'پښتو'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(currentProfileProvider).language;
    return PremiumPage(
      eyebrow: 'Settings',
      title: 'Language',
      subtitle: 'Your preferred language for GrowLedger',
      children: [
        for (final (name, native) in _langs) ...[
          CustomSelectionCard(
            selected: current == name,
            padding: const EdgeInsets.all(16),
            onTap: () async {
              final ok = await updateProfile(
                context,
                ref,
                (p) => p.copyWith(language: name),
              );
              if (ok && context.mounted) {
                showToast(
                  context,
                  'Language preference saved: $name.',
                  icon: PhosphorIconsFill.translate,
                );
              }
            },
            child: Row(
              children: [
                Expanded(child: Text(name, style: AppTypography.subtitle)),
                Text(
                  native,
                  style: AppTypography.title.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 8),
        const InsightBanner(
          tone: BannerTone.info,
          title: 'GrowLedger is in English for now',
          message:
              'Your choice is saved to your account, and the app will switch when translations are ready.',
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Measurement units
// -----------------------------------------------------------------------------
/// The units GrowLedger records in. They are fixed: amounts are saved as
/// whole rupees and land in acres, and marketplace prices are shown to other
/// farmers, so a per-person unit or currency would mislabel shared figures.
class UnitsScreen extends StatelessWidget {
  const UnitsScreen({super.key});

  static const _units = [
    (PhosphorIconsRegular.ruler, 'Land area', 'Acres (1 acre = 8 kanal)'),
    (PhosphorIconsRegular.wallet, 'Money', 'Pakistani rupees (Rs)'),
    (
      PhosphorIconsRegular.scales,
      'Harvest & stock',
      'The unit you choose for each record (maund, kg, bag…)',
    ),
    (PhosphorIconsRegular.thermometer, 'Temperature', 'Celsius (°C)'),
    (PhosphorIconsRegular.wind, 'Wind', 'Kilometres per hour'),
    (PhosphorIconsRegular.drop, 'Rain', 'Millimetres'),
  ];

  @override
  Widget build(BuildContext context) {
    return PremiumPage(
      eyebrow: 'Settings',
      title: 'Measurement units',
      subtitle: 'How GrowLedger records and shows your figures',
      children: [
        ListCard(
          children: [
            for (final (icon, title, value) in _units)
              PremiumListTile(icon: icon, title: title, subtitle: value),
          ],
        ),
        const SizedBox(height: 16),
        const InsightBanner(
          tone: BannerTone.info,
          icon: PhosphorIconsFill.info,
          title: 'One set of units for everyone',
          message:
              'Marketplace prices are seen by other farmers, so every account '
              'uses the same units and currency.',
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Privacy & security
// -----------------------------------------------------------------------------
class SecurityScreen extends ConsumerWidget {
  const SecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final google = user?.providerIds.contains('google.com') ?? false;
    final password = user?.hasPasswordSignIn ?? false;
    final methods = [
      if (google) 'Google',
      if (password) 'email & password',
    ].join(' or ');
    return PremiumPage(
      eyebrow: 'Settings',
      title: 'Privacy & security',
      subtitle: 'How your farm records are kept safe',
      children: [
        AppCard(
          child: Row(
            children: [
              const IconBadge(icon: PhosphorIconsFill.shieldCheck, size: 48),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (user?.emailVerified ?? false)
                          ? 'Signed in and verified'
                          : 'Signed in',
                      style: AppTypography.subtitle,
                    ),
                    if (methods.isNotEmpty)
                      Text(
                        'You sign in with $methods.',
                        style: AppTypography.caption,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SettingsGroup(
          title: 'Sign-in',
          children: [
            if (password)
              SettingsTile(
                icon: PhosphorIconsRegular.password,
                title: 'Change password',
                onTap: () => showChangePasswordSheet(context),
              ),
            if (password && user?.email != null)
              SettingsTile(
                icon: PhosphorIconsRegular.envelopeSimple,
                title: 'Email me a reset link',
                subtitle: 'If you forget your password',
                onTap: () async {
                  try {
                    await ref
                        .read(authRepositoryProvider)
                        .sendPasswordResetEmail(user!.email!);
                    if (context.mounted) {
                      showToast(context, 'Reset link sent to ${user.email}.');
                    }
                  } on AuthFailure catch (e) {
                    if (context.mounted) showToast(context, e.message);
                  }
                },
              ),
            SettingsTile(
              icon: PhosphorIconsRegular.signOut,
              title: 'Sign out of this device',
              onTap: () async {
                try {
                  await ref.read(authProvider.notifier).signOut();
                } on AuthFailure catch (e) {
                  if (context.mounted) showToast(context, e.message);
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 24),
        const InsightBanner(
          tone: BannerTone.info,
          icon: PhosphorIconsFill.lockSimple,
          title: 'Only you can see your records',
          message:
              'Your farms, crops, money and stock are stored under your account and protected by server rules. Marketplace listings and buyer requests you post are visible to other signed-in farmers.',
        ),
        const SizedBox(height: 24),
        SettingsGroup(
          title: 'Privacy',
          children: [
            SettingsTile(
              icon: PhosphorIconsRegular.lockSimple,
              title: 'Privacy policy',
              onTap: () => showLegalSheet(context, LegalDoc.privacy),
            ),
            SettingsTile(
              icon: PhosphorIconsRegular.fileText,
              title: 'Terms & conditions',
              onTap: () => showLegalSheet(context, LegalDoc.terms),
            ),
            SettingsTile(
              icon: PhosphorIconsRegular.downloadSimple,
              title: 'Export your records',
              onTap: () => showRecordsExportSheet(context),
            ),
          ],
        ),
        const SizedBox(height: 24),
        SettingsGroup(
          title: 'Delete account',
          children: [
            SettingsTile(
              icon: PhosphorIconsRegular.trash,
              title: 'Delete account and data',
              subtitle: 'Removes your account and every record for good',
              destructive: true,
              onTap: () => showDeleteAccountSheet(context),
            ),
          ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Help & support
// -----------------------------------------------------------------------------
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpState();
}

class _HelpState extends State<HelpScreen> {
  String _q = '';
  int? _open;

  static const _faqs = [
    (
      'How do I add a new field?',
      'Open Farms, choose your farm, then tap Add field. Enter its name and area and it appears on the map.',
    ),
    (
      'Can someone else record expenses for me?',
      'Not yet. Your records are private to your account; sharing a farm with your team isn\'t available yet.',
    ),
    (
      'Where do market prices come from?',
      'From your own price log: note the rate whenever you visit a mandi or get a quote, and GrowLedger shows trends and which market pays best.',
    ),
    (
      'Where does the weather come from?',
      'From Open-Meteo, for your current location (or your farm\'s). It refreshes every 30 minutes while the app is open.',
    ),
    (
      'Does GrowLedger work offline?',
      'You can view your farms and record work offline. Changes sync when you\'re back online.',
    ),
    (
      'How is profit per crop calculated?',
      'Income recorded for the crop minus expenses linked to it, or recorded on its field between sowing and a month after harvest.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final faqs = _faqs
        .where(
          (f) =>
              q.isEmpty ||
              f.$1.toLowerCase().contains(q) ||
              f.$2.toLowerCase().contains(q),
        )
        .toList();
    return PremiumPage(
      eyebrow: 'Support',
      title: 'Help & support',
      subtitle: 'Answers to common questions, and a way to reach us',
      header: PremiumSearchField(
        hint: 'Search help articles',
        onChanged: (v) => setState(() => _q = v),
      ),
      children: [
        Section(
          title: 'Frequently asked',
          top: 0,
          child: faqs.isEmpty
              ? const AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.question,
                    title: 'No answers found',
                    message: 'Try other words, or send us a message below.',
                  ),
                )
              : ListCard(
                  dividerIndent: 16,
                  children: [
                    for (final (i, f) in faqs.indexed)
                      Pressable(
                        onTap: () =>
                            setState(() => _open = _open == i ? null : i),
                        scale: 0.99,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      f.$1,
                                      style: AppTypography.subtitle,
                                    ),
                                  ),
                                  AnimatedRotation(
                                    turns: _open == i ? 0.5 : 0,
                                    duration: AppMotion.medium,
                                    child: const Icon(
                                      PhosphorIconsBold.caretDown,
                                      size: 14,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              AnimatedSize(
                                duration: AppMotion.medium,
                                curve: AppMotion.standard,
                                alignment: Alignment.topCenter,
                                child: _open == i
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: Text(
                                          f.$2,
                                          style: AppTypography.bodyMuted,
                                        ),
                                      )
                                    : const SizedBox(width: double.infinity),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        Section(
          title: 'Contact us',
          child: ListCard(
            children: [
              PremiumListTile(
                icon: PhosphorIconsRegular.chatCircleDots,
                title: 'Send feedback',
                subtitle: 'Tell us what to build next',
                onTap: () => _feedback(context),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _feedback(BuildContext context) {
    showAppBottomSheet<void>(
      context: context,
      title: 'Send feedback',
      subtitle: 'Questions, problems or ideas. We read every message.',
      builder: (sheet) => _FeedbackForm(
        onSent: () {
          Navigator.pop(sheet);
          showToast(
            context,
            'Thanks, your message was sent.',
            icon: PhosphorIconsFill.heart,
          );
        },
      ),
    );
  }
}

/// Saves a message to the `feedback` collection (write-only for users).
class _FeedbackForm extends ConsumerStatefulWidget {
  const _FeedbackForm({required this.onSent});

  final VoidCallback onSent;

  @override
  ConsumerState<_FeedbackForm> createState() => _FeedbackFormState();
}

class _FeedbackFormState extends ConsumerState<_FeedbackForm> {
  final _id = newDocId();
  final _text = TextEditingController();
  bool _submitted = false;
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String? get _error {
    final n = _text.text.trim().length;
    if (n < 5) return 'Write a few words';
    if (n > 2000) return 'Keep it under 2000 characters';
    return null;
  }

  Future<void> _send() async {
    setState(() => _submitted = true);
    final uid = ref.read(signedInUidProvider);
    if (_error != null || uid == null) {
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() => _sending = true);
    try {
      await commitWrite(
        ref.read(firestoreProvider).collection('feedback').doc(_id).set({
          'uid': uid,
          'message': _text.text.trim(),
          'createdAt': FieldValue.serverTimestamp(),
        }),
        onLateError: reportLateWriteError,
      );
      if (mounted) widget.onSent();
    } on DataFailure catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      showToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      CustomTextField(
        label: 'Your message',
        controller: _text,
        maxLines: 5,
        textCapitalization: TextCapitalization.sentences,
        errorText: _submitted ? _error : null,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 20),
      PrimaryButton(
        label: 'Send',
        icon: PhosphorIconsBold.paperPlaneTilt,
        loading: _sending,
        onPressed: _send,
      ),
    ],
  );
}

// -----------------------------------------------------------------------------
// About
// -----------------------------------------------------------------------------
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PremiumPage(
      eyebrow: 'About',
      title: 'GrowLedger',
      subtitle: 'Version 1.0.0',
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
          decoration: BoxDecoration(
            gradient: AppColors.heroGradient,
            borderRadius: AppRadius.brXl,
            boxShadow: AppShadows.elevated,
          ),
          child: Column(
            children: [
              const GrowLedgerLogo(
                vertical: true,
                markSize: 68,
                fontSize: 26,
                light: true,
              ),
              const SizedBox(height: 14),
              Text(
                'Know your farm. Control your costs.\nGrow your profits.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyLarge.copyWith(
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
        Section(
          title: 'What\'s new in 1.0',
          child: AppCard(
            padding: const EdgeInsets.fromLTRB(12, 14, 14, 8),
            child: Column(
              children: const [
                TimelineTile(
                  title: 'Inventory & suppliers',
                  subtitle: 'Stock levels, reorder alerts and purchase history',
                  isFirst: true,
                  icon: PhosphorIconsRegular.package,
                ),
                TimelineTile(
                  title: 'Workforce',
                  subtitle: 'Attendance, wages and assigned tasks',
                  icon: PhosphorIconsRegular.usersThree,
                ),
                TimelineTile(
                  title: 'Marketplace & price log',
                  subtitle: 'Buy, sell, and compare the rates you note',
                  icon: PhosphorIconsRegular.storefront,
                ),
                TimelineTile(
                  title: 'Analytics',
                  subtitle: 'Profitability, yields and seasons',
                  isLast: true,
                  icon: PhosphorIconsRegular.chartLineUp,
                ),
              ],
            ),
          ),
        ),
        Section(
          title: 'More',
          child: ListCard(
            children: [
              PremiumListTile(
                icon: PhosphorIconsRegular.fileText,
                title: 'Terms & conditions',
                onTap: () => showLegalSheet(context, LegalDoc.terms),
              ),
              PremiumListTile(
                icon: PhosphorIconsRegular.lockSimple,
                title: 'Privacy policy',
                onTap: () => showLegalSheet(context, LegalDoc.privacy),
              ),
              PremiumListTile(
                icon: PhosphorIconsRegular.scroll,
                title: 'Open-source licences',
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'GrowLedger',
                  applicationVersion: '1.0.0',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Weather data by Open-Meteo.com (CC BY 4.0). Photography via Unsplash (Unsplash License). Icons by Phosphor (MIT).\nMade for farmers in Pakistan and beyond.',
          textAlign: TextAlign.center,
          style: AppTypography.caption,
        ),
      ],
    );
  }
}
