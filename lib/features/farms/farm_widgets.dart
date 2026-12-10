import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../data/models/models.dart';
import '../../state/account_state.dart';
import '../../state/app_state.dart';

const kFieldColors = {
  FieldStatus.growing: AppColors.primary,
  FieldStatus.harvesting: AppColors.warning,
  FieldStatus.preparing: Color(0xFFB99560),
  FieldStatus.fallow: AppColors.textTertiary,
};

String fieldStatusLabel(FieldStatus s) => switch (s) {
  FieldStatus.growing => 'Growing',
  FieldStatus.harvesting => 'Harvesting',
  FieldStatus.preparing => 'Preparing',
  FieldStatus.fallow => 'Fallow',
};

/// Crop photo for a field, or a soil swatch when nothing is planted.
class FieldThumb extends StatelessWidget {
  const FieldThumb({super.key, required this.field, this.size = 56});

  final FieldPlot field;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: field.crop != null
          ? CropImage(
              crop: field.crop!,
              borderRadius: AppRadius.brMd,
              decodeWidth: size,
            )
          : Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF3EEDF),
                borderRadius: AppRadius.brMd,
                border: Border.all(color: const Color(0xFFE6DCC2)),
              ),
              child: Icon(
                PhosphorIconsRegular.shovel,
                color: const Color(0xFF8A6A45),
                size: size * 0.42,
              ),
            ),
    );
  }
}

/// List row for a field: thumbnail, crop & stage, status and progress.
class FieldTile extends StatelessWidget {
  const FieldTile({super.key, required this.field, this.onTap});

  final FieldPlot field;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final harvesting = field.status == FieldStatus.harvesting;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          FieldThumb(field: field),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        field.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.subtitle.copyWith(fontSize: 15),
                      ),
                    ),
                    const SizedBox(width: 6),
                    StatusChip.field(field.status),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${Fmt.acres(field.acres)} · ${field.crop?.name ?? 'No crop'}${field.stage != null ? ' · ${field.stage}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: AnimatedProgressBar(
                        value: field.crop == null ? 0 : field.progress,
                        height: 5,
                        color: harvesting
                            ? AppColors.warning
                            : AppColors.primary,
                        track: harvesting
                            ? AppColors.warningSurface
                            : AppColors.lightGreen,
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 34,
                      child: Text(
                        field.crop == null ? '—' : Fmt.percent(field.progress),
                        textAlign: TextAlign.right,
                        style: AppTypography.micro.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Large photographic card for a farm.
class PremiumFarmCard extends StatelessWidget {
  const PremiumFarmCard({
    super.key,
    required this.farm,
    this.primary = false,
    this.onTap,
  });

  final Farm farm;
  final bool primary;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final crops = {
      for (final f in farm.fields)
        if (f.crop != null) f.crop!.id: f.crop!,
    }.values.toList();
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      semanticLabel: '${farm.name}, ${farm.location}',
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: AppRadius.brXl,
          border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(6),
              child: AspectRatio(
                aspectRatio: 16 / 8.5,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AppImage(
                      farm.coverImage,
                      borderRadius: AppRadius.brLg,
                      decodeWidth: 420,
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: AppRadius.brLg,
                        gradient: AppColors.photoScrim,
                      ),
                    ),
                    Positioned(
                      left: 12,
                      top: 12,
                      child: primary
                          ? const StatusChip(
                              label: 'Primary farm',
                              tone: ChipTone.dark,
                              icon: PhosphorIconsFill.star,
                            )
                          : const SizedBox(),
                    ),
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.3),
                          ),
                        ),
                        child: const Icon(
                          PhosphorIconsBold.arrowUpRight,
                          size: 15,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            farm.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.h3.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(
                                PhosphorIconsFill.mapPin,
                                size: 13,
                                color: AppColors.sprout,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  farm.location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.caption.copyWith(
                                    color: Colors.white.withValues(alpha: 0.9),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Row(
                children: [
                  _CardStat(value: Fmt.grouped(farm.acres), label: 'Acres'),
                  _CardStat(value: '${farm.fields.length}', label: 'Fields'),
                  _CardStat(value: '${farm.activeCrops}', label: 'Crops'),
                  const Spacer(),
                  _CropStack(crops: crops),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardStat extends StatelessWidget {
  const _CardStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: AppTypography.numberM),
          Text(label, style: AppTypography.micro),
        ],
      ),
    );
  }
}

/// Overlapping crop avatars.
class _CropStack extends StatelessWidget {
  const _CropStack({required this.crops});

  final List<CropType> crops;

  @override
  Widget build(BuildContext context) {
    final shown = crops.take(3).toList();
    if (shown.isEmpty) return const SizedBox();
    const size = 30.0;
    return SizedBox(
      width: size + (shown.length - 1) * 20 + (crops.length > 3 ? 20 : 0),
      height: size,
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            Positioned(
              left: i * 20,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: ClipOval(
                  child: CropImage(crop: shown[i], decodeWidth: size),
                ),
              ),
            ),
          if (crops.length > 3)
            Positioned(
              left: shown.length * 20,
              child: Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.lightGreen,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Text(
                  '+${crops.length - 3}',
                  style: AppTypography.micro.copyWith(color: AppColors.forest),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class MapLegend extends StatelessWidget {
  const MapLegend({super.key});

  @override
  Widget build(BuildContext context) {
    return const Wrap(
      spacing: 16,
      runSpacing: 10,
      children: [
        _LegendItem(color: Color(0xFFA6DBB0), label: 'Young crop'),
        _LegendItem(color: Color(0xFF5DAF71), label: 'Mature crop'),
        _LegendItem(color: Color(0xFFDCCDA6), label: 'Bare soil'),
        _LegendItem(color: Color(0xFF8DBDE3), label: 'Canal'),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: AppTypography.caption),
      ],
    );
  }
}

/// Shown in place of a farm (or one of its fields) that can't be displayed:
/// still loading, failed to load, or no longer exists (e.g. removed on
/// another device).
class FarmUnavailablePage extends ConsumerWidget {
  const FarmUnavailablePage({super.key, this.what = 'farm'});

  /// "farm" or "field", for the not-found message.
  final String what;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farms = ref.watch(farmsStreamProvider);
    return PremiumPage(
      eyebrow: 'Farms',
      title: farms.isLoading ? 'Loading…' : 'Not available',
      children: [
        if (farms.hasError && !farms.hasValue)
          AppCard(
            child: ErrorStateWidget(
              title: 'Your farms didn\'t load',
              message: DataFailure.from(farms.error!).message,
              onRetry: () => ref.invalidate(farmsStreamProvider),
            ),
          )
        else if (!farms.hasValue)
          const LoadingStateWidget(cards: 2)
        else
          AppCard(
            child: EmptyStateWidget(
              icon: PhosphorIconsRegular.barn,
              title: 'This $what isn\'t here any more',
              message: 'It may have been removed, possibly on another device.',
              actionLabel: 'Back to my farms',
              onAction: () => context.go(Routes.farms),
            ),
          ),
      ],
    );
  }
}

/// The working farm, if it has at least one field. Otherwise tells the user
/// what to add first (with a shortcut) and returns null; used by forms that
/// record work against a field.
Farm? farmWithFieldsOrExplain(BuildContext context) {
  final container = ProviderScope.containerOf(context, listen: false);
  final farm = container.read(selectedFarmProvider);
  if (farm != null && farm.fields.isNotEmpty) return farm;
  final messenger = ScaffoldMessenger.of(context);
  if (!container.read(farmsStreamProvider).hasValue) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Your farms are still loading. Try again in a moment.'),
        ),
      );
    return null;
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          farm == null
              ? 'Add a farm first, then map its fields.'
              : 'Add a field to ${farm.name} first.',
        ),
        action: SnackBarAction(
          label: farm == null ? 'Add farm' : 'Add field',
          onPressed: () => context.open(
            farm == null ? Routes.newFarm : Routes.newField(farm.id),
          ),
        ),
      ),
    );
  return null;
}
