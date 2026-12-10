import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/illustrations/land_art.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/selection_card.dart';
import '../../state/setup_state.dart';
import 'setup_scaffold.dart';

FarmSize tierFor(double acres) {
  if (acres < 5) return FarmSize.small;
  if (acres < 25) return FarmSize.medium;
  if (acres < 100) return FarmSize.large;
  return FarmSize.commercial;
}

class FarmSizeScreen extends ConsumerStatefulWidget {
  const FarmSizeScreen({super.key});

  @override
  ConsumerState<FarmSizeScreen> createState() => _FarmSizeScreenState();
}

class _FarmSizeScreenState extends ConsumerState<FarmSizeScreen> {
  late final _acres = TextEditingController(
    text: _fmt(ref.read(setupProvider).totalAcres),
  );

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  @override
  void dispose() {
    _acres.dispose();
    super.dispose();
  }

  void _setAcres(double v) {
    final clamped = v.clamp(0.5, 10000.0);
    ref
        .read(setupProvider.notifier)
        .update(
          (s) => s.copyWith(customAcres: clamped, farmSize: tierFor(clamped)),
        );
    final text = _fmt(clamped);
    if (_acres.text != text) {
      _acres.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(setupProvider);
    final n = ref.read(setupProvider.notifier);
    return SetupScaffold(
      step: 2,
      title: 'How Large Is Your Farm?',
      subtitle: 'Pick the closest size — you can enter the exact area below.',
      ctaLabel: 'Continue',
      onCta: () => context.push(Routes.setupFarm),
      children: [
        AppCard(
          padding: EdgeInsets.zero,
          clip: true,
          child: SizedBox(
            height: 196,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [AppColors.mint, AppColors.white],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  top: 18,
                  child: LandArt(level: FarmSize.values.indexOf(s.farmSize)),
                ),
                Positioned(
                  left: 14,
                  top: 14,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Container(
                      key: ValueKey(s.totalAcres),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.forest,
                        borderRadius: AppRadius.brPill,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            PhosphorIconsFill.ruler,
                            size: 13,
                            color: AppColors.sprout,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            Fmt.acres(s.totalAcres),
                            style: AppTypography.micro.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        for (final size in FarmSize.values) ...[
          CustomSelectionCard(
            selected: s.farmSize == size,
            semanticLabel: '${size.label}, ${size.range}',
            onTap: () {
              n.update(
                (st) => st.copyWith(farmSize: size, clearCustomAcres: true),
              );
              _acres.text = _fmt(size.typicalAcres);
            },
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Row(
              children: [
                _TierGlyph(
                  level: FarmSize.values.indexOf(size),
                  selected: s.farmSize == size,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        size.label,
                        style: AppTypography.subtitle.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(size.range, style: AppTypography.caption),
                    ],
                  ),
                ),
                const SizedBox(width: 30),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const IconBadge(
                    icon: PhosphorIconsRegular.pencilSimpleLine,
                    size: 36,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Exact area', style: AppTypography.subtitle),
                        Text('1 acre = 8 kanal', style: AppTypography.caption),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _StepButton(
                    icon: PhosphorIconsBold.minus,
                    onTap: () =>
                        _setAcres((double.tryParse(_acres.text) ?? 0) - 1),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: AppRadius.brMd,
                        border: Border.all(color: AppColors.border),
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IntrinsicWidth(
                            child: TextField(
                              controller: _acres,
                              textAlign: TextAlign.center,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d{0,5}(\.\d?)?'),
                                ),
                              ],
                              style: AppTypography.numberM,
                              decoration: const InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                              ),
                              onChanged: (v) {
                                final parsed = double.tryParse(v);
                                if (parsed != null && parsed > 0) {
                                  n.update(
                                    (s) => s.copyWith(
                                      customAcres: parsed,
                                      farmSize: tierFor(parsed),
                                    ),
                                  );
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('acres', style: AppTypography.bodyMuted),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _StepButton(
                    icon: PhosphorIconsBold.plus,
                    onTap: () =>
                        _setAcres((double.tryParse(_acres.text) ?? 0) + 1),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.9,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: AppColors.lightGreen,
          borderRadius: AppRadius.brMd,
        ),
        child: Icon(icon, size: 18, color: AppColors.forest),
      ),
    );
  }
}

/// Tiny grid glyph: more squares for larger farms.
class _TierGlyph extends StatelessWidget {
  const _TierGlyph({required this.level, required this.selected});

  final int level;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final n = level + 1;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: 48,
      height: 48,
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: selected ? AppColors.white : AppColors.mint,
        borderRadius: AppRadius.brMd,
      ),
      child: GridView.count(
        crossAxisCount: n,
        mainAxisSpacing: 2,
        crossAxisSpacing: 2,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          for (var i = 0; i < n * n; i++)
            DecoratedBox(
              decoration: BoxDecoration(
                color: Color.lerp(
                  AppColors.sprout,
                  AppColors.forest,
                  ((i * 37) % 10) / 12,
                )!,
                borderRadius: BorderRadius.circular(n > 2 ? 1.5 : 3),
              ),
            ),
        ],
      ),
    );
  }
}
