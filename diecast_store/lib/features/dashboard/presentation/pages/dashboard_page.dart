import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/routes/app_router.dart';
import '../../../../core/utils/price_formatter.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../cart/presentation/providers/cart_provider.dart';
import '../../data/models/product_model.dart';
import '../providers/product_provider.dart';

// Jumlah banner sesuai file di assets/ (1.png, 2.png, 3.png, 4.png)
const _kBannerCount = 4;
// Rasio asli gambar (1200 × 270 px)
const _kBannerRatio = 1200 / 270;

// ─── Dashboard page ───────────────────────────────────────────────────────────

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedCategory = 'All';
  int _navIndex = 0;

  static const _categories = [
    'All',
    'Hot Wheels',
    'Mini GT',
    'Premium',
    'Classic',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProductProvider>().fetchProducts();
      context.read<CartProvider>().fetchCart();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<ProductModel> _filteredProducts(List<ProductModel> products) {
    final query = _searchCtrl.text.toLowerCase();
    return products.where((p) {
      final matchCat = _selectedCategory == 'All' ||
          p.category.toLowerCase() == _selectedCategory.toLowerCase();
      final matchSearch = query.isEmpty ||
          p.name.toLowerCase().contains(query) ||
          p.category.toLowerCase().contains(query);
      return matchCat && matchSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final product = context.watch<ProductProvider>();
    final cart = context.watch<CartProvider>();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final filtered = _filteredProducts(product.products);
    final sw = MediaQuery.sizeOf(context).width;
    final crossAxisCount = sw >= 900 ? 4 : sw >= 640 ? 3 : 2;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.appBarTheme.backgroundColor ?? colorScheme.primary,
        elevation: theme.appBarTheme.elevation,
        scrolledUnderElevation: theme.appBarTheme.scrolledUnderElevation,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Diecast Store',
              style: TextStyle(
                color: theme.appBarTheme.foregroundColor ?? theme.iconTheme.color ?? colorScheme.onPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
            Text(
              'Halo, ${auth.firebaseUser?.displayName ?? 'Collector'}!',
              style: TextStyle(
                color: theme.appBarTheme.foregroundColor?.withOpacity(0.85) ?? theme.textTheme.bodySmall?.color?.withOpacity(0.85) ?? colorScheme.onPrimary.withOpacity(0.85),
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.dark_mode_outlined,
                color: theme.appBarTheme.foregroundColor ?? Colors.white,
                size: 22),
            tooltip: 'Mode Gelap',
            onPressed: () =>
                Navigator.pushNamed(context, AppRouter.settings),
          ),
          IconButton(
            icon: Icon(Icons.receipt_long_outlined,
                color: theme.appBarTheme.foregroundColor ?? theme.iconTheme.color ?? colorScheme.onPrimary, size: 22),
            onPressed: () =>
                Navigator.pushNamed(context, AppRouter.myOrders),
          ),
          _AppBarCartButton(count: cart.itemCount),
          IconButton(
            icon: Icon(Icons.logout_rounded,
                color: theme.appBarTheme.foregroundColor ?? theme.iconTheme.color ?? colorScheme.onPrimary, size: 22),
            onPressed: () async {
              final navigator = Navigator.of(context);
              await auth.logout();
              if (!mounted) return;
              navigator.pushReplacementNamed(AppRouter.login);
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        color: colorScheme.primary,
        onRefresh: () => context.read<ProductProvider>().fetchProducts(),
        child: CustomScrollView(
          slivers: [
            // ── Search bar (menyatu dengan AppBar gelap) ──
            SliverToBoxAdapter(
              child: Container(
                color: theme.appBarTheme.backgroundColor ?? colorScheme.primary,
                padding:
                    const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: Container(
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: theme.shadowColor.withAlpha(20),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _searchCtrl,
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                      hintText:
                          'Cari diecast, kategori, atau merek',
                      hintStyle: TextStyle(
                          color: theme.hintColor,
                          fontSize: 14),
                      prefixIcon: Icon(Icons.search_rounded,
                          color: theme.hintColor,
                          size: 22),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding:
                          const EdgeInsets.symmetric(
                              vertical: 14),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ),
            ),

            // ── Banner carousel ──
            const SliverToBoxAdapter(child: _BannerCarousel()),

            // ── Category chips ──
            SliverToBoxAdapter(
              child: Container(
                color: theme.colorScheme.surface,
                padding:
                    const EdgeInsets.symmetric(vertical: 12),
                child: SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16),
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: 8),
                    itemCount: _categories.length,
                    itemBuilder: (context, i) => _CategoryChip(
                      label: _categories[i],
                      selected:
                          _selectedCategory == _categories[i],
                      onTap: () => setState(
                          () => _selectedCategory =
                              _categories[i]),
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Container(
                  height: 1, color: theme.dividerColor),
            ),

            // ── Section title ──
            SliverToBoxAdapter(
              child: Padding(
                padding:
                    const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    Text(
                      'Semua Produk',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: theme.textTheme.bodyLarge?.color,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Divider(
                            color: theme.dividerColor,
                            thickness: 1)),
                  ],
                ),
              ),
            ),

            // ── Product grid / states ──
            if (product.status == ProductStatus.loading ||
                product.status == ProductStatus.initial)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: CircularProgressIndicator(
                      color: theme.colorScheme.primary),
                ),
              )
            else if (product.status == ProductStatus.error)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _ErrorView(
                  message: product.error ?? 'Terjadi kesalahan',
                  onRetry: product.fetchProducts,
                ),
              )
            else if (filtered.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyProductView(),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                    16, 0, 16, 24),
                sliver: SliverGrid.builder(
                  gridDelegate:
                      SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    childAspectRatio: 0.76,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) => _ProductCard(
                    product: filtered[index],
                    onTap: () => _showProductDetail(
                        context, filtered[index]),
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
        backgroundColor: theme.colorScheme.surface,
        indicatorColor: colorScheme.secondaryContainer,
        onDestinationSelected: (index) {
          if (index == 1) {
            Navigator.pushNamed(context, AppRouter.cart);
          } else if (index == 2) {
            Navigator.pushNamed(context, AppRouter.myOrders);
          } else {
            setState(() => _navIndex = 0);
          }
        },
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.home_outlined,
                color: theme.iconTheme.color),
            selectedIcon: Icon(Icons.home_rounded,
                color: colorScheme.primary),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: cart.itemCount > 0,
              label: Text('${cart.itemCount}'),
              child: const Icon(Icons.shopping_bag_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: cart.itemCount > 0,
              label: Text('${cart.itemCount}'),
              child: Icon(Icons.shopping_bag_rounded,
                  color: colorScheme.primary),
            ),
            label: 'Keranjang',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined,
                color: theme.iconTheme.color),
            selectedIcon: Icon(Icons.receipt_long_rounded,
                color: colorScheme.primary),
            label: 'Pesanan',
          ),
        ],
      ),
    );
  }

  void _showProductDetail(
      BuildContext context, ProductModel product) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ProductDetailSheet(product: product),
    );
  }
}

// ─── AppBar cart button ───────────────────────────────────────────────────────

class _AppBarCartButton extends StatelessWidget {
  final int count;
  const _AppBarCartButton({required this.count});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IconButton(
      onPressed: () =>
          Navigator.pushNamed(context, AppRouter.cart),
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(Icons.shopping_bag_outlined,
              color: theme.appBarTheme.foregroundColor ?? theme.iconTheme.color ?? theme.colorScheme.onPrimary, size: 22),
          if (count > 0)
            Positioned(
              right: -5,
              top: -5,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.onPrimary,
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: theme.colorScheme.primary, width: 1),
                ),
                constraints: const BoxConstraints(
                    minWidth: 16, minHeight: 16),
                child: Text(
                  '$count',
                  style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    height: 1,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─── Banner carousel ──────────────────────────────────────────────────────────

class _BannerCarousel extends StatefulWidget {
  const _BannerCarousel();

  @override
  State<_BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<_BannerCarousel> {
  late final PageController _pageCtrl;
  int _currentPage = 0;
  Timer? _timer;

  static const _initialPage = _kBannerCount * 500;

  @override
  void initState() {
    super.initState();
    _pageCtrl = PageController(initialPage: _initialPage);
    _currentPage = _initialPage % _kBannerCount;
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || !_pageCtrl.hasClients) return;
      _pageCtrl.nextPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dotIndex = _currentPage % _kBannerCount;
    return Container(
      color: theme.colorScheme.surface,
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: Column(
        children: [
          // Pakai AspectRatio sesuai dimensi gambar (1200x270)
          AspectRatio(
            aspectRatio: _kBannerRatio,
            child: PageView.builder(
              controller: _pageCtrl,
              itemCount: _kBannerCount * 1000,
              onPageChanged: (i) =>
                  setState(() => _currentPage = i),
              itemBuilder: (context, index) => _BannerCard(
                imageIndex: index % _kBannerCount + 1,
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Dot indicator
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              _kBannerCount,
              (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                margin: const EdgeInsets.symmetric(
                    horizontal: 3),
                width: dotIndex == i ? 22 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: dotIndex == i
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurface.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

// ─── Banner card ──────────────────────────────────────────────────────────────

class _BannerCard extends StatelessWidget {
  final int imageIndex; // 1..4
  const _BannerCard({required this.imageIndex});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Image.asset(
          'assets/$imageIndex.png',
          fit: BoxFit.cover,
          width: double.infinity,
        ),
      ),
    );
  }
}

// ─── Category chip ────────────────────────────────────────────────────────────

class _CategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
            horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? theme.colorScheme.primary
              : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? theme.colorScheme.primary
                : theme.dividerColor,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected
                ? theme.colorScheme.onPrimary
                : theme.textTheme.bodyMedium?.color,
            fontSize: 13,
            fontWeight: selected
                ? FontWeight.w600
                : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

// ─── Product card ─────────────────────────────────────────────────────────────

class _ProductCard extends StatelessWidget {
  final ProductModel product;
  final VoidCallback onTap;

  const _ProductCard(
      {required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: theme.shadowColor.withAlpha(10),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 54,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(16)),
                child: product.imageUrl.isNotEmpty
                    ? Image.network(
                        product.imageUrl,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (ctx, _, __) =>
                            _imgFallback(ctx),
                      )
                    : _imgFallback(context),
              ),
            ),
            Expanded(
              flex: 46,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                    10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                        color: theme.textTheme.bodyLarge?.color,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      formatRupiah(product.price),
                      style: TextStyle(
                        color: theme.colorScheme.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius:
                            BorderRadius.circular(999),
                      ),
                      child: Text(
                        product.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imgFallback(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      color: theme.colorScheme.surface,
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: theme.hintColor,
          size: 32,
        ),
      ),
    );
  }
} // end _ProductCard

// ─── Empty / Error views ──────────────────────────────────────────────────────

class _EmptyProductView extends StatelessWidget {
  const _EmptyProductView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off_rounded,
              size: 64, color: theme.hintColor),
          const SizedBox(height: 16),
          Text(
            'Produk tidak ditemukan',
            style: TextStyle(
                color: theme.textTheme.bodyMedium?.color,
                fontSize: 15),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView(
      {required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded,
                size: 56, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style:
                  TextStyle(color: theme.textTheme.bodyMedium?.color),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba Lagi'),
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Product detail sheet ─────────────────────────────────────────────────────

class _ProductDetailSheet extends StatefulWidget {
  final ProductModel product;

  const _ProductDetailSheet({required this.product});

  @override
  State<_ProductDetailSheet> createState() =>
      _ProductDetailSheetState();
}

class _ProductDetailSheetState
    extends State<_ProductDetailSheet> {
  int _quantity = 1;

  Future<void> _addToCart() async {
    final theme = Theme.of(context);
    final cartProv = context.read<CartProvider>();
    final ok =
        await cartProv.addToCart(widget.product.id, _quantity);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Produk ditambahkan ke keranjang'
            : (cartProv.error ??
                'Gagal menambahkan produk')),
        backgroundColor: ok
            ? theme.colorScheme.primary
            : theme.colorScheme.error,
      ),
    );

    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final cartProv = context.watch<CartProvider>();
    final bottomInset =
        MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;

    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      constraints:
          BoxConstraints(maxHeight: screenHeight * 0.9),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius:
                      BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                    20, 8, 20, 0),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius:
                          BorderRadius.circular(20),
                      child: product.imageUrl.isNotEmpty
                          ? Image.network(
                              product.imageUrl,
                              height: 220,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder:
                                  (_, __, ___) =>
                                      _sheetImgFallback(),
                            )
                          : _sheetImgFallback(),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding:
                          const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius:
                            BorderRadius.circular(999),
                      ),
                      child: Text(
                        product.category,
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      product.name,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        color: theme.textTheme.headlineSmall?.color,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      formatRupiah(product.price),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      product.description.isNotEmpty
                          ? product.description
                          : 'Produk diecast koleksi dengan detail menarik dan kondisi siap dibeli.',
                      style: TextStyle(
                        color: theme.textTheme.bodyMedium?.color,
                        height: 1.5,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Container(
                          padding:
                              const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.secondaryContainer,
                            borderRadius:
                                BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Stok: ${product.stock}',
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 13,
                              color: theme.colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                                color:
                                    theme.dividerColor),
                            borderRadius:
                                BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              _QtyBtn(
                                icon: Icons.remove_rounded,
                                onTap: _quantity > 1
                                    ? () => setState(
                                        () => _quantity--)
                                    : null,
                              ),
                              SizedBox(
                                width: 44,
                                child: Text(
                                  '$_quantity',
                                  textAlign:
                                      TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight:
                                        FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              _QtyBtn(
                                icon: Icons.add_rounded,
                                onTap: _quantity <
                                        product.stock
                                    ? () => setState(
                                        () => _quantity++)
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed:
                      product.stock <= 0 || cartProv.isAdding
                          ? null
                          : _addToCart,
                  icon: cartProv.isAdding
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child:
                              CircularProgressIndicator(
                            strokeWidth: 2,
                            color: theme.colorScheme.onPrimary,
                          ),
                        )
                      : const Icon(
                          Icons.add_shopping_cart_rounded),
                  label: Text(
                    product.stock <= 0
                        ? 'Stok Habis'
                        : 'Tambah ke Keranjang',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sheetImgFallback() {
    final theme = Theme.of(context);
    return Container(
      height: 220,
      width: double.infinity,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          size: 48,
          color: theme.hintColor,
        ),
      ),
    );
  }
} // end _ProductDetailSheetState

// ─── Qty button ───────────────────────────────────────────────────────────────

class _QtyBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _QtyBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 40,
        height: 40,
        child: Icon(
          icon,
          size: 20,
          color: onTap == null
              ? theme.disabledColor
              : theme.colorScheme.primary,
        ),
      ),
    );
  }
}
