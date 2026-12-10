import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/nav.dart';
import '../../core/router/routes.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_header.dart';
import '../../core/widgets/app_text_field.dart';
import '../../data/catalog/catalog.dart';
import '../../data/models/models.dart';
import '../../state/account_state.dart';
import '../auth/auth_widgets.dart';
import '../setup/photo_picker.dart';
import 'profile_actions.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final UserProfile _initial = ref.read(currentProfileProvider);
  late final _name = TextEditingController(text: _initial.fullName);
  late final _email = TextEditingController(text: _initial.email);
  late final _phone = TextEditingController(
    text: _initial.phone.replaceFirst('+92', '').replaceAll(RegExp(r'\D'), ''),
  );
  late Uint8List? _photo = _initial.photo;
  late FarmerRole _role = _initial.role;
  late String _province = _initial.province;
  late String _city = _initial.city;
  late String _experience = _initial.experience;
  bool _submitted = false;
  bool _saving = false;

  /// The phone is optional; when given it must be a valid mobile number.
  String? get _phoneError =>
      _phone.text.trim().isEmpty ? null : Validators.phone(_phone.text);

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _submitted = true);
    if (Validators.name(_name.text) != null || _phoneError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() => _saving = true);
    final d = _phone.text.replaceAll(RegExp(r'\D'), '');
    final ok = await updateProfile(
      context,
      ref,
      (p) => p.copyWith(
        fullName: _name.text.trim(),
        phone: d.isEmpty ? '' : '+92 ${d.substring(0, 3)} ${d.substring(3)}',
        photo: _photo,
        clearPhoto: _photo == null,
        role: _role,
        province: _province,
        city: _city,
        experience: _experience,
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) return;
    final messenger = ScaffoldMessenger.of(context);
    context.closeOr(Routes.profile);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Profile updated.')));
  }

  @override
  Widget build(BuildContext context) {
    final provinces =
        Catalog.provincesByCountry[_initial.country] ?? const <String>[];
    final cities = Catalog.citiesByProvince[_province] ?? const <String>[];
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: 'Edit profile',
              actions: [
                TextAction(
                  label: 'Save',
                  onPressed: _save,
                  style: AppTypography.subtitle,
                ),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  12,
                  AppSpacing.gutter,
                  32,
                ),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Hero(
                      tag: 'profile-avatar',
                      child: ProfilePhotoPicker(
                        size: 104,
                        name: _name.text,
                        photo: _photo,
                        onChanged: (b) => setState(() => _photo = b),
                      ),
                    ),
                    const SizedBox(height: 28),
                    CustomTextField(
                      label: 'Full name',
                      controller: _name,
                      prefixIcon: PhosphorIconsRegular.user,
                      textCapitalization: TextCapitalization.words,
                      errorText: _submitted
                          ? Validators.name(_name.text)
                          : null,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 18),
                    CustomTextField(
                      label: 'Email address',
                      controller: _email,
                      prefixIcon: PhosphorIconsRegular.envelopeSimple,
                      readOnly: true,
                      enabled: false,
                      helperText: 'The email you sign in with',
                    ),
                    const SizedBox(height: 18),
                    CustomTextField(
                      label: 'Phone number (optional)',
                      controller: _phone,
                      prefixText: '+92  ',
                      prefixIcon: PhosphorIconsRegular.phone,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      errorText: _submitted ? _phoneError : null,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 18),
                    SelectField(
                      label: 'Role',
                      value: _role.label,
                      icon: PhosphorIconsRegular.briefcase,
                      options: [for (final r in FarmerRole.values) r.label],
                      optionSubtitle: (o) => FarmerRole.values
                          .firstWhere((r) => r.label == o)
                          .description,
                      onChanged: (v) => setState(
                        () => _role = FarmerRole.values.firstWhere(
                          (r) => r.label == v,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: SelectField(
                            label: 'Province',
                            value: _province,
                            options: provinces,
                            onChanged: (v) => setState(() {
                              _province = v;
                              _city = '';
                            }),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SelectField(
                            label: 'City',
                            value: _city,
                            options: cities.isEmpty
                                ? [if (_city.isNotEmpty) _city]
                                : cities,
                            onChanged: (v) => setState(() => _city = v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SelectField(
                      label: 'Farming experience',
                      value: _experience,
                      icon: PhosphorIconsRegular.medal,
                      options: Catalog.experience,
                      onChanged: (v) => setState(() => _experience = v),
                    ),
                    const SizedBox(height: 32),
                    PrimaryButton(
                      label: 'Save changes',
                      onPressed: _save,
                      loading: _saving,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
