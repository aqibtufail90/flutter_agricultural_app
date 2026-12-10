import '../../core/icons/phosphor_icons.dart';
import '../models/models.dart';

/// Agronomic reference: the growth stages of each crop group, with the day
/// (after sowing) each usually starts. Reference text bundled with the app,
/// not a record of the user's crops.
abstract final class CropStages {
  static const _wheat = [
    CropStage(
      'Sowing',
      0,
      'Seed drilled at 50 kg/acre into moist soil.',
      PhosphorIconsRegular.plant,
    ),
    CropStage(
      'Crown root',
      20,
      'First irrigation is critical for root set.',
      PhosphorIconsRegular.drop,
    ),
    CropStage(
      'Tillering',
      30,
      'Side shoots form; top-dress nitrogen now.',
      PhosphorIconsRegular.leaf,
    ),
    CropStage(
      'Jointing',
      60,
      'Stem elongates; watch for rust and aphids.',
      PhosphorIconsRegular.trendUp,
    ),
    CropStage(
      'Heading',
      95,
      'Ears emerge; avoid water stress.',
      PhosphorIconsRegular.grains,
    ),
    CropStage(
      'Grain filling',
      110,
      'Final irrigation at milk stage.',
      PhosphorIconsRegular.dropHalfBottom,
    ),
    CropStage(
      'Harvest',
      150,
      'Harvest at 12–14% grain moisture.',
      PhosphorIconsRegular.basket,
    ),
  ];

  static const _sugarcane = [
    CropStage(
      'Planting',
      0,
      'Three-bud setts planted in trenches.',
      PhosphorIconsRegular.plant,
    ),
    CropStage(
      'Germination',
      30,
      'Keep soil moist for even emergence.',
      PhosphorIconsRegular.drop,
    ),
    CropStage(
      'Tillering',
      60,
      'Earth-up and apply second nitrogen dose.',
      PhosphorIconsRegular.leaf,
    ),
    CropStage(
      'Grand growth',
      120,
      'Fastest growth; irrigate every 10–12 days.',
      PhosphorIconsRegular.trendUp,
    ),
    CropStage(
      'Maturity',
      240,
      'Sugar accumulates; reduce irrigation.',
      PhosphorIconsRegular.sun,
    ),
    CropStage(
      'Harvesting',
      285,
      'Cut close to ground and deliver within 24 h.',
      PhosphorIconsRegular.basket,
    ),
  ];

  static const _generic = [
    CropStage(
      'Sowing',
      0,
      'Seed or transplant into prepared beds.',
      PhosphorIconsRegular.plant,
    ),
    CropStage(
      'Establishment',
      15,
      'Light irrigation and gap filling.',
      PhosphorIconsRegular.drop,
    ),
    CropStage(
      'Vegetative',
      30,
      'Canopy builds; weed and feed.',
      PhosphorIconsRegular.leaf,
    ),
    CropStage(
      'Flowering',
      60,
      'Protect from heat and pest pressure.',
      PhosphorIconsRegular.flower,
    ),
    CropStage(
      'Fruit / grain set',
      80,
      'Steady moisture; potash if needed.',
      PhosphorIconsRegular.grains,
    ),
    CropStage(
      'Maturity',
      100,
      'Plan labour and market for harvest.',
      PhosphorIconsRegular.sun,
    ),
    CropStage(
      'Harvest',
      120,
      'Harvest, grade and record yield.',
      PhosphorIconsRegular.basket,
    ),
  ];

  static const _orchard = [
    CropStage(
      'Dormancy',
      0,
      'Prune and apply farmyard manure.',
      PhosphorIconsRegular.tree,
    ),
    CropStage(
      'Flowering',
      45,
      'Avoid sprays that harm pollinators.',
      PhosphorIconsRegular.flower,
    ),
    CropStage(
      'Fruit set',
      75,
      'Thin crowded fruit; feed micronutrients.',
      PhosphorIconsRegular.orange,
    ),
    CropStage(
      'Fruit growth',
      120,
      'Regular irrigation; watch for fruit fly.',
      PhosphorIconsRegular.trendUp,
    ),
    CropStage(
      'Colour break',
      240,
      'Reduce water to improve sweetness.',
      PhosphorIconsRegular.sun,
    ),
    CropStage(
      'Picking',
      280,
      'Pick in lots; grade and crate the same day.',
      PhosphorIconsRegular.basket,
    ),
  ];

  static List<CropStage> stagesFor(String cropId) => switch (cropId) {
    'wheat' => _wheat,
    'sugarcane' => _sugarcane,
    'kinnow' || 'fruits' => _orchard,
    _ => _generic,
  };

  /// Index of the stage a crop is in, from the days since it was sown
  /// (scaled to the crop's own season length).
  static int currentStage(ActiveCrop c) {
    final stages = stagesFor(c.crop.id);
    final last = stages.last.startDay;
    final day = c.progress * last;
    var idx = 0;
    for (var i = 0; i < stages.length; i++) {
      if (day >= stages[i].startDay) idx = i;
    }
    return idx;
  }

  /// Typical days from sowing to harvest, used as the default expected
  /// harvest date when a crop is added (the user can change it).
  static int typicalDays(String cropId) => switch (cropId) {
    'wheat' => 150,
    'rice' => 120,
    'cotton' => 170,
    'maize' => 110,
    'sugarcane' => 330,
    'potato' => 100,
    'vegetables' => 90,
    'kinnow' || 'fruits' => 240,
    _ => 120,
  };
}
