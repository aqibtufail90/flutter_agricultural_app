import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_shadows.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_chips.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/illustrations/farm_map.dart';
import '../../core/widgets/pressable.dart';
import '../../data/location/location_service.dart';
import '../../state/setup_state.dart';
import 'setup_scaffold.dart';

const _ownership = ['Owned', 'Leased', 'Sharecropping', 'Family land'];

const _irrigation = [
  ('Canal', PhosphorIconsRegular.waves),
  ('Tubewell', PhosphorIconsRegular.drop),
  ('Rain-fed', PhosphorIconsRegular.cloudRain),
  ('Drip', PhosphorIconsRegular.dropHalfBottom),
  ('Sprinkler', PhosphorIconsRegular.sprayBottle),
];

const _soils = [
  ('Loam', Color(0xFF8B6B47), 'Most fertile'),
  ('Clay', Color(0xFF9A5B3C), 'Holds water'),
  ('Sandy', Color(0xFFD5BC8A), 'Drains fast'),
  ('Silt', Color(0xFFA79478), 'Smooth texture'),
  ('Clay loam', Color(0xFF6E513A), 'Rich, firm'),
];

class FarmSetupScreen extends ConsumerStatefulWidget {
  const FarmSetupScreen({super.key});

  @override
  ConsumerState<FarmSetupScreen> createState() => _FarmSetupScreenState();
}

class _FarmSetupScreenState extends ConsumerState<FarmSetupScreen> {
  late final _name = TextEditingController(
    text: ref.read(setupProvider).farmName,
  );
  late final _location = TextEditingController(
    text: ref.read(setupProvider).farmLocation,
  );
  late final _area = TextEditingController(
    text: () {
      final a = ref.read(setupProvider).totalAcres;
      return a == a.roundToDouble()
          ? a.toInt().toString()
          : a.toStringAsFixed(1);
    }(),
  );
  bool _locating = false;
  bool _submitted = false;

  @override
  void dispose() {
    _name.dispose();
    _location.dispose();
    _area.dispose();
    super.dispose();
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _locating = true);
    final service = ref.read(locationServiceProvider);
    try {
      final fix = await service.current();
      if (!mounted) return;
      if (fix.label != null) _location.text = fix.label!;
      ref
          .read(setupProvider.notifier)
          .update(
            (s) => s.copyWith(
              farmLocation: fix.label ?? s.farmLocation,
              farmLat: fix.lat,
              farmLng: fix.lng,
            ),
          );
    } on LocationFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(e.message),
            action: e.canOpenSettings
                ? SnackBarAction(
                    label: 'Settings',
                    onPressed: () => service.openSettings(e),
                  )
                : null,
          ),
        );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  String? get _nameError =>
      _name.text.trim().length < 2 ? 'Give your farm a name' : null;
  String? get _locationError => _location.text.trim().isEmpty
      ? 'Add your village, town or nearest landmark'
      : null;
  String? get _areaError {
    final v = double.tryParse(_area.text);
    return v == null || v <= 0 ? 'Enter your total land area' : null;
  }

  void _continue() {
    setState(() => _submitted = true);
    if (_nameError != null || _locationError != null || _areaError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    ref
        .read(setupProvider.notifier)
        .update(
          (s) => s.copyWith(
            farmName: _name.text.trim(),
            farmLocation: _location.text.trim(),
            customAcres: double.parse(_area.text),
          ),
        );
    context.push(Routes.setupCrops);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(setupProvider);
    final n = ref.read(setupProvider.notifier);

    return SetupScaffold(
      step: 3,
      title: 'Tell Us About Your Farm',
      subtitle: 'These details shape your dashboard, reminders and reports.',
      ctaLabel: 'Continue',
      onCta: _continue,
      children: [
        CustomTextField(
          label: 'Farm name',
          hint: 'e.g. Green Valley Farm',
          controller: _name,
          prefixIcon: PhosphorIconsRegular.barn,
          textCapitalization: TextCapitalization.words,
          errorText: _submitted ? _nameError : null,
          isValid: _nameError == null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 18),
        CustomTextField(
          label: 'Farm location',
          hint: 'Village, tehsil or nearest town',
          controller: _location,
          prefixIcon: PhosphorIconsRegular.mapPin,
          textCapitalization: TextCapitalization.words,
          errorText: _submitted ? _locationError : null,
          onChanged: (v) => n.update((s) => s.copyWith(farmLocation: v)),
        ),
        const SizedBox(height: 12),
        // Map preview
        Container(
          height: 196,
          decoration: BoxDecoration(
            borderRadius: AppRadius.brXl,
            border: Border.all(color: AppColors.border),
            boxShadow: AppShadows.card,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: FarmMap(
                  highlight: 0,
                  showPin: true,
                  pinLabel: _name.text.trim().isEmpty
                      ? 'Your farm'
                      : _name.text.trim(),
                ),
              ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: Row(
                  children: [
                    Expanded(
                      child: Pressable(
                        onTap: _locating ? null : _useCurrentLocation,
                        scale: 0.97,
                        semanticLabel: 'Use current location',
                        child: Container(
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: AppRadius.brMd,
                            boxShadow: AppShadows.card,
                          ),
                          child: Row(
                            children: [
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 200),
                                child: _locating
                                    ? const SizedBox(
                                        key: ValueKey('l'),
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        PhosphorIconsFill.crosshair,
                                        key: ValueKey('i'),
                                        size: 18,
                                        color: AppColors.primary,
                                      ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _locating ? 'Locating…' : 'Use my location',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.label.copyWith(
                                    color: AppColors.forest,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: AppColors.forest.withValues(alpha: 0.9),
                        borderRadius: AppRadius.brMd,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            PhosphorIconsRegular.mapTrifold,
                            size: 16,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Map preview',
                            style: AppTypography.micro.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          child: s.farmLat != null && s.farmLng != null
              ? Padding(
                  padding: const EdgeInsets.only(top: 8, left: 2),
                  child: Text(
                    'GPS position saved (${s.farmLat!.toStringAsFixed(4)}, ${s.farmLng!.toStringAsFixed(4)}). Used for your local weather.',
                    style: AppTypography.caption,
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.only(top: 8, left: 2),
                  child: Text(
                    'Tip: stand on your farm and tap "Use my location" to get local weather.',
                    style: AppTypography.caption,
                  ),
                ),
        ),
        const SizedBox(height: 18),
        CustomTextField(
          label: 'Total land area',
          controller: _area,
          prefixIcon: PhosphorIconsRegular.ruler,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d{0,5}(\.\d?)?')),
          ],
          errorText: _submitted ? _areaError : null,
          suffix: Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Text('acres', style: AppTypography.bodyMuted),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 28),
        const SetupLabel('Land ownership'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in _ownership)
              ChoicePill(
                label: o,
                selected: s.ownership == o,
                onTap: () => n.update((s) => s.copyWith(ownership: o)),
              ),
          ],
        ),
        const SizedBox(height: 28),
        const SetupLabel('Irrigation source', hint: 'Select all that apply'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, icon) in _irrigation)
              ChoicePill(
                label: label,
                icon: icon,
                showCheck: false,
                selected: s.irrigation.contains(label),
                onTap: () => n.toggleIrrigation(label),
              ),
          ],
        ),
        const SizedBox(height: 28),
        const SetupLabel('Soil type'),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: _soils.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final (label, color, note) = _soils[i];
              final selected = s.soil == label;
              return Pressable(
                onTap: () => n.update((s) => s.copyWith(soil: label)),
                semanticLabel: '$label soil',
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 108,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.mint : Colors.white,
                    borderRadius: AppRadius.brLg,
                    border: Border.all(
                      color: selected ? AppColors.primary : AppColors.border,
                      width: selected ? 1.8 : 1.2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _SoilSwatch(color: color),
                          const Spacer(),
                          AnimatedScale(
                            scale: selected ? 1 : 0,
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutBack,
                            child: const Icon(
                              PhosphorIconsFill.checkCircle,
                              size: 20,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(label, style: AppTypography.subtitle),
                      Text(
                        note,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        const Align(
          alignment: Alignment.centerLeft,
          child: StatusChip(
            label: 'Not sure? Choose Loam — you can change it later',
            icon: PhosphorIconsRegular.info,
          ),
        ),
      ],
    );
  }
}

class _SoilSwatch extends StatelessWidget {
  const _SoilSwatch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.4),
          colors: [Color.lerp(color, Colors.white, 0.25)!, color],
        ),
      ),
      child: CustomPaint(painter: _GrainPainter()),
    );
  }
}

class _GrainPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white.withValues(alpha: 0.25);
    const pts = [
      Offset(0.3, 0.6),
      Offset(0.6, 0.3),
      Offset(0.7, 0.7),
      Offset(0.45, 0.4),
      Offset(0.25, 0.3),
      Offset(0.55, 0.8),
    ];
    for (final o in pts) {
      canvas.drawCircle(Offset(o.dx * size.width, o.dy * size.height), 1.4, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
