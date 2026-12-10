import 'package:cloud_firestore/cloud_firestore.dart';

import '../catalog/catalog.dart';
import '../models/models.dart';
import 'data_failure.dart';
import 'workspace_collection.dart';

/// The marketplace: listings and buyer requests every signed-in user can
/// see, and offers that only their sender and the owner can see.
///
/// ```
/// listings/{id}                    sellerId == author's uid
/// listings/{id}/offers/{uid}       one offer per person, id == sender's uid
/// buyerRequests/{id}               buyerId == author's uid
/// buyerRequests/{id}/offers/{uid}
/// ```
///
/// Only the author can change or remove what they posted (see
/// firestore.rules). Lists are capped at [pageSize] newest first.
class MarketRepository {
  MarketRepository(this._db, this.uid, {this.onLateError});

  final FirebaseFirestore _db;
  final String uid;
  final void Function(DataFailure failure)? onLateError;

  static const pageSize = 200;

  CollectionReference<Map<String, dynamic>> get _listings =>
      _db.collection('listings');
  CollectionReference<Map<String, dynamic>> get _requests =>
      _db.collection('buyerRequests');

  // ----------------------------------------------------------------- listings

  /// Live listings from everyone, newest first.
  Stream<List<Product>> activeListings() => _listings
      .where('status', isEqualTo: ListingStatus.active.name)
      .orderBy('createdAt', descending: true)
      .limit(pageSize)
      .snapshots()
      .map((s) => _decodeAll(s, decodeListing));

  /// Everything this user listed, including drafts and sold ones.
  Stream<List<Product>> myListings() => _listings
      .where('sellerId', isEqualTo: uid)
      .snapshots()
      .map(
        (s) =>
            _decodeAll(s, decodeListing)
              ..sort((a, b) => b.postedAt.compareTo(a.postedAt)),
      );

  /// One seller's live listings.
  Stream<List<Product>> sellerListings(String sellerId) => _listings
      .where('sellerId', isEqualTo: sellerId)
      .where('status', isEqualTo: ListingStatus.active.name)
      .snapshots()
      .map(
        (s) =>
            _decodeAll(s, decodeListing)
              ..sort((a, b) => b.postedAt.compareTo(a.postedAt)),
      );

  /// One listing; null once it is removed (or if it is someone's draft).
  Stream<Product?> listing(String id) => _listings
      .doc(id)
      .snapshots()
      .map((d) => d.exists ? decodeListing(d.id, d.data()!) : null);

  Future<WriteOutcome> createListing(Product p) => commitWrite(
    _listings.doc(p.id).set({
      ...encodeListing(p),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }),
    onLateError: onLateError,
  );

  Future<WriteOutcome> setListingStatus(String id, ListingStatus status) =>
      commitWrite(
        _listings.doc(id).update({
          'status': status.name,
          'updatedAt': FieldValue.serverTimestamp(),
        }),
        onLateError: onLateError,
      );

  Future<WriteOutcome> deleteListing(String id) =>
      _deleteWithOffers(_listings.doc(id));

  /// Deletes a post together with the offers people sent on it (Firestore
  /// doesn't remove sub-collections by itself, and those offers hold other
  /// people's names and phone numbers). One atomic batch: the rules check
  /// the post while deleting its offers.
  Future<WriteOutcome> _deleteWithOffers(
    DocumentReference<Map<String, dynamic>> post,
  ) async {
    final QuerySnapshot<Map<String, dynamic>> offers;
    try {
      offers = await post.collection('offers').limit(maxOffersPerPost).get();
    } catch (e) {
      throw DataFailure.from(e);
    }
    final batch = _db.batch();
    for (final o in offers.docs) {
      batch.delete(o.reference);
    }
    batch.delete(post);
    return commitWrite(batch.commit(), onLateError: onLateError);
  }

  /// Offers removed with their post in one batch (a batch holds 500 writes).
  static const maxOffersPerPost = 450;

  // ----------------------------------------------------------- buyer requests

  /// Open requests from everyone, newest first.
  Stream<List<BuyerRequest>> openRequests() => _requests
      .where('open', isEqualTo: true)
      .orderBy('createdAt', descending: true)
      .limit(pageSize)
      .snapshots()
      .map((s) => _decodeAll(s, decodeRequest));

  Stream<List<BuyerRequest>> myRequests() => _requests
      .where('buyerId', isEqualTo: uid)
      .snapshots()
      .map(
        (s) =>
            _decodeAll(s, decodeRequest)
              ..sort((a, b) => b.postedAt.compareTo(a.postedAt)),
      );

  Future<WriteOutcome> createRequest(BuyerRequest r) => commitWrite(
    _requests.doc(r.id).set({
      ...encodeRequest(r),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }),
    onLateError: onLateError,
  );

  Future<WriteOutcome> closeRequest(String id) => commitWrite(
    _requests.doc(id).update({
      'open': false,
      'updatedAt': FieldValue.serverTimestamp(),
    }),
    onLateError: onLateError,
  );

  Future<WriteOutcome> deleteRequest(String id) =>
      _deleteWithOffers(_requests.doc(id));

  // ------------------------------------------------------------------- offers

  CollectionReference<Map<String, dynamic>> _offers(
    OfferTarget target,
    String parentId,
  ) => (target == OfferTarget.listing ? _listings : _requests)
      .doc(parentId)
      .collection('offers');

  /// Every offer on something this user posted, newest first.
  Stream<List<Offer>> offersOn(OfferTarget target, String parentId) =>
      _offers(target, parentId).snapshots().map(
        (s) => _decodeAll(s, decodeOffer)..sort((a, b) => b.at.compareTo(a.at)),
      );

  /// This user's own offer on [parentId], if they sent one.
  Stream<Offer?> myOffer(OfferTarget target, String parentId) =>
      _offers(target, parentId)
          .doc(uid)
          .snapshots()
          .map((d) => d.exists ? decodeOffer(d.id, d.data()!) : null);

  /// Sends (or updates) this user's offer.
  Future<WriteOutcome> sendOffer(
    OfferTarget target,
    String parentId,
    Offer o,
  ) => commitWrite(
    _offers(target, parentId).doc(uid).set({
      ...encodeOffer(o),
      // Lets the sender find (and delete) all their offers with one query
      // when they delete their account.
      'fromUid': uid,
    }),
    onLateError: onLateError,
  );

  Future<WriteOutcome> withdrawOffer(OfferTarget target, String parentId) =>
      commitWrite(
        _offers(target, parentId).doc(uid).delete(),
        onLateError: onLateError,
      );

  // ------------------------------------------------------------------ codecs

  static List<T> _decodeAll<T>(
    QuerySnapshot<Map<String, dynamic>> s,
    T Function(String id, Map<String, dynamic> m) decode,
  ) {
    final out = <T>[];
    for (final d in s.docs) {
      try {
        out.add(decode(d.id, d.data()));
      } catch (_) {
        // Skip a malformed document rather than failing the whole list.
      }
    }
    return out;
  }

  static String? _blank(String? s) =>
      s == null || s.trim().isEmpty ? null : s.trim();

  static Map<String, Object?> encodeListing(Product p) => {
    'sellerId': p.sellerId,
    'sellerName': p.sellerName.trim(),
    'title': p.title.trim(),
    'categoryId': p.categoryId,
    'price': p.price,
    'unit': p.unit,
    'quantity': p.quantity,
    'location': p.location.trim(),
    'contactPhone': _blank(p.contactPhone),
    'image': p.image,
    'description': p.description.trim(),
    'grade': _blank(p.grade),
    'negotiable': p.negotiable,
    'status': p.status.name,
  };

  static Product decodeListing(String id, Map<String, dynamic> m) {
    final d = DocData(m);
    return Product(
      id: id,
      title: d.str('title'),
      categoryId: d.str('categoryId', 'grains'),
      price: d.integer('price'),
      unit: d.str('unit', '40 kg'),
      quantity: d.dbl('quantity'),
      sellerId: d.str('sellerId'),
      sellerName: d.str('sellerName', 'Farmer'),
      location: d.str('location'),
      contactPhone: d.strOrNull('contactPhone'),
      image: d.str('image'),
      description: d.str('description'),
      postedAt: d.date('createdAt'),
      grade: d.strOrNull('grade'),
      negotiable: d.flag('negotiable', true),
      status: d.enumOf('status', ListingStatus.values, ListingStatus.draft),
    );
  }

  static Map<String, Object?> encodeRequest(BuyerRequest r) => {
    'buyerId': r.buyerId,
    'buyer': r.buyer.trim(),
    'crop': r.crop.id,
    'quantity': r.quantity,
    'unit': r.unit,
    'targetPrice': r.targetPrice,
    'location': r.location.trim(),
    'needBy': ts(r.needBy),
    'contactPhone': _blank(r.contactPhone),
    'notes': _blank(r.notes),
    'open': r.open,
  };

  static BuyerRequest decodeRequest(String id, Map<String, dynamic> m) {
    final d = DocData(m);
    return BuyerRequest(
      id: id,
      buyerId: d.str('buyerId'),
      buyer: d.str('buyer', 'Buyer'),
      crop: Catalog.cropById(d.strOrNull('crop')) ?? Catalog.other,
      quantity: d.dbl('quantity'),
      unit: d.str('unit', '40 kg'),
      targetPrice: d.integer('targetPrice'),
      location: d.str('location'),
      needBy: d.date('needBy'),
      postedAt: d.date('createdAt'),
      contactPhone: d.strOrNull('contactPhone'),
      notes: d.strOrNull('notes'),
      open: d.flag('open', true),
    );
  }

  static Map<String, Object?> encodeOffer(Offer o) => {
    'fromName': o.fromName.trim(),
    'fromPhone': _blank(o.fromPhone),
    'price': o.price,
    'quantity': o.quantity,
    'message': _blank(o.message),
    'at': FieldValue.serverTimestamp(),
  };

  static Offer decodeOffer(String id, Map<String, dynamic> m) {
    final d = DocData(m);
    return Offer(
      id: id,
      fromName: d.str('fromName', 'Farmer'),
      fromPhone: d.strOrNull('fromPhone'),
      price: d.integer('price'),
      quantity: d.dbl('quantity'),
      message: d.strOrNull('message'),
      at: d.date('at'),
    );
  }
}

enum OfferTarget { listing, request }
