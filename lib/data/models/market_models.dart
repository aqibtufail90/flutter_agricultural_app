import 'package:flutter/widgets.dart';

import 'models.dart';

class MarketCategory {
  const MarketCategory(this.id, this.name, this.icon, this.description);

  final String id;
  final String name;
  final IconData icon;
  final String description;
}

enum ListingStatus {
  active('Active'),
  sold('Sold'),
  draft('Draft');

  const ListingStatus(this.label);
  final String label;
}

/// Something a farmer offers on the marketplace. Listings are shared with
/// every signed-in user (drafts only with their seller).
class Product {
  const Product({
    required this.id,
    required this.title,
    required this.categoryId,
    required this.price,
    required this.unit,
    required this.quantity,
    required this.sellerId,
    required this.sellerName,
    required this.location,
    required this.image,
    required this.description,
    required this.postedAt,
    this.contactPhone,
    this.grade,
    this.negotiable = true,
    this.status = ListingStatus.active,
  });

  final String id;
  final String title;
  final String categoryId;

  /// PKR per [unit].
  final int price;
  final String unit;
  final double quantity;

  /// The seller's user id.
  final String sellerId;
  final String sellerName;
  final String location;

  /// Shared by the seller for buyers to call; optional.
  final String? contactPhone;

  /// A bundled photo (see `MarketCatalog.photos`).
  final String image;
  final String description;
  final DateTime postedAt;
  final String? grade;
  final bool negotiable;
  final ListingStatus status;

  int get postedDaysAgo {
    final d = Clock.today.difference(
      DateTime(postedAt.year, postedAt.month, postedAt.day),
    );
    return d.inDays < 0 ? 0 : d.inDays;
  }

  Product copyWith({ListingStatus? status}) => Product(
    id: id,
    title: title,
    categoryId: categoryId,
    price: price,
    unit: unit,
    quantity: quantity,
    sellerId: sellerId,
    sellerName: sellerName,
    location: location,
    contactPhone: contactPhone,
    image: image,
    description: description,
    postedAt: postedAt,
    grade: grade,
    negotiable: negotiable,
    status: status ?? this.status,
  );
}

/// A buyer looking for a crop, shared with every signed-in user.
class BuyerRequest {
  const BuyerRequest({
    required this.id,
    required this.buyerId,
    required this.buyer,
    required this.crop,
    required this.quantity,
    required this.unit,
    required this.targetPrice,
    required this.location,
    required this.needBy,
    required this.postedAt,
    this.contactPhone,
    this.notes,
    this.open = true,
  });

  final String id;

  /// The buyer's user id.
  final String buyerId;
  final String buyer;
  final CropType crop;
  final double quantity;
  final String unit;

  /// PKR per [unit] the buyer hopes to pay.
  final int targetPrice;
  final String location;
  final DateTime needBy;
  final DateTime postedAt;
  final String? contactPhone;
  final String? notes;
  final bool open;

  int get daysLeft {
    final d = DateTime(
      needBy.year,
      needBy.month,
      needBy.day,
    ).difference(Clock.today).inDays;
    return d < 0 ? 0 : d;
  }

  bool get expired =>
      DateTime(needBy.year, needBy.month, needBy.day).isBefore(Clock.today);
}

/// An offer on a listing (to buy) or on a buyer request (to sell). Each
/// person has at most one offer per listing or request: its id is their
/// user id, and sending again updates it.
class Offer {
  const Offer({
    required this.id,
    required this.fromName,
    required this.price,
    required this.quantity,
    required this.at,
    this.fromPhone,
    this.message,
  });

  /// The sender's user id.
  final String id;
  final String fromName;
  final String? fromPhone;
  final int price;
  final double quantity;
  final String? message;
  final DateTime at;
}

/// A crop price the farmer noted (at a mandi, from a dealer, or a sale), so
/// prices are compared from real quotes rather than guesses.
class PriceNote {
  const PriceNote({
    required this.id,
    required this.crop,
    required this.market,
    required this.price,
    required this.unit,
    required this.date,
    this.note,
  });

  final String id;
  final CropType crop;
  final String market;

  /// PKR per [unit].
  final int price;
  final String unit;
  final DateTime date;
  final String? note;
}
