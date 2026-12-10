import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../data/models/models.dart';
import '../../state/account_state.dart';
import '../../state/app_state.dart';
import '../dashboard/dashboard_sheets.dart';
import 'farm_widgets.dart';

/// Farms tab root: the user's land portfolio.
class MyFarmsScreen extends ConsumerWidget {
  const MyFarmsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(farmsStreamProvider);
    if (!async.hasValue) {
      return PremiumPage(
        title: 'My Farms',
        eyebrow: 'Land & fields',
        showBack: false,
        children: [
          if (async.hasError)
            AppCard(
              child: ErrorStateWidget(
                title: 'Your farms didn\'t load',
                message: DataFailure.from(async.error!).message,
                onRetry: () => ref.invalidate(farmsStreamProvider),
              ),
            )
          else
            const LoadingStateWidget(cards: 2),
        ],
      );
    }
    final farms = async.requireValue;
    final crops = ref.watch(activeCropsProvider);
    final acres = farms.fold<double>(0, (a, f) => a + f.acres);
    final mapped = farms.fold<double>(0, (a, f) => a + f.mappedAcres);
    final fields = farms.fold<int>(0, (a, f) => a + f.fields.length);
    final attention = [
      for (final farm in farms)
        for (final f in farm.fields)
          if (f.status == FieldStatus.harvesting ||
              f.status == FieldStatus.preparing)
            (farm, f),
    ];

    return PremiumPage(
      title: 'My Farms',
      eyebrow: 'Land & fields',
      subtitle: farms.isEmpty
          ? 'Add your land to start planning work'
          : '${farms.length} ${farms.length == 1 ? 'farm' : 'farms'} · ${Fmt.acres(acres)} under management',
      showBack: false,
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Add farm',
          onPressed: () => context.open(Routes.newFarm),
        ),
      ],
      children: [
        MetricGrid(
          children: [
            MetricTile(
              icon: PhosphorIconsRegular.ruler,
              value: Fmt.acres(acres),
              label: 'Total land',
            ),
            MetricTile(
              icon: PhosphorIconsRegular.squaresFour,
              value: '$fields',
              label: 'Fields mapped',
            ),
            MetricTile(
              icon: PhosphorIconsRegular.plant,
              value: '${crops.length}',
              label: 'Crops in the ground',
              onTap: () => context.open(Routes.crops),
            ),
            MetricTile(
              icon: PhosphorIconsRegular.mapTrifold,
              value: Fmt.acres((acres - mapped).clamp(0, double.infinity)),
              label: 'Not yet mapped',
              onTap: farms.isEmpty
                  ? null
                  : () => context.open(Routes.fields(farms.first.id)),
            ),
          ],
        ),
        const SizedBox(height: 22),
        ShortcutRow(
          children: [
            ShortcutButton(
              icon: PhosphorIconsRegular.plant,
              label: 'Crops',
              onTap: () => context.open(Routes.crops),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.basket,
              label: 'Harvests',
              onTap: () => context.open(Routes.harvests),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.mapTrifold,
              label: 'Field map',
              onTap: farms.isEmpty
                  ? () => context.open(Routes.newFarm)
                  : () => context.open(Routes.farmMap(farms.first.id)),
            ),
            ShortcutButton(
              icon: PhosphorIconsRegular.plusCircle,
              label: 'Add crop',
              onTap: () => showAddCropSheet(context),
            ),
          ],
        ),
        Section(
          title: 'Your farms',
          subtitle: 'Tap a farm to see its fields, crops and work',
          child: farms.isEmpty
              ? AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.barn,
                    title: 'No farms yet',
                    message: 'Add your first farm to start mapping fields.',
                    actionLabel: 'Add farm',
                    onAction: () => context.open(Routes.newFarm),
                  ),
                )
              : ResponsiveGrid(
                  minItemWidth: 330,
                  maxColumns: 2,
                  spacing: 16,
                  children: [
                    for (var i = 0; i < farms.length; i++)
                      EntranceFade(
                        index: i,
                        child: PremiumFarmCard(
                          farm: farms[i],
                          primary: i == 0,
                          onTap: () => context.open(Routes.farm(farms[i].id)),
                        ),
                      ),
                  ],
                ),
        ),
        if (attention.isNotEmpty)
          Section(
            title: 'Fields needing attention',
            subtitle: 'Harvesting now or being prepared',
            child: ListCard(
              children: [
                for (final (farm, f) in attention)
                  PremiumListTile(
                    leading: FieldThumb(field: f, size: 42),
                    title: f.name,
                    subtitle:
                        '${farm.name} · ${Fmt.acres(f.acres)} · ${f.stage ?? fieldStatusLabel(f.status)}',
                    trailing: StatusChip.field(f.status),
                    chevron: true,
                    onTap: () => context.open(Routes.field(farm.id, f.id)),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: AppButton(
            label: 'Add a new farm',
            icon: PhosphorIconsBold.plus,
            variant: AppButtonVariant.secondary,
            onPressed: () => context.open(Routes.newFarm),
          ),
        ),
      ],
    );
  }
}
