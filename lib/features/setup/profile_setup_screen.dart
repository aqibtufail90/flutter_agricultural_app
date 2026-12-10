import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_chips.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/selection_card.dart';
import '../../data/catalog/catalog.dart';
import '../../state/setup_state.dart';
import '../auth/auth_widgets.dart';
import 'photo_picker.dart';
import 'setup_scaffold.dart';

IconData roleIcon(FarmerRole r) => switch (r) {
  FarmerRole.farmer => PhosphorIconsRegular.plant,
  FarmerRole.owner => PhosphorIconsRegular.barn,
  FarmerRole.manager => PhosphorIconsRegular.clipboardText,
  FarmerRole.business => PhosphorIconsRegular.storefront,
};

class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  late final _name = TextEditingController(
    text: ref.read(setupProvider).fullName,
  );
  bool _submitted = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _continue() {
    setState(() => _submitted = true);
    if (Validators.name(_name.text) != null) return;
    ref
        .read(setupProvider.notifier)
        .update((s) => s.copyWith(fullName: _name.text.trim()));
    context.push(Routes.setupFarmSize);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(setupProvider);
    final n = ref.read(setupProvider.notifier);
    final provinces = Catalog.provincesByCountry[s.country] ?? const <String>[];
    final cities = Catalog.citiesByProvince[s.province] ?? const <String>[];
    final nameError = Validators.name(_name.text);

    return SetupScaffold(
      step: 1,
      title: 'Let\'s Set Up Your Farming Profile',
      subtitle:
          'Tell us a little about yourself so GrowLedger fits the way you farm.',
      ctaLabel: 'Continue',
      onCta: _continue,
      children: [
        ProfilePhotoPicker(
          name: s.fullName,
          photo: s.photo,
          onChanged: (bytes) => n.update(
            (s) => bytes == null
                ? s.copyWith(clearPhoto: true)
                : s.copyWith(photo: bytes),
          ),
        ),
        const SizedBox(height: 10),
        Center(child: Text('Tap to add a photo', style: AppTypography.caption)),
        const SizedBox(height: 24),
        CustomTextField(
          label: 'Full name',
          controller: _name,
          prefixIcon: PhosphorIconsRegular.user,
          textCapitalization: TextCapitalization.words,
          errorText: _submitted ? nameError : null,
          isValid: nameError == null,
          onChanged: (v) {
            setState(() {});
            if (Validators.name(v) == null) {
              n.update((s) => s.copyWith(fullName: v.trim()));
            }
          },
        ),
        const SizedBox(height: 28),
        const SetupLabel('I am a…'),
        TwoColumnGrid(
          children: [
            for (final r in FarmerRole.values)
              CustomSelectionCard(
                selected: s.role == r,
                semanticLabel: r.label,
                onTap: () => n.update((s) => s.copyWith(role: r)),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconBadge(
                      icon: roleIcon(r),
                      size: 42,
                      background: s.role == r
                          ? AppColors.white
                          : AppColors.mint,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      r.label,
                      style: AppTypography.subtitle.copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(r.description, style: AppTypography.caption),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 28),
        const SetupLabel('Where do you farm?'),
        SelectField(
          label: 'Country',
          value: s.country,
          options: Catalog.countries,
          icon: PhosphorIconsRegular.globeHemisphereEast,
          onChanged: (v) =>
              n.update((s) => s.copyWith(country: v, province: '', city: '')),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: provinces.isEmpty
                  ? _FreeTextField(
                      label: 'Province / state',
                      value: s.province,
                      onChanged: (v) =>
                          n.update((s) => s.copyWith(province: v)),
                    )
                  : SelectField(
                      label: 'Province',
                      value: s.province,
                      options: provinces,
                      onChanged: (v) =>
                          n.update((s) => s.copyWith(province: v, city: '')),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: cities.isEmpty
                  ? _FreeTextField(
                      label: 'City',
                      value: s.city,
                      onChanged: (v) => n.update((s) => s.copyWith(city: v)),
                    )
                  : SelectField(
                      label: 'City',
                      value: s.city,
                      options: cities,
                      onChanged: (v) => n.update((s) => s.copyWith(city: v)),
                    ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        const SetupLabel('Preferred language'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final l in Catalog.languages)
              ChoicePill(
                label: l,
                selected: s.language == l,
                onTap: () => n.update((s) => s.copyWith(language: l)),
              ),
          ],
        ),
        const SizedBox(height: 28),
        const SetupLabel('Farming experience'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in Catalog.experience)
              ChoicePill(
                label: e,
                selected: s.experience == e,
                onTap: () => n.update((s) => s.copyWith(experience: e)),
              ),
          ],
        ),
      ],
    );
  }
}

class _FreeTextField extends StatefulWidget {
  const _FreeTextField({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<_FreeTextField> createState() => _FreeTextFieldState();
}

class _FreeTextFieldState extends State<_FreeTextField> {
  late final _c = TextEditingController(text: widget.value);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomTextField(
      label: widget.label,
      controller: _c,
      hint: 'Type here',
      textCapitalization: TextCapitalization.words,
      onChanged: widget.onChanged,
    );
  }
}
