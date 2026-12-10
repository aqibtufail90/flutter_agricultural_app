import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../../core/router/routes.dart';
import '../../core/ui.dart';
import '../../data/catalog/catalog.dart';
import '../../data/catalog/market_catalog.dart';
import '../../data/firestore/market_repository.dart';
import '../../data/models/models.dart';
import '../../state/account_state.dart';
import '../../state/app_state.dart';
import '../../state/modules_state.dart';

MarketCategory? categoryById(String id) => MarketCatalog.category(id);

String _posted(int days) =>
    days == 0 ? 'Today' : (days == 1 ? 'Yesterday' : '$days days ago');

/// Where the signed-in user is, for new listings and requests.
String _myLocation(UserProfile p) =>
    [p.city, p.province].where((s) => s.trim().isNotEmpty).join(', ');

Future<void> _copyPhone(BuildContext context, String phone) async {
  await Clipboard.setData(ClipboardData(text: phone));
  if (context.mounted) {
    showToast(context, '$phone copied.', icon: PhosphorIconsFill.phone);
  }
}

/// Loading, error and data states for a marketplace stream.
class _Async<T> extends ConsumerWidget {
  const _Async(this.value, this.builder, {required this.retry});

  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final ProviderOrFamily retry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (value) {
      AsyncData(:final value) => builder(value),
      AsyncError(:final error) when !value.hasValue => ErrorStateWidget(
        title: 'Couldn\'t load the marketplace',
        message: DataFailure.from(error).message,
        onRetry: () => ref.invalidate(retry),
      ),
      _ when value.hasValue => builder(value.requireValue),
      _ => const LoadingStateWidget(cards: 2),
    };
  }
}

/// Photo card for a product in a grid.
class ProductCard extends ConsumerWidget {
  const ProductCard({super.key, required this.p});

  final Product p;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedProductsProvider).contains(p.id);
    return Pressable(
      onTap: () => context.open(Routes.product(p.id)),
      scale: 0.97,
      semanticLabel: p.title,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: AppRadius.brLg,
          border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(5),
              child: AspectRatio(
                aspectRatio: 1.15,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AppImage(
                      p.image,
                      borderRadius: AppRadius.brMd,
                      decodeWidth: 220,
                    ),
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Pressable(
                        onTap: () => toggleSavedListing(ref, p.id),
                        scale: 0.85,
                        semanticLabel: saved ? 'Remove from saved' : 'Save',
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: AnimatedSwitcher(
                            duration: AppMotion.fast,
                            transitionBuilder: (c, a) =>
                                ScaleTransition(scale: a, child: c),
                            child: Icon(
                              saved
                                  ? PhosphorIconsFill.heart
                                  : PhosphorIconsRegular.heart,
                              key: ValueKey(saved),
                              size: 16,
                              color: saved
                                  ? AppColors.error
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (p.grade != null)
                      Positioned(
                        left: 6,
                        top: 6,
                        child: StatusChip(
                          label: p.grade!,
                          tone: ChipTone.dark,
                          dense: true,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(11, 4, 11, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label.copyWith(height: 1.3),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      TextSpan(
                        text: Fmt.rs(p.price),
                        style: AppTypography.numberS.copyWith(
                          color: AppColors.forest,
                        ),
                        children: [
                          TextSpan(
                            text: ' / ${p.unit}',
                            style: AppTypography.micro,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        PhosphorIconsRegular.mapPin,
                        size: 12,
                        color: AppColors.textTertiary,
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          [
                            if (p.location.isNotEmpty) p.location,
                            _posted(p.postedDaysAgo),
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.micro.copyWith(
                            fontWeight: FontWeight.w500,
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
    );
  }
}

/// Responsive product grid: 2 columns on phones, more on tablets.
class ProductGrid extends StatelessWidget {
  const ProductGrid({super.key, required this.products});

  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    return ResponsiveGrid(
      minItemWidth: 150,
      minColumns: 2,
      maxColumns: 4,
      spacing: 12,
      runSpacing: 14,
      children: [
        for (var i = 0; i < products.length; i++)
          EntranceFade(
            index: i,
            child: ProductCard(p: products[i]),
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Marketplace home
// -----------------------------------------------------------------------------
class MarketplaceScreen extends ConsumerWidget {
  const MarketplaceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(signedInUidProvider);
    final listings = ref.watch(marketListingsProvider);
    final mine = ref.watch(myListingsProvider).value ?? const <Product>[];
    final myCrops = {
      ...ref.watch(currentProfileProvider.select((p) => p.crops)),
      for (final c in ref.watch(activeCropsProvider)) c.crop.id,
    };
    final requests = (ref.watch(buyerRequestsProvider).value ?? const [])
        .where((r) => r.buyerId != uid && !r.expired)
        .toList();
    final forMe = requests.where((r) => myCrops.contains(r.crop.id)).toList();
    int count(ListingStatus s) => mine.where((p) => p.status == s).length;
    return PremiumPage(
      eyebrow: 'Marketplace',
      title: 'Buy & sell',
      subtitle: 'Produce, inputs and machinery from farmers on GrowLedger',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Create listing',
          onPressed: () => context.open(Routes.newListing),
        ),
      ],
      header: Pressable(
        onTap: () => context.open(Routes.products()),
        scale: 0.99,
        semanticLabel: 'Search the marketplace',
        child: IgnorePointer(
          child: PremiumSearchField(
            hint: 'Search crops, seed, machinery…',
            onChanged: (_) {},
          ),
        ),
      ),
      children: [
        SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: MarketCatalog.categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final c = MarketCatalog.categories[i];
              return SizedBox(
                width: 74,
                child: ShortcutButton(
                  icon: c.icon,
                  label: c.name,
                  onTap: () => context.open(Routes.products(category: c.id)),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        InsightBanner(
          tone: BannerTone.info,
          icon: PhosphorIconsFill.megaphone,
          title: forMe.isNotEmpty
              ? '${forMe.length} ${forMe.length == 1 ? 'buyer is' : 'buyers are'} looking for crops you grow'
              : requests.isEmpty
              ? 'Buyer requests'
              : '${requests.length} open buyer ${requests.length == 1 ? 'request' : 'requests'}',
          message: forMe.isNotEmpty
              ? {for (final r in forMe) r.crop.name}.join(', ')
              : 'Post what you want to buy, or answer buyers with an offer.',
          actionLabel: 'See buyer requests',
          onAction: () => context.open(Routes.buyerRequests),
        ),
        Section(
          title: 'Your listings',
          actionLabel: 'Manage',
          onAction: () => context.open(Routes.myListings),
          child: AppCard(
            onTap: () => context.open(Routes.myListings),
            child: Row(
              children: [
                Expanded(
                  child: MiniStat(
                    label: 'Active',
                    value: '${count(ListingStatus.active)}',
                    icon: PhosphorIconsRegular.storefront,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: MiniStat(
                    label: 'Drafts',
                    value: '${count(ListingStatus.draft)}',
                    icon: PhosphorIconsRegular.floppyDisk,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: MiniStat(
                    label: 'Sold',
                    value: '${count(ListingStatus.sold)}',
                    icon: PhosphorIconsRegular.checkCircle,
                  ),
                ),
              ],
            ),
          ),
        ),
        Section(
          title: 'Latest listings',
          actionLabel: 'Browse all',
          onAction: () => context.open(Routes.products()),
          child: _Async(listings, retry: marketListingsProvider, (all) {
            final others = all.where((p) => p.sellerId != uid).toList();
            if (others.isEmpty) {
              return AppCard(
                child: EmptyStateWidget(
                  compact: true,
                  icon: PhosphorIconsRegular.storefront,
                  title: 'No listings yet',
                  message:
                      'Listings from other farmers appear here as soon as they post them.',
                  actionLabel: 'Create listing',
                  onAction: () => context.open(Routes.newListing),
                ),
              );
            }
            return ProductGrid(products: others.take(6).toList());
          }),
        ),
        const SizedBox(height: 18),
        AppButton(
          label: 'All categories',
          icon: PhosphorIconsRegular.squaresFour,
          variant: AppButtonVariant.secondary,
          onPressed: () => context.open(Routes.marketCategories),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Agricultural products
// -----------------------------------------------------------------------------
class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key, this.category});

  final String? category;

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsState();
}

class _ProductsState extends ConsumerState<ProductsScreen> {
  late int _cat = widget.category == null
      ? 0
      : MarketCatalog.categories.indexWhere((c) => c.id == widget.category) + 1;
  int _sort = 0;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(signedInUidProvider);
    final listings = ref.watch(marketListingsProvider);
    final cats = MarketCatalog.categories;
    final q = _q.toLowerCase();
    final shown = (listings.value ?? const <Product>[]).where((p) {
      final c = _cat == 0 || p.categoryId == cats[_cat - 1].id;
      return p.sellerId != uid &&
          c &&
          (q.isEmpty ||
              p.title.toLowerCase().contains(q) ||
              p.location.toLowerCase().contains(q));
    }).toList();
    switch (_sort) {
      case 1:
        shown.sort((a, b) => a.price.compareTo(b.price));
      case 2:
        shown.sort((a, b) => b.price.compareTo(a.price));
      default:
        shown.sort((a, b) => b.postedAt.compareTo(a.postedAt));
    }
    return PremiumPage(
      eyebrow: 'Marketplace',
      title: _cat == 0 ? 'All products' : cats[_cat - 1].name,
      subtitle: listings.hasValue ? '${shown.length} listings' : 'Loading…',
      header: PremiumSearchField(
        hint: 'Search products or places',
        onChanged: (v) => setState(() => _q = v),
        trailing: Pressable(
          onTap: () => setState(() => _sort = (_sort + 1) % 3),
          semanticLabel: 'Change sort order',
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: AppRadius.brMd,
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  PhosphorIconsRegular.sortAscending,
                  size: 18,
                  color: AppColors.forest,
                ),
                const SizedBox(width: 6),
                Text(
                  const ['Newest', 'Lowest price', 'Highest price'][_sort],
                  style: AppTypography.label.copyWith(color: AppColors.forest),
                ),
              ],
            ),
          ),
        ),
      ),
      filters: FilterBar(
        fullWidth: true,
        labels: ['All', for (final c in cats) c.name],
        icons: [PhosphorIconsRegular.squaresFour, for (final c in cats) c.icon],
        index: _cat,
        onChanged: (i) => setState(() => _cat = i),
      ),
      children: [
        _Async(
          listings,
          retry: marketListingsProvider,
          (_) => shown.isEmpty
              ? AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.storefront,
                    title: q.isEmpty
                        ? 'No listings here yet'
                        : 'Nothing matches "$_q"',
                    message: q.isEmpty
                        ? 'Be the first to list in this category.'
                        : 'Try another word or category.',
                    actionLabel: 'Create listing',
                    onAction: () => context.open(Routes.newListing),
                  ),
                )
              : ProductGrid(products: shown),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Product details
// -----------------------------------------------------------------------------
class ProductDetailsScreen extends ConsumerWidget {
  const ProductDetailsScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(listingProvider(id));
    final p = value.value;
    if (p == null) {
      return PremiumPage(
        title: value.isLoading ? 'Listing' : 'Listing not found',
        children: [
          if (value.isLoading)
            const LoadingStateWidget(cards: 2)
          else
            const EmptyStateWidget(
              icon: PhosphorIconsRegular.storefront,
              title: 'This listing is gone',
              message: 'It may have been sold or removed by the seller.',
            ),
        ],
      );
    }
    final uid = ref.watch(signedInUidProvider);
    final mine = p.sellerId == uid;
    final saved = ref.watch(savedProductsProvider).contains(p.id);
    final similar = (ref.watch(marketListingsProvider).value ?? const [])
        .where(
          (x) =>
              x.id != p.id && x.sellerId != uid && x.categoryId == p.categoryId,
        )
        .take(4)
        .toList();
    final myOffer = mine
        ? null
        : ref.watch(myOfferProvider((OfferTarget.listing, p.id))).value;
    return PremiumPage(
      eyebrow: categoryById(p.categoryId)?.name ?? 'Product',
      title: p.title,
      subtitle: [
        if (p.location.isNotEmpty) p.location,
        _posted(p.postedDaysAgo),
      ].join(' · '),
      actions: [
        HeaderAction(
          icon: saved ? PhosphorIconsFill.heart : PhosphorIconsRegular.heart,
          tooltip: saved ? 'Saved' : 'Save',
          onPressed: () => toggleSavedListing(ref, p.id),
        ),
      ],
      bottomBar: mine
          ? PrimaryButton(
              label: 'Manage listing',
              icon: PhosphorIconsBold.storefront,
              onPressed: () => context.open(Routes.myListings),
            )
          : p.status != ListingStatus.active
          ? null
          : Row(
              children: [
                if (p.contactPhone != null) ...[
                  SquareIconButton(
                    icon: PhosphorIconsRegular.phone,
                    tooltip: 'Copy seller\'s number',
                    onPressed: () => _copyPhone(context, p.contactPhone!),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: PrimaryButton(
                    label: myOffer == null ? 'Make an offer' : 'Change offer',
                    icon: PhosphorIconsBold.handCoins,
                    onPressed: () => showOfferSheet(
                      context,
                      target: OfferTarget.listing,
                      parentId: p.id,
                      title: p.title,
                      unit: p.unit,
                      price: myOffer?.price ?? p.price,
                      quantity: myOffer?.quantity,
                    ),
                  ),
                ),
              ],
            ),
      children: [
        AspectRatio(
          aspectRatio: Responsive.isTablet(context) ? 2.2 : 4 / 3,
          child: AppImage(p.image, borderRadius: AppRadius.brXl),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: Fmt.rs(p.price),
                  style: AppTypography.numberL.copyWith(
                    color: AppColors.forest,
                  ),
                  children: [
                    TextSpan(
                      text: '  per ${p.unit}',
                      style: AppTypography.caption,
                    ),
                  ],
                ),
              ),
            ),
            if (p.status != ListingStatus.active)
              StatusChip(
                label: p.status.label,
                tone: ChipTone.neutral,
                dense: true,
              )
            else if (p.negotiable)
              const StatusChip(
                label: 'Negotiable',
                tone: ChipTone.active,
                dense: true,
              ),
          ],
        ),
        const SizedBox(height: 14),
        InfoGrid(
          items: [
            InfoItem(
              'Available',
              '${Fmt.grouped(p.quantity)} × ${p.unit}',
              icon: PhosphorIconsRegular.package,
            ),
            InfoItem(
              'Quality',
              p.grade ?? 'Not graded',
              icon: PhosphorIconsRegular.sealCheck,
            ),
            InfoItem(
              'Location',
              p.location.isEmpty ? 'Not given' : p.location,
              icon: PhosphorIconsRegular.mapPin,
            ),
            InfoItem(
              'Posted',
              Fmt.fullDate(p.postedAt),
              icon: PhosphorIconsRegular.calendarBlank,
            ),
          ],
        ),
        if (p.description.isNotEmpty)
          Section(
            title: 'Description',
            child: AppCard(
              child: Text(p.description, style: AppTypography.body),
            ),
          ),
        if (myOffer != null) ...[
          const SizedBox(height: 12),
          InsightBanner(
            tone: BannerTone.positive,
            icon: PhosphorIconsFill.paperPlaneTilt,
            title: 'You offered ${Fmt.rs(myOffer.price)} / ${p.unit}',
            message:
                'For ${Fmt.grouped(myOffer.quantity)} × ${p.unit}, sent ${Fmt.relativeDay(myOffer.at, Clock.today).toLowerCase()}. ${p.sellerName} can see it and your number if you shared it.',
            actionLabel: 'Withdraw offer',
            onAction: () => marketWrite(
              ref,
              (r) => r.withdrawOffer(OfferTarget.listing, p.id),
            ),
          ),
        ],
        if (mine)
          _OffersSection(
            target: OfferTarget.listing,
            parentId: p.id,
            unit: p.unit,
          )
        else
          Section(
            title: 'Seller',
            child: AppCard(
              onTap: () => context.open(Routes.seller(p.sellerId)),
              child: Row(
                children: [
                  UserAvatar(name: p.sellerName, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.sellerName, style: AppTypography.subtitle),
                        Text(
                          p.contactPhone ?? 'Reach them with an offer',
                          style: AppTypography.caption,
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    PhosphorIconsRegular.caretRight,
                    size: 16,
                    color: AppColors.textTertiary,
                  ),
                ],
              ),
            ),
          ),
        if (similar.isNotEmpty)
          Section(
            title: 'Similar listings',
            child: ProductGrid(products: similar),
          ),
      ],
    );
  }
}

/// Offers others sent on something this user posted.
class _OffersSection extends ConsumerWidget {
  const _OffersSection({
    required this.target,
    required this.parentId,
    required this.unit,
  });

  final OfferTarget target;
  final String parentId;
  final String unit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(offersOnProvider((target, parentId)));
    final offers = value.value ?? const <Offer>[];
    return Section(
      title: 'Offers',
      subtitle: value.hasValue ? '${offers.length} received' : null,
      child: value.isLoading && !value.hasValue
          ? const LoadingStateWidget(cards: 1)
          : offers.isEmpty
          ? const AppCard(
              child: EmptyStateWidget(
                compact: true,
                icon: PhosphorIconsRegular.handCoins,
                title: 'No offers yet',
                message: 'Offers from other farmers and buyers appear here.',
              ),
            )
          : ListCard(
              children: [
                for (final o in offers)
                  PremiumListTile(
                    leading: UserAvatar(name: o.fromName, size: 40),
                    title: o.fromName,
                    subtitle: [
                      '${Fmt.grouped(o.quantity)} × $unit',
                      Fmt.relativeDay(o.at, Clock.today),
                      if (o.message != null) o.message!,
                    ].join(' · '),
                    value: Fmt.rs(o.price),
                    caption: o.fromPhone == null
                        ? 'per $unit'
                        : 'tap to copy no.',
                    valueColor: AppColors.primary,
                    onTap: o.fromPhone == null
                        ? null
                        : () => _copyPhone(context, o.fromPhone!),
                  ),
              ],
            ),
    );
  }
}

/// Sends (or updates) this user's offer on a listing or buyer request.
Future<void> showOfferSheet(
  BuildContext context, {
  required OfferTarget target,
  required String parentId,
  required String title,
  required String unit,
  required int price,
  double? quantity,
  bool selling = false,
}) {
  return showAppBottomSheet<void>(
    context: context,
    title: selling ? 'Offer to sell' : 'Make an offer',
    subtitle: title,
    builder: (sheet) => _OfferForm(
      target: target,
      parentId: parentId,
      unit: unit,
      price: price,
      quantity: quantity,
      onDone: (message) {
        Navigator.pop(sheet);
        showToast(context, message, icon: PhosphorIconsFill.paperPlaneTilt);
      },
    ),
  );
}

class _OfferForm extends ConsumerStatefulWidget {
  const _OfferForm({
    required this.target,
    required this.parentId,
    required this.unit,
    required this.price,
    required this.quantity,
    required this.onDone,
  });

  final OfferTarget target;
  final String parentId;
  final String unit;
  final int price;
  final double? quantity;
  final ValueChanged<String> onDone;

  @override
  ConsumerState<_OfferForm> createState() => _OfferFormState();
}

class _OfferFormState extends ConsumerState<_OfferForm> {
  late final _price = TextEditingController(text: '${widget.price}');
  late final _qty = TextEditingController(
    text: widget.quantity == null
        ? ''
        : Fmt.grouped(widget.quantity!).replaceAll(',', ''),
  );
  final _message = TextEditingController();
  late bool _sharePhone = ref.read(currentProfileProvider).phone.isNotEmpty;
  bool _submitted = false;
  bool _saving = false;

  @override
  void dispose() {
    _price.dispose();
    _qty.dispose();
    _message.dispose();
    super.dispose();
  }

  String? get _priceError =>
      (int.tryParse(_price.text) ?? 0) <= 0 ? 'Enter your price' : null;
  String? get _qtyError =>
      (double.tryParse(_qty.text) ?? 0) <= 0 ? 'How much?' : null;

  Future<void> _send() async {
    setState(() => _submitted = true);
    if (_priceError != null || _qtyError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    final profile = ref.read(currentProfileProvider);
    final uid = ref.read(signedInUidProvider);
    if (uid == null) return;
    setState(() => _saving = true);
    final price = int.parse(_price.text);
    final outcome = await marketWrite(
      ref,
      (r) => r.sendOffer(
        widget.target,
        widget.parentId,
        Offer(
          id: uid,
          fromName: profile.fullName,
          fromPhone: _sharePhone ? profile.phone : null,
          price: price,
          quantity: double.parse(_qty.text),
          message: _message.text,
          at: Clock.now(),
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (outcome == null) return;
    widget.onDone(
      outcome == WriteOutcome.queuedOffline
          ? 'Offer saved. It will be sent when you\'re back online.'
          : 'Offer of ${Fmt.rs(price)}/${widget.unit} sent.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final phone = ref.watch(currentProfileProvider.select((p) => p.phone));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: CustomTextField(
                label: 'Your price / ${widget.unit}',
                controller: _price,
                prefixText: 'Rs ',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                errorText: _submitted ? _priceError : null,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CustomTextField(
                label: 'Quantity',
                controller: _qty,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                errorText: _submitted ? _qtyError : null,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        CustomTextField(
          label: 'Message (optional)',
          hint: 'Delivery, timing, quality…',
          controller: _message,
          maxLines: 2,
          textCapitalization: TextCapitalization.sentences,
        ),
        if (phone.isNotEmpty)
          SettingsTile(
            icon: PhosphorIconsRegular.phone,
            title: 'Share my number',
            subtitle: phone,
            showChevron: false,
            trailing: Switch(
              value: _sharePhone,
              onChanged: (v) => setState(() => _sharePhone = v),
            ),
          ),
        const SizedBox(height: 18),
        PrimaryButton(
          label: 'Send offer',
          icon: PhosphorIconsBold.paperPlaneTilt,
          loading: _saving,
          onPressed: _send,
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Seller
// -----------------------------------------------------------------------------
class SellerScreen extends ConsumerWidget {
  const SellerScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(sellerListingsProvider(id));
    final listings = value.value ?? const <Product>[];
    final first = listings.firstOrNull;
    return PremiumPage(
      eyebrow: 'Seller',
      title: first?.sellerName ?? 'Seller',
      subtitle: first == null || first.location.isEmpty ? null : first.location,
      bottomBar: first?.contactPhone == null
          ? null
          : PrimaryButton(
              label: 'Copy phone number',
              icon: PhosphorIconsBold.phone,
              onPressed: () => _copyPhone(context, first!.contactPhone!),
            ),
      children: [
        _Async(
          value,
          retry: sellerListingsProvider(id),
          (_) => listings.isEmpty
              ? const AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.storefront,
                    title: 'Nothing listed right now',
                    message: 'This seller has no live listings.',
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      child: Row(
                        children: [
                          UserAvatar(
                            name: first!.sellerName,
                            size: 64,
                            ring: true,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: MiniStat(
                              label: 'Live listings',
                              value: '${listings.length}',
                            ),
                          ),
                        ],
                      ),
                    ),
                    Section(
                      title: 'Listings',
                      child: ProductGrid(products: listings),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Buyer requests
// -----------------------------------------------------------------------------
class BuyerRequestsScreen extends ConsumerStatefulWidget {
  const BuyerRequestsScreen({super.key});

  @override
  ConsumerState<BuyerRequestsScreen> createState() => _BuyerRequestsState();
}

class _BuyerRequestsState extends ConsumerState<BuyerRequestsScreen> {
  int _tab = 0;
  int _crop = 0;

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(signedInUidProvider);
    final open = ref.watch(buyerRequestsProvider);
    final mine = ref.watch(myBuyerRequestsProvider);
    final others = (open.value ?? const <BuyerRequest>[])
        .where((r) => r.buyerId != uid && !r.expired)
        .toList();
    final crops = [
      'All',
      ...{for (final r in others) r.crop.name},
    ];
    final crop = _crop.clamp(0, crops.length - 1);
    final shown = crop == 0
        ? others
        : others.where((r) => r.crop.name == crops[crop]).toList();
    return PremiumPage(
      eyebrow: 'Marketplace',
      title: 'Buyer requests',
      subtitle: 'People looking to buy, and what you asked for',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Post a request',
          onPressed: () => showBuyerRequestSheet(context),
        ),
      ],
      header: SegmentedTabs(
        labels: const ['Open requests', 'My requests'],
        counts: [others.length, (mine.value ?? const []).length],
        index: _tab,
        onChanged: (i) => setState(() => _tab = i),
      ),
      filters: _tab == 0 && crops.length > 2
          ? FilterBar(
              fullWidth: true,
              labels: crops,
              index: crop,
              onChanged: (i) => setState(() => _crop = i),
            )
          : null,
      children: [
        if (_tab == 0)
          _Async(
            open,
            retry: buyerRequestsProvider,
            (_) => shown.isEmpty
                ? AppCard(
                    child: EmptyStateWidget(
                      compact: true,
                      icon: PhosphorIconsRegular.megaphone,
                      title: 'No open requests',
                      message:
                          'When someone posts what they want to buy, it shows up here.',
                      actionLabel: 'Post a request',
                      onAction: () => showBuyerRequestSheet(context),
                    ),
                  )
                : _RequestGrid(requests: shown, mine: false),
          )
        else
          _Async(
            mine,
            retry: myBuyerRequestsProvider,
            (list) => list.isEmpty
                ? AppCard(
                    child: EmptyStateWidget(
                      compact: true,
                      icon: PhosphorIconsRegular.megaphone,
                      title: 'You haven\'t asked for anything',
                      message:
                          'Post what you want to buy and sellers can send you offers.',
                      actionLabel: 'Post a request',
                      onAction: () => showBuyerRequestSheet(context),
                    ),
                  )
                : _RequestGrid(requests: list, mine: true),
          ),
      ],
    );
  }
}

class _RequestGrid extends StatelessWidget {
  const _RequestGrid({required this.requests, required this.mine});

  final List<BuyerRequest> requests;
  final bool mine;

  @override
  Widget build(BuildContext context) => ResponsiveGrid(
    minItemWidth: 320,
    maxColumns: 2,
    spacing: 12,
    children: [
      for (final (i, r) in requests.indexed)
        EntranceFade(
          index: i,
          child: _RequestCard(r: r, mine: mine),
        ),
    ],
  );
}

class _RequestCard extends ConsumerWidget {
  const _RequestCard({required this.r, required this.mine});

  final BuyerRequest r;
  final bool mine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offers = mine
        ? ref.watch(offersOnProvider((OfferTarget.request, r.id))).value
        : null;
    final myOffer = mine
        ? null
        : ref.watch(myOfferProvider((OfferTarget.request, r.id))).value;
    final closed = !r.open || r.expired;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipOval(
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: CropImage(crop: r.crop, decodeWidth: 44),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mine ? r.crop.name : r.buyer,
                      style: AppTypography.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      [
                        if (!mine) 'Wants ${r.crop.name}',
                        if (r.location.isNotEmpty) r.location,
                      ].join(' · '),
                      style: AppTypography.caption,
                    ),
                  ],
                ),
              ),
              StatusChip(
                label: closed
                    ? 'Closed'
                    : r.daysLeft == 0
                    ? 'Due today'
                    : '${r.daysLeft}d left',
                tone: closed
                    ? ChipTone.neutral
                    : r.daysLeft <= 3
                    ? ChipTone.warning
                    : ChipTone.neutral,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: MiniStat(
                  label: 'Quantity',
                  value: '${Fmt.grouped(r.quantity)} × ${r.unit}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: MiniStat(
                  label: 'Target / ${r.unit}',
                  value: r.targetPrice > 0 ? Fmt.rs(r.targetPrice) : 'Open',
                  background: AppColors.mint,
                ),
              ),
              if (mine) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: MiniStat(
                    label: 'Offers',
                    value: offers == null ? '…' : '${offers.length}',
                  ),
                ),
              ],
            ],
          ),
          if (r.notes != null) ...[
            const SizedBox(height: 10),
            Text(r.notes!, style: AppTypography.caption),
          ],
          const SizedBox(height: 14),
          if (mine)
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: closed ? 'Delete' : 'Close',
                    size: AppButtonSize.medium,
                    variant: AppButtonVariant.secondary,
                    onPressed: () => marketWrite(
                      ref,
                      (repo) => closed
                          ? repo.deleteRequest(r.id)
                          : repo.closeRequest(r.id),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    label: 'See offers',
                    icon: PhosphorIconsBold.handCoins,
                    size: AppButtonSize.medium,
                    variant: AppButtonVariant.tonal,
                    onPressed: () => showAppBottomSheet<void>(
                      context: context,
                      title: 'Offers',
                      subtitle:
                          '${r.crop.name} · ${Fmt.grouped(r.quantity)} × ${r.unit}',
                      builder: (_) => _OffersSection(
                        target: OfferTarget.request,
                        parentId: r.id,
                        unit: r.unit,
                      ),
                    ),
                  ),
                ),
              ],
            )
          else ...[
            if (r.contactPhone != null) ...[
              AppButton(
                label: 'Copy ${r.contactPhone}',
                icon: PhosphorIconsBold.phone,
                size: AppButtonSize.medium,
                variant: AppButtonVariant.secondary,
                onPressed: () => _copyPhone(context, r.contactPhone!),
              ),
              const SizedBox(height: 8),
            ],
            AppButton(
              label: myOffer == null
                  ? 'Send offer'
                  : 'Change offer (${Fmt.rs(myOffer.price)})',
              icon: PhosphorIconsBold.paperPlaneTilt,
              size: AppButtonSize.medium,
              variant: AppButtonVariant.tonal,
              onPressed: () => showOfferSheet(
                context,
                target: OfferTarget.request,
                parentId: r.id,
                title: '${r.buyer} · ${r.crop.name}',
                unit: r.unit,
                price: myOffer?.price ?? r.targetPrice,
                quantity: myOffer?.quantity ?? r.quantity,
                selling: true,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Posts what this user wants to buy.
Future<void> showBuyerRequestSheet(BuildContext context) =>
    showAppBottomSheet<void>(
      context: context,
      title: 'Post a buyer request',
      subtitle: 'Sellers on GrowLedger can send you offers.',
      builder: (sheet) => _RequestForm(
        onDone: (message) {
          Navigator.pop(sheet);
          showToast(context, message, icon: PhosphorIconsFill.megaphone);
        },
      ),
    );

class _RequestForm extends ConsumerStatefulWidget {
  const _RequestForm({required this.onDone});

  final ValueChanged<String> onDone;

  @override
  ConsumerState<_RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends ConsumerState<_RequestForm> {
  final _id = newDocId();
  final _qty = TextEditingController();
  final _price = TextEditingController();
  final _notes = TextEditingController();
  CropType _crop = Catalog.wheat;
  String _unit = MarketCatalog.priceUnits.first;
  DateTime _needBy = Clock.today.add(const Duration(days: 14));
  late bool _sharePhone = ref.read(currentProfileProvider).phone.isNotEmpty;
  bool _submitted = false;
  bool _saving = false;

  @override
  void dispose() {
    _qty.dispose();
    _price.dispose();
    _notes.dispose();
    super.dispose();
  }

  String? get _qtyError =>
      (double.tryParse(_qty.text) ?? 0) <= 0 ? 'How much do you need?' : null;

  Future<void> _save() async {
    setState(() => _submitted = true);
    if (_qtyError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    final profile = ref.read(currentProfileProvider);
    final uid = ref.read(signedInUidProvider);
    if (uid == null) return;
    setState(() => _saving = true);
    final outcome = await marketWrite(
      ref,
      (r) => r.createRequest(
        BuyerRequest(
          id: _id,
          buyerId: uid,
          buyer: profile.fullName,
          crop: _crop,
          quantity: double.parse(_qty.text),
          unit: _unit,
          targetPrice: int.tryParse(_price.text) ?? 0,
          location: _myLocation(profile),
          needBy: _needBy,
          postedAt: Clock.now(),
          contactPhone: _sharePhone ? profile.phone : null,
          notes: _notes.text,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (outcome == null) return;
    widget.onDone(
      outcome == WriteOutcome.queuedOffline
          ? 'Saved. It will be posted when you\'re back online.'
          : 'Your request is live.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final phone = ref.watch(currentProfileProvider.select((p) => p.phone));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SelectField(
          label: 'Crop',
          value: _crop.name,
          options: [for (final c in Catalog.allCrops) c.name],
          onChanged: (v) => setState(
            () => _crop = Catalog.allCrops.firstWhere((c) => c.name == v),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: CustomTextField(
                label: 'Quantity',
                controller: _qty,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                errorText: _submitted ? _qtyError : null,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SelectField(
                label: 'Unit',
                value: _unit,
                options: MarketCatalog.priceUnits,
                onChanged: (v) => setState(() => _unit = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        CustomTextField(
          label: 'Target price per $_unit (optional)',
          controller: _price,
          prefixText: 'Rs ',
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        const SizedBox(height: 12),
        DateField(
          label: 'Needed by',
          value: _needBy,
          firstDate: Clock.today,
          lastDate: Clock.today.add(const Duration(days: 365)),
          onChanged: (d) => setState(() => _needBy = d),
        ),
        const SizedBox(height: 12),
        CustomTextField(
          label: 'Notes (optional)',
          hint: 'Quality, delivery, payment…',
          controller: _notes,
          maxLines: 2,
          textCapitalization: TextCapitalization.sentences,
        ),
        if (phone.isNotEmpty)
          SettingsTile(
            icon: PhosphorIconsRegular.phone,
            title: 'Show my number',
            subtitle: phone,
            showChevron: false,
            trailing: Switch(
              value: _sharePhone,
              onChanged: (v) => setState(() => _sharePhone = v),
            ),
          ),
        const SizedBox(height: 18),
        PrimaryButton(
          label: 'Post request',
          icon: PhosphorIconsBold.megaphone,
          loading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// My listings
// -----------------------------------------------------------------------------
class MyListingsScreen extends ConsumerStatefulWidget {
  const MyListingsScreen({super.key});

  @override
  ConsumerState<MyListingsScreen> createState() => _MyListingsState();
}

class _MyListingsState extends ConsumerState<MyListingsScreen> {
  int _tab = 0;

  Future<void> _set(Product p, ListingStatus s, String done) async {
    final outcome = await marketWrite(ref, (r) => r.setListingStatus(p.id, s));
    if (outcome != null && mounted) showToast(context, done);
  }

  Future<void> _delete(Product p) async {
    final outcome = await marketWrite(ref, (r) => r.deleteListing(p.id));
    if (outcome != null && mounted) showToast(context, 'Listing deleted.');
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(myListingsProvider);
    final mine = value.value ?? const <Product>[];
    final counts = [
      for (final s in ListingStatus.values)
        mine.where((p) => p.status == s).length,
    ];
    final shown = mine
        .where((p) => p.status == ListingStatus.values[_tab])
        .toList();
    return PremiumPage(
      eyebrow: 'Marketplace',
      title: 'My listings',
      subtitle: value.hasValue
          ? '${mine.length} ${mine.length == 1 ? 'listing' : 'listings'}'
          : 'Loading…',
      actions: [
        HeaderAction(
          icon: PhosphorIconsBold.plus,
          tooltip: 'Create listing',
          onPressed: () => context.open(Routes.newListing),
        ),
      ],
      header: SegmentedTabs(
        labels: [for (final s in ListingStatus.values) s.label],
        counts: counts,
        index: _tab,
        onChanged: (i) => setState(() => _tab = i),
      ),
      children: [
        _Async(
          value,
          retry: myListingsProvider,
          (_) => shown.isEmpty
              ? AppCard(
                  child: EmptyStateWidget(
                    compact: true,
                    icon: PhosphorIconsRegular.storefront,
                    title:
                        'No ${ListingStatus.values[_tab].label.toLowerCase()} listings',
                    message: 'Sell a crop, input or machine rental in minutes.',
                    actionLabel: 'Create listing',
                    onAction: () => context.open(Routes.newListing),
                  ),
                )
              : Column(
                  children: [
                    for (final (i, p) in shown.indexed) ...[
                      EntranceFade(
                        key: ValueKey('${p.id}-$_tab'),
                        index: i,
                        child: _MyListingCard(
                          p: p,
                          onPause: () => _set(
                            p,
                            ListingStatus.draft,
                            'Listing paused and moved to drafts.',
                          ),
                          onPublish: () =>
                              _set(p, ListingStatus.active, 'Listing is live.'),
                          onSold: () => _set(
                            p,
                            ListingStatus.sold,
                            'Marked as sold. Congratulations!',
                          ),
                          onDelete: () => _delete(p),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _MyListingCard extends StatelessWidget {
  const _MyListingCard({
    required this.p,
    required this.onPause,
    required this.onPublish,
    required this.onSold,
    required this.onDelete,
  });

  final Product p;
  final VoidCallback onPause;
  final VoidCallback onPublish;
  final VoidCallback onSold;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final draft = p.status == ListingStatus.draft;
    return AppCard(
      onTap: () => context.open(Routes.product(p.id)),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 72,
                height: 72,
                child: AppImage(
                  p.image,
                  borderRadius: AppRadius.brMd,
                  decodeWidth: 72,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.subtitle,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${Fmt.rs(p.price)} / ${p.unit} · ${Fmt.grouped(p.quantity)} available',
                      style: AppTypography.caption,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Posted ${_posted(p.postedDaysAgo).toLowerCase()}',
                      style: AppTypography.micro,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: draft || p.status == ListingStatus.sold
                      ? 'Delete'
                      : 'Pause',
                  size: AppButtonSize.small,
                  variant: AppButtonVariant.secondary,
                  onPressed: draft || p.status == ListingStatus.sold
                      ? onDelete
                      : onPause,
                ),
              ),
              if (p.status != ListingStatus.sold) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    label: draft ? 'Publish' : 'Mark sold',
                    size: AppButtonSize.small,
                    icon: draft
                        ? PhosphorIconsBold.rocketLaunch
                        : PhosphorIconsBold.check,
                    onPressed: draft ? onPublish : onSold,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Create listing
// -----------------------------------------------------------------------------
class ListingFormScreen extends ConsumerStatefulWidget {
  const ListingFormScreen({super.key});

  @override
  ConsumerState<ListingFormScreen> createState() => _ListingFormState();
}

class _ListingFormState extends ConsumerState<ListingFormScreen> {
  // Kept for the whole form, so saving twice can't post two listings.
  final _id = newDocId();
  final _title = TextEditingController();
  final _price = TextEditingController();
  final _qty = TextEditingController();
  final _desc = TextEditingController();
  late final _location = TextEditingController(
    text: _myLocation(ref.read(currentProfileProvider)),
  );
  String _cat = MarketCatalog.categories.first.id;
  String _unit = MarketCatalog.listingUnits.first;
  String _grade = MarketCatalog.grades.first;
  String _image = MarketCatalog.photos.first;
  bool _negotiable = true;
  late bool _sharePhone = ref.read(currentProfileProvider).phone.isNotEmpty;
  bool _submitted = false;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _price.dispose();
    _qty.dispose();
    _desc.dispose();
    _location.dispose();
    super.dispose();
  }

  String? get _titleError =>
      _title.text.trim().length < 5 ? 'Describe what you\'re selling' : null;
  String? get _priceError =>
      (int.tryParse(_price.text) ?? 0) <= 0 ? 'Set a price' : null;
  String? get _qtyError =>
      (double.tryParse(_qty.text) ?? 0) <= 0 ? 'How much is available?' : null;

  Future<void> _publish({bool draft = false}) async {
    setState(() => _submitted = true);
    if (_titleError != null || _priceError != null || _qtyError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    final profile = ref.read(currentProfileProvider);
    final uid = ref.read(signedInUidProvider);
    if (uid == null) return;
    setState(() => _saving = true);
    final outcome = await marketWrite(
      ref,
      (r) => r.createListing(
        Product(
          id: _id,
          title: _title.text.trim(),
          categoryId: _cat,
          price: int.parse(_price.text),
          unit: _unit,
          quantity: double.parse(_qty.text),
          sellerId: uid,
          sellerName: profile.fullName,
          location: _location.text.trim(),
          contactPhone: _sharePhone ? profile.phone : null,
          image: _image,
          description: _desc.text.trim(),
          postedAt: Clock.now(),
          grade: _grade,
          negotiable: _negotiable,
          status: draft ? ListingStatus.draft : ListingStatus.active,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (outcome == null) return;
    final messenger = ScaffoldMessenger.of(context);
    context.closeOr(Routes.myListings);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          outcome == WriteOutcome.queuedOffline
              ? 'Saved. It will go live when you\'re back online.'
              : draft
              ? 'Saved as draft.'
              : 'Your listing is live on the marketplace.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final phone = ref.watch(currentProfileProvider.select((p) => p.phone));
    return FormPage(
      eyebrow: 'Marketplace',
      title: 'Create a listing',
      subtitle: 'Every farmer on GrowLedger can see it straight away.',
      submitLabel: 'Publish listing',
      submitIcon: PhosphorIconsBold.rocketLaunch,
      loading: _saving,
      onSubmit: _publish,
      secondary: SquareIconButton(
        icon: PhosphorIconsRegular.floppyDisk,
        tooltip: 'Save draft',
        onPressed: _saving ? null : () => _publish(draft: true),
      ),
      children: [
        FormSection(
          title: 'Photo',
          children: [
            SizedBox(
              height: 86,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: MarketCatalog.photos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final photo = MarketCatalog.photos[i];
                  return Pressable(
                    onTap: () => setState(() => _image = photo),
                    scale: 0.94,
                    semanticLabel: 'Photo ${i + 1}',
                    child: AnimatedContainer(
                      duration: AppMotion.fast,
                      width: 86,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        borderRadius: AppRadius.brMd,
                        border: Border.all(
                          color: _image == photo
                              ? AppColors.primary
                              : Colors.transparent,
                          width: 2.4,
                        ),
                      ),
                      child: AppImage(
                        photo,
                        borderRadius: AppRadius.brSm,
                        decodeWidth: 86,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        FormSection(
          title: 'What you\'re selling',
          children: [
            CustomTextField(
              label: 'Title',
              hint: 'e.g. Wheat Akbar-2019, cleaned',
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              errorText: _submitted ? _titleError : null,
              onChanged: (_) => setState(() {}),
            ),
            const FieldLabel('Category'),
            ChoiceWrap<String>(
              options: [for (final c in MarketCatalog.categories) c.id],
              selected: _cat,
              labelOf: (id) => categoryById(id)!.name,
              iconOf: (id) => categoryById(id)!.icon,
              onSelected: (id) => setState(() => _cat = id),
            ),
            const SizedBox(height: 4),
            const FieldLabel('Quality'),
            ChoiceWrap<String>(
              options: MarketCatalog.grades,
              selected: _grade,
              labelOf: (s) => s,
              onSelected: (s) => setState(() => _grade = s),
            ),
          ],
        ),
        FormSection(
          title: 'Price & quantity',
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: CustomTextField(
                    label: 'Price',
                    controller: _price,
                    prefixText: 'Rs ',
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    errorText: _submitted ? _priceError : null,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SelectField(
                    label: 'Per',
                    value: _unit,
                    options: MarketCatalog.listingUnits,
                    onChanged: (v) => setState(() => _unit = v),
                  ),
                ),
              ],
            ),
            CustomTextField(
              label: 'Quantity available',
              controller: _qty,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              errorText: _submitted ? _qtyError : null,
              onChanged: (_) => setState(() {}),
            ),
            SettingsTile(
              icon: PhosphorIconsRegular.handshake,
              title: 'Open to offers',
              subtitle: 'Buyers can suggest a price',
              showChevron: false,
              trailing: Switch(
                value: _negotiable,
                onChanged: (v) => setState(() => _negotiable = v),
              ),
            ),
          ],
        ),
        FormSection(
          title: 'Where and how to reach you',
          children: [
            CustomTextField(
              label: 'Location',
              hint: 'Town or district',
              controller: _location,
              textCapitalization: TextCapitalization.words,
            ),
            if (phone.isNotEmpty)
              SettingsTile(
                icon: PhosphorIconsRegular.phone,
                title: 'Show my number',
                subtitle: phone,
                showChevron: false,
                trailing: Switch(
                  value: _sharePhone,
                  onChanged: (v) => setState(() => _sharePhone = v),
                ),
              ),
          ],
        ),
        FormSection(
          title: 'Details (optional)',
          children: [
            CustomTextField(
              label: 'Description',
              hint: 'Moisture, packing, delivery…',
              controller: _desc,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
            ),
          ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Categories
// -----------------------------------------------------------------------------
class MarketCategoriesScreen extends ConsumerWidget {
  const MarketCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(signedInUidProvider);
    final products = (ref.watch(marketListingsProvider).value ?? const [])
        .where((p) => p.sellerId != uid);
    return PremiumPage(
      eyebrow: 'Marketplace',
      title: 'Categories',
      subtitle: 'Browse everything on the marketplace',
      children: [
        ResponsiveGrid(
          minItemWidth: 150,
          minColumns: 2,
          maxColumns: 4,
          children: [
            for (final (i, c) in MarketCatalog.categories.indexed)
              EntranceFade(
                index: i,
                child: ModuleTile(
                  icon: c.icon,
                  title: c.name,
                  subtitle:
                      '${products.where((p) => p.categoryId == c.id).length} listings · ${c.description}',
                  onTap: () => context.open(Routes.products(category: c.id)),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
