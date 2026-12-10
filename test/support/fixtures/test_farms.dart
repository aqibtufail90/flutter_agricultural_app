import 'package:flutter_agricultural_app/core/constants/app_images.dart';
import 'package:flutter_agricultural_app/data/catalog/catalog.dart';
import 'package:flutter_agricultural_app/data/models/models.dart';

/// Farms written to the fake Firestore for widget tests (test fixtures
/// only: the app itself never seeds data).
const testFarms = [
  Farm(
    id: 'green-valley',
    name: 'Green Valley Farm',
    location: 'Sahiwal, Punjab',
    acres: 42,
    coverImage: AppImages.farmCover,
    irrigation: 'Canal + Tubewell',
    soil: 'Loam',
    fields: [
      FieldPlot(
        id: 'f1',
        name: 'North Block',
        acres: 12,
        status: FieldStatus.growing,
        crop: Catalog.wheat,
        stage: 'Tillering',
        progress: 0.24,
      ),
      FieldPlot(
        id: 'f2',
        name: 'Canal Side',
        acres: 8,
        status: FieldStatus.harvesting,
        crop: Catalog.sugarcane,
        stage: 'Harvesting',
        progress: 0.9,
      ),
      FieldPlot(
        id: 'f3',
        name: 'South Block',
        acres: 6,
        status: FieldStatus.growing,
        crop: Catalog.maize,
        stage: 'Grain filling',
        progress: 0.78,
      ),
      FieldPlot(
        id: 'f4',
        name: 'East Plot',
        acres: 4,
        status: FieldStatus.growing,
        crop: Catalog.potato,
        stage: 'Tuber bulking',
        progress: 0.56,
      ),
      FieldPlot(
        id: 'f5',
        name: 'Orchard',
        acres: 5,
        status: FieldStatus.harvesting,
        crop: Catalog.kinnow,
        stage: 'Picking',
        progress: 0.84,
      ),
      FieldPlot(
        id: 'f6',
        name: 'West Plot',
        acres: 7,
        status: FieldStatus.preparing,
        stage: 'Land preparation',
      ),
    ],
  ),
  Farm(
    id: 'riverside',
    name: 'Riverside Fields',
    location: 'Okara, Punjab',
    acres: 18,
    coverImage: AppImages.farmAerial,
    irrigation: 'Tubewell',
    soil: 'Clay loam',
    fields: [
      FieldPlot(
        id: 'r1',
        name: 'River Bank',
        acres: 10,
        status: FieldStatus.growing,
        crop: Catalog.wheat,
        stage: 'Crown root',
        progress: 0.14,
      ),
      FieldPlot(
        id: 'r2',
        name: 'Back Acres',
        acres: 5,
        status: FieldStatus.growing,
        crop: Catalog.vegetables,
        stage: 'Vegetative',
        progress: 0.4,
      ),
      FieldPlot(
        id: 'r3',
        name: 'Nursery',
        acres: 3,
        status: FieldStatus.fallow,
        stage: 'Resting',
      ),
    ],
  ),
];
