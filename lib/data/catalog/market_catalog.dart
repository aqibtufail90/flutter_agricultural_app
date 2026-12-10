import '../../core/constants/app_images.dart';
import '../../core/icons/phosphor_icons.dart';
import '../models/market_models.dart';

/// Fixed options for the marketplace and price log (labels, not data).
abstract final class MarketCatalog {
  static const categories = [
    MarketCategory(
      'grains',
      'Grains',
      PhosphorIconsRegular.grains,
      'Wheat, rice, maize',
    ),
    MarketCategory(
      'fruits',
      'Fruits',
      PhosphorIconsRegular.orange,
      'Citrus, mango, guava',
    ),
    MarketCategory(
      'vegetables',
      'Vegetables',
      PhosphorIconsRegular.carrot,
      'Potato, onion, greens',
    ),
    MarketCategory(
      'seeds',
      'Seeds',
      PhosphorIconsRegular.plant,
      'Certified & hybrid seed',
    ),
    MarketCategory(
      'inputs',
      'Inputs',
      PhosphorIconsRegular.flask,
      'Fertilizer, sprays',
    ),
    MarketCategory(
      'machinery',
      'Machinery',
      PhosphorIconsRegular.tractor,
      'Buy, sell or rent',
    ),
    MarketCategory(
      'livestock',
      'Livestock',
      PhosphorIconsRegular.cow,
      'Cattle, feed, fodder',
    ),
  ];

  static MarketCategory? category(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Bundled photos a listing can use (they cost no storage).
  static const photos = [
    AppImages.cropWheat,
    AppImages.cropRice,
    AppImages.cropMaize,
    AppImages.cropVegetables,
    AppImages.orchard,
    AppImages.tractor,
  ];

  static const grades = ['Grade A', 'Grade B', 'Export', 'Certified', 'Mixed'];

  static const listingUnits = [
    '40 kg',
    'kg',
    'crate',
    '50 kg bag',
    'acre',
    'day',
  ];

  static const priceUnits = ['40 kg', 'kg', 'crate', '100 kg', 'maund'];
}
