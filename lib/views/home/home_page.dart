import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_network_image.dart';

import '../../controllers/cart_controller.dart';
import '../../controllers/product_controller.dart';
import '../../controllers/wishlist_controller.dart';
import '../../core/app_helpers.dart';
import '../../core/app_routes.dart';
import '../../core/app_theme.dart';
import '../../models/product.dart';
import 'all_products_page.dart';
import 'home_nav_bar.dart';
import 'search_results_page.dart';
import 'voucher_announcement_board.dart';

// BANNER DATA

class _BannerData {
  final String title;
  final String subtitle;
  final String cta;
  final String imageUrl;

  const _BannerData({
    required this.title,
    required this.subtitle,
    required this.cta,
    required this.imageUrl,
  });
}

const List<_BannerData> _banners = [
  _BannerData(
    title: 'Step Into\nYour Style',
    subtitle: 'Koleksi sepatu terbaru untuk langkah yang lebih percaya diri.',
    cta: 'Belanja sekarang',
    imageUrl: 'https://images.unsplash.com/photo-1512374382149-233c42b6a83b?auto=format&fit=crop&w=1600&q=90',
  ),
  _BannerData(
    title: 'Fresh Kicks,\nFresh Start',
    subtitle: 'Temukan sneakers pilihan dengan harga spesial minggu ini.',
    cta: 'Lihat koleksi',
    imageUrl: 'https://images.unsplash.com/photo-1551107696-a4b0c5a0d9a2?auto=format&fit=crop&w=1600&q=90',
  ),
  _BannerData(
    title: 'Move\nWithout Limits',
    subtitle: 'Performa ringan, nyaman dipakai sepanjang hari.',
    cta: 'Jelajahi sepatu',
    imageUrl: 'https://images.unsplash.com/photo-1460353581641-37baddab0fa2?auto=format&fit=crop&w=1600&q=90',
  ),
];

// HOME PAGE

class HomePage extends StatefulWidget {
  final String name;
  final String email;

  const HomePage({super.key, required this.name, required this.email});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String _selectedCategory = 'Semua';
  bool _searchOpen = false;

  final ScrollController _scrollController = ScrollController();

  Set<String> get _wishlistNames => WishlistController.instance.products
      .map((product) => product.name)
      .toSet();

  int get _cartTotalItems => CartController.instance.totalItems;

  List<Product> get _filteredProducts {
    if (_selectedCategory == 'Semua') {
      return ProductController.products;
    }

    return ProductController.products
        .where((product) => product.category == _selectedCategory)
        .toList();
  }

  // HOME NAVIGATION

  void _scrollHomeTop() {
    setState(() {
      _selectedCategory = 'Semua';
    });

    if (!_scrollController.hasClients) return;

    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOut,
    );
  }

  void _selectCategory(String category) {
    setState(() {
      _selectedCategory = category;
    });
  }

  // OPEN ALL PRODUCTS

  Future<void> _openAllProducts(AllProductsMode mode) async {
    await Navigator.of(context).pushNamed<void>(AppRoutes.allProducts(mode));

    if (mounted) {
      setState(() {});
    }
  }

  // OPEN CONTACT

  Future<void> _openContactPage() async {
    await Navigator.of(context).pushNamed<void>(AppRoutes.contact);
  }

  // OPEN SERVICES

  Future<void> _openServicesPage() async {
    await Navigator.of(context).pushNamed<void>(AppRoutes.services);
  }

  // OPEN ABOUT

  Future<void> _openAboutPage() async {
    await Navigator.of(context).pushNamed<void>(AppRoutes.about);
  }

  // OPEN PROFILE

  Future<void> _openProfilePage() async {
    await Navigator.of(context).pushNamed<void>(AppRoutes.profile);
    if (mounted) {
      setState(() {});
    }
  }

  // OPEN CHAT HUB (BOT, ADMIN & USER)

  Future<void> _openChatPage() async {
    await Navigator.of(context).pushNamed<void>(AppRoutes.chat);
  }

  // WISHLIST

  void _toggleWishlist(Product product) {
    final controller = WishlistController.instance;
    final wasFavorite = controller.contains(product);

    controller.toggle(product);

    if (mounted) {
      setState(() {});
    }

    _showSnackBar(
      wasFavorite
          ? '${product.name} dihapus dari wishlist.'
          : '${product.name} ditambahkan ke wishlist.',
    );
  }

  void _toggleSearch() {
    setState(() => _searchOpen = !_searchOpen);
  }

  Future<void> _openSearchResults(String query) async {
    setState(() => _searchOpen = false);

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => SearchResultsPage(query: query)),
    );

    if (mounted) setState(() {});
  }

  Future<void> _openWishlistPage() async {
    await Navigator.of(context).pushNamed<void>(AppRoutes.wishlist);

    if (mounted) {
      setState(() {});
    }
  }

  // CART

  Future<void> _openCartPage() async {
    await Navigator.of(context).pushNamed<void>(AppRoutes.cart);

    if (mounted) {
      setState(() {});
    }
  }

  // PRODUCT DETAIL

  Future<void> _openProductDetail(Product product) async {
    await Navigator.of(context).pushNamed<void>(AppRoutes.product(product));

    if (mounted) {
      setState(() {});
    }
  }

  // SNACKBAR

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1000),
        ),
      );
  }

  // SCROLL TO PRODUCTS

  void _scrollToProducts() {
    if (!_scrollController.hasClients) return;

    final target = mathMin(520, _scrollController.position.maxScrollExtent);

    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // BUILD HOME

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: context.sand,
      drawer: isMobile
          ? HomeMobileDrawer(
              name: widget.name,
              email: widget.email,
              wishlistCount: WishlistController.instance.count,
              cartCount: _cartTotalItems,
              onHomeTap: _scrollHomeTop,
              onContactTap: _openContactPage,
              onServicesTap: _openServicesPage,
              onAboutTap: _openAboutPage,
              onChatTap: _openChatPage,
              onWishlistTap: _openWishlistPage,
              onCartTap: _openCartPage,
            )
          : null,
      bottomNavigationBar: isMobile
          ? HomeMobileBottomNav(
              wishlistCount: WishlistController.instance.count,
              cartCount: _cartTotalItems,
              onHomeTap: _scrollHomeTop,
              onServicesTap: _openServicesPage,
              onWishlistTap: _openWishlistPage,
              onCartTap: _openCartPage,
              onProfileTap: _openProfilePage,
            )
          : null,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openChatPage,
        backgroundColor: context.forest,
        foregroundColor: colorScheme.onPrimary,
        icon: const Icon(Icons.forum_rounded, size: 20),
        label: const Text(
          'Chat SOLEA',
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.2),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            HomeNavBar(
              name: widget.name,
              email: widget.email,
              wishlistCount: WishlistController.instance.count,
              cartCount: _cartTotalItems,
              searchOpen: _searchOpen,
              onWishlistTap: _openWishlistPage,
              onCartTap: _openCartPage,
              onHomeTap: _scrollHomeTop,
              onContactTap: _openContactPage,
              onServicesTap: _openServicesPage,
              onAboutTap: _openAboutPage,
              onSearchTap: _toggleSearch,
              onSearchSubmit: _openSearchResults,
              onChatTap: _openChatPage,
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final maxWidth = constraints.maxWidth > 1200
                      ? 1180.0
                      : 1000.0;

                  final horizontalPadding = constraints.maxWidth < 600
                      ? 16.0
                      : 24.0;

                  return SingleChildScrollView(
                    controller: _scrollController,
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      16,
                      horizontalPadding,
                      32,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxWidth),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // HERO BANNER
                            _HeroCarousel(onAction: _scrollToProducts),

                            // PAPAN PENGUMUMAN / KOTAK VOUCHER DISKON
                            VoucherAnnouncementBoard(
                              onCodeCopied: (code) {
                                _showSnackBar(
                                  'Kode $code disalin. Gunakan saat checkout!',
                                );
                              },
                            ),

                            const SizedBox(height: 24),

                            // CATEGORY SECTION
                            _SectionHeader(
                              title: 'Kategori',
                              action: 'Lihat semua',
                              onAction: () {
                                _openAllProducts(AllProductsMode.categories);
                              },
                            ),

                            const SizedBox(height: 12),

                            _CategoryList(
                              selectedCategory: _selectedCategory,
                              onSelected: _selectCategory,
                            ),

                            const SizedBox(height: 28),

                            // FEATURED PRODUCTS
                            _SectionHeader(
                              title: _selectedCategory == 'Semua'
                                  ? 'Sepatu Pilihan'
                                  : _selectedCategory,
                              action: 'Lihat semua',
                              onAction: () {
                                _openAllProducts(AllProductsMode.featured);
                              },
                            ),

                            const SizedBox(height: 12),

                            ProductList(
                              products: _filteredProducts,
                              wishlist: _wishlistNames,
                              onWishlistTap: _toggleWishlist,
                              onProductTap: _openProductDetail,
                            ),

                            const SizedBox(height: 28),

                            // POPULAR PRODUCTS
                            _SectionHeader(
                              title: 'Popular Sekarang',
                              action: 'Lihat semua',
                              onAction: () {
                                _openAllProducts(AllProductsMode.popular);
                              },
                            ),

                            const SizedBox(height: 12),

                            ProductList(
                              products: ProductController.products,
                              wishlist: _wishlistNames,
                              onWishlistTap: _toggleWishlist,
                              onProductTap: _openProductDetail,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// HERO CAROUSEL

class _HeroCarousel extends StatefulWidget {
  final VoidCallback onAction;

  const _HeroCarousel({required this.onAction});

  @override
  State<_HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<_HeroCarousel> {
  late final PageController _pageController;

  Timer? _timer;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();

    _pageController = PageController();

    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_pageController.hasClients) return;

      final nextPage = (_currentIndex + 1) % _banners.length;

      _pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    // Tinggi adaptif di mobile & tablet agar aman pada 360 dp dan textScaler 1.6x,
    // sedangkan desktop tetap menggunakan proporsi lebar 2.25.
    final double bannerHeight;
    if (width < 600) {
      bannerHeight = math.max(224.0, 196.0 * textScale.clamp(1.0, 1.65));
    } else if (width < 960) {
      bannerHeight = math.max(256.0, 224.0 * textScale.clamp(1.0, 1.5));
    } else {
      bannerHeight = math.max(320.0, math.min(1180.0, width - 48) / 2.25);
    }

    return Column(
      children: [
        SizedBox(
          height: bannerHeight,
          width: double.infinity,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: PageView.builder(
              controller: _pageController,
              itemCount: _banners.length,
              onPageChanged: (index) {
                setState(() {
                  _currentIndex = index;
                });
              },
              itemBuilder: (context, index) {
                return _HeroBanner(
                  data: _banners[index],
                  onAction: widget.onAction,
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_banners.length, (index) {
            final active = index == _currentIndex;

            return AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: active ? 22 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: active ? context.forest : context.line,
                borderRadius: BorderRadius.circular(20),
              ),
            );
          }),
        ),
      ],
    );
  }
}

// HERO BANNER

class _HeroBanner extends StatelessWidget {
  final _BannerData data;
  final VoidCallback onAction;

  const _HeroBanner({required this.data, required this.onAction});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isSmall = width < 600;

    return Stack(
      fit: StackFit.expand,
      children: [
        AppNetworkImage(
          imageUrl: data.imageUrl,
          dark: true,
          errorBuilder: (_) => Container(color: context.forestDeep),
        ),

        // Gradient scrim gelap dari kiri di belakang teks agar kontras teks putih terjaga (WCAG AAA)
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                AppColors.ink.withValues(alpha: 0.90),
                AppColors.ink.withValues(alpha: 0.70),
                AppColors.ink.withValues(alpha: 0.28),
                AppColors.ink.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 0.45, 0.75, 1.0],
            ),
          ),
        ),

        Padding(
          padding: EdgeInsets.all(isSmall ? 20 : 36),
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isSmall ? 280 : 430),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      data.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isSmall ? 23 : 40,
                        height: 1.06,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: Text(
                      data.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.90),
                        fontSize: isSmall ? 12.5 : 14.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: onAction,
                    style: ElevatedButton.styleFrom(
                      // Tombol di atas foto banner: tetap putih di kedua mode.
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.ink,
                      elevation: 0,
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      data.cta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// SECTION HEADER

class _SectionHeader extends StatelessWidget {
  final String title;
  final String action;
  final VoidCallback onAction;

  const _SectionHeader({
    required this.title,
    required this.action,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: context.ink,
            ),
          ),
        ),
        const SizedBox(width: 8),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            foregroundColor: context.forest,
          ),
          child: Text(action),
        ),
      ],
    );
  }
}

// CATEGORY LIST

class _CategoryList extends StatelessWidget {
  final String selectedCategory;
  final ValueChanged<String> onSelected;

  const _CategoryList({
    required this.selectedCategory,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final barHeight = math.max(48.0, 34.0 * textScale + 14.0);
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: barHeight,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        primary: false,
        physics: const BouncingScrollPhysics(),
        itemCount: ProductController.categories.length,
        itemBuilder: (context, index) {
          final category = ProductController.categories[index];
          final isActive = category == selectedCategory;

          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Center(
              child: ChoiceChip(
                selected: isActive,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) {
                  onSelected(category);
                },
                label: Text(category),
                selectedColor: context.forest,
                backgroundColor: colorScheme.surface,
                side: BorderSide(
                  color: isActive ? context.forest : context.line,
                ),
                labelStyle: TextStyle(
                  color: isActive ? colorScheme.onPrimary : context.muted,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// PRODUCT LIST

class ProductList extends StatelessWidget {
  final List<Product> products;
  final Set<String> wishlist;
  final ValueChanged<Product> onWishlistTap;
  final ValueChanged<Product> onProductTap;

  const ProductList({
    super.key,
    required this.products,
    required this.wishlist,
    required this.onWishlistTap,
    required this.onProductTap,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    final cardWidth = width < 600
        ? 176.0
        : width < 1024
        ? 208.0
        : 226.0;

    if (products.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 35),
        child: Center(
          child: Text(
            'Belum ada produk di kategori ini.',
            style: TextStyle(color: context.muted),
          ),
        ),
      );
    }

    // Rasio gambar 1.08 (hampir persegi, sedikit landscape) agar seluruh siluet sepatu
    // terlihat utuh dari ujung depan ke tumit tanpa terpotong kiri-kanan.
    final imageHeight = (cardWidth - 20.0) / 1.08;
    final textSectionHeight = 104.0 * textScale.clamp(1.0, 1.7);

    return SizedBox(
      height: imageHeight + textSectionHeight,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        primary: false,
        physics: const BouncingScrollPhysics(),
        itemCount: products.length,
        itemBuilder: (context, index) {
          final product = products[index];

          return Padding(
            padding: EdgeInsets.only(
              right: index == products.length - 1 ? 0 : 14,
            ),
            child: ProductCard(
              product: product,
              width: cardWidth,
              isFavorite: wishlist.contains(product.name),
              onFavoriteTap: () {
                onWishlistTap(product);
              },
              onTap: () {
                onProductTap(product);
              },
            ),
          );
        },
      ),
    );
  }
}

// PRODUCT CARD

class ProductCard extends StatelessWidget {
  final Product product;
  final double width;
  final bool isFavorite;
  final VoidCallback onFavoriteTap;
  final VoidCallback onTap;

  const ProductCard({
    super.key,
    required this.product,
    required this.width,
    required this.isFavorite,
    required this.onFavoriteTap,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final surfaceColor = Theme.of(context).colorScheme.surface;

    return SizedBox(
      width: width,
      child: Material(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 1.08,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Container(
                          color: context.sand,
                          child: AppNetworkImage(imageUrl: product.imageUrl),
                        ),
                        if (product.isOutOfStock)
                          Positioned(
                            top: 8,
                            left: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: context.danger,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Stok Habis',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: context.onDanger,
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          top: 2,
                          right: 2,
                          child: Semantics(
                            button: true,
                            label: isFavorite
                                ? 'Hapus ${product.name} dari wishlist'
                                : 'Tambah ${product.name} ke wishlist',
                            child: Tooltip(
                              message: isFavorite
                                  ? 'Hapus dari wishlist'
                                  : 'Tambah ke wishlist',
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: onFavoriteTap,
                                  child: SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: Center(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: surfaceColor.withValues(
                                            alpha: 0.94,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(7),
                                          child: Icon(
                                            isFavorite
                                                ? Icons.favorite_rounded
                                                : Icons.favorite_border_rounded,
                                            size: 18,
                                            color: isFavorite
                                                ? context.danger
                                                : context.ink,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  product.category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: context.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    color: context.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        formatRupiah(product.price),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: context.forestDeep,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.star_rounded,
                      size: 15,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      product.rating.toString(),
                      style: TextStyle(
                        fontSize: 12,
                        color: context.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// HELPER

double mathMin(double a, double b) {
  return a < b ? a : b;
}
