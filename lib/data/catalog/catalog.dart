import '../../core/constants/app_images.dart';
import '../models/models.dart';

/// Reference lists bundled with the app: crop types and the options offered
/// by forms. These describe what a user can choose, never what they have:
/// a user's own records always come from Firestore.
abstract final class Catalog {
  // ---------------------------------------------------------------------------
  // Crop types
  // ---------------------------------------------------------------------------
  static const wheat = CropType(
    id: 'wheat',
    name: 'Wheat',
    season: 'Rabi',
    image: AppImages.cropWheat,
  );
  static const rice = CropType(
    id: 'rice',
    name: 'Rice',
    season: 'Kharif',
    image: AppImages.cropRice,
  );
  static const cotton = CropType(
    id: 'cotton',
    name: 'Cotton',
    season: 'Kharif',
    art: CropArt.cotton,
  );
  static const maize = CropType(
    id: 'maize',
    name: 'Maize',
    season: 'Kharif · Spring',
    image: AppImages.cropMaize,
  );
  static const sugarcane = CropType(
    id: 'sugarcane',
    name: 'Sugarcane',
    season: 'Annual',
    art: CropArt.sugarcane,
  );
  static const vegetables = CropType(
    id: 'vegetables',
    name: 'Vegetables',
    season: 'All seasons',
    image: AppImages.cropVegetables,
  );
  static const fruits = CropType(
    id: 'fruits',
    name: 'Fruits',
    season: 'Orchards',
    image: AppImages.cropFruits,
  );
  static const other = CropType(
    id: 'other',
    name: 'Other crops',
    season: 'Pulses, fodder…',
    image: AppImages.cropOther,
  );
  static const potato = CropType(
    id: 'potato',
    name: 'Potato',
    season: 'Rabi',
    image: AppImages.cropVegetables,
  );
  static const kinnow = CropType(
    id: 'kinnow',
    name: 'Kinnow',
    season: 'Orchard',
    image: AppImages.orchard,
  );

  /// Crop groups offered during setup and when planting a field.
  static const List<CropType> selectableCrops = [
    wheat,
    rice,
    cotton,
    maize,
    sugarcane,
    vegetables,
    fruits,
    other,
  ];

  static const List<CropType> allCrops = [...selectableCrops, potato, kinnow];

  /// The crop type with [id], or null for an id this version doesn't know.
  static CropType? cropById(String? id) {
    if (id == null) return null;
    for (final c in allCrops) {
      if (c.id == id) return c;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Farm options
  // ---------------------------------------------------------------------------

  /// Cover photos a farm can use (bundled, so they cost no storage).
  static const farmCovers = [
    AppImages.farmCover,
    AppImages.farmAerial,
    AppImages.welcomeField,
    AppImages.cropRows,
    AppImages.orchard,
    AppImages.paddyTractor,
  ];

  // ---------------------------------------------------------------------------
  // Profile options
  // ---------------------------------------------------------------------------
  static const countries = [
    'Pakistan',
    'India',
    'Bangladesh',
    'United Arab Emirates',
    'Saudi Arabia',
    'Egypt',
    'Kenya',
    'United Kingdom',
  ];

  static const provincesByCountry = {
    'Pakistan': [
      'Punjab',
      'Sindh',
      'Khyber Pakhtunkhwa',
      'Balochistan',
      'Gilgit-Baltistan',
      'Azad Kashmir',
      'Islamabad Capital Territory',
    ],
  };

  static const citiesByProvince = {
    'Punjab': [
      'Sahiwal',
      'Okara',
      'Faisalabad',
      'Multan',
      'Lahore',
      'Bahawalpur',
      'Rahim Yar Khan',
      'Sargodha',
      'Gujranwala',
    ],
    'Sindh': ['Hyderabad', 'Sukkur', 'Larkana', 'Mirpur Khas', 'Nawabshah'],
    'Khyber Pakhtunkhwa': [
      'Peshawar',
      'Mardan',
      'Charsadda',
      'Dera Ismail Khan',
      'Swat',
    ],
    'Balochistan': ['Quetta', 'Naseerabad', 'Lasbela', 'Turbat'],
  };

  static const languages = ['English', 'Urdu', 'Punjabi', 'Sindhi', 'Pashto'];

  static const experience = ['Under 2 yrs', '2–5 yrs', '5–10 yrs', '10+ yrs'];
}
