import 'dart:async';
import 'package:google_fonts/google_fonts.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../../data/services/app_settings_service.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../utils/catalog_cart_controller.dart';
import '../../widgets/catalog_quantity_control.dart';

import '../../widgets/home_footer.dart';
import '../profile/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:cartxis_app/core/constants/app_colors.dart';
import 'package:cartxis_app/data/services/product_service.dart';
import 'package:cartxis_app/data/services/category_service.dart';

import 'package:cartxis_app/data/services/wishlist_service.dart';
import 'package:cartxis_app/data/services/banner_service.dart';
import 'package:cartxis_app/data/models/product_model.dart';
import 'package:cartxis_app/data/models/category_model.dart';
import 'package:cartxis_app/data/models/banner_model.dart';
import 'package:cartxis_app/presentation/utils/cart_feedback.dart';
import 'package:cartxis_app/presentation/screens/products/product_detail_screen.dart';
import '../../widgets/price_text.dart';
import 'package:cartxis_app/presentation/screens/categories/category_products_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback? onCartChanged;

  const HomeScreen({super.key, this.onCartChanged});

  @override
  HomeScreenState createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  final ScrollController _homeScroll = ScrollController();
  final GlobalKey _productsSectionKey = GlobalKey();
  final _productService = ProductService();
  final _categoryService = CategoryService();
  final _wishlistService = WishlistService();
  final _bannerService = BannerService();
  final _catalogCart = CatalogCartController();
  final _pages = PageController();
  Map<String, dynamic> _settings = {};
  String _setting(String key, String fallback) {
    final value = _settings[key]?.toString().trim() ?? '';
    return value.isEmpty ? fallback : value;
  }

  Future<void> _loadSettings() async {
    final settings = await AppSettingsService().fetchSettings();
    if (mounted && settings != null) setState(() => _settings = settings);
  }

  Timer? _timer;
  int _slide = 0, _page = 0, _generation = 0;
  bool _cartMutationPending = false;
  bool _loading = true, _more = true, _loadingMore = false;
  bool _isLoadingBanners = true, _isLoadingCategories = true;
  bool _bannerError = false, _categoryError = false, _productError = false;
  List<BannerModel> _homeBanners = [];
  List<CategoryModel> _categories = [];
  List<ProductModel> _products = [];

  Future<void> refreshCart() => _syncCart();
  Future<void> _syncCart() => _catalogCart.refresh();
  void _handleCatalogCartChanged() {
    if (!mounted) return;
    if (_catalogCart.busy) {
      if (_products.any((p) => _catalogCart.isProductBusy(p.id))) {
        _cartMutationPending = true;
      }
    } else if (_cartMutationPending) {
      _cartMutationPending = false;
      widget.onCartChanged?.call();
    }
  }

  @override
  void initState() {
    super.initState();
    _catalogCart.addListener(_handleCatalogCartChanged);
    _syncCart();
    _loadSettings();
    _loadBanners();
    _loadCategories();
    _loadProducts(reset: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _homeScroll.dispose();
    _pages.dispose();
    _catalogCart.removeListener(_handleCatalogCartChanged);
    _catalogCart.dispose();
    super.dispose();
  }

  Future<void> _refreshHome() async {
    await Future.wait([
      _syncCart(),
      _loadSettings(),
      _loadBanners(),
      _loadCategories(),
      _loadProducts(reset: true)
    ]);
  }

  Future<void> _loadBanners() async {
    _timer?.cancel();
    setState(() {
      _isLoadingBanners = true;
      _bannerError = false;
    });
    try {
      final data = await _bannerService.getHomeHeroBanners(limit: 10);
      if (!mounted) return;
      setState(() {
        _homeBanners = data;
        _slide = 0;
        _isLoadingBanners = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pages.hasClients) _pages.jumpToPage(0);
      });
      _startTimer();
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingBanners = false;
          _bannerError = true;
        });
      }
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (_homeBanners.length < 2) return;
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted &&
          TickerMode.of(context) &&
          ModalRoute.of(context)?.isCurrent == true) {
        _moveSlide(1);
      }
    });
  }

  void _moveSlide(int delta) {
    if (!_pages.hasClients || _homeBanners.length < 2) return;
    final next = (_slide + delta + _homeBanners.length) % _homeBanners.length;
    _pages.animateToPage(next,
        duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
  }

  Future<void> _loadCategories() async {
    setState(() {
      _isLoadingCategories = true;
      _categoryError = false;
    });
    try {
      final data = await _categoryService.getParentCategories();
      if (mounted) {
        setState(() {
          _categories = data.take(30).toList();
          _isLoadingCategories = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingCategories = false;
          _categoryError = true;
        });
      }
    }
  }

  Future<void> _loadProducts({bool reset = false}) async {
    if (!reset && (_loadingMore || _loading || !_more)) return;
    if (reset) _generation++;
    final generation = _generation;
    final next = reset ? 1 : _page + 1;
    setState(() {
      _loading = reset;
      _loadingMore = !reset;
      _productError = false;
    });
    try {
      final result = await _productService.getProducts(page: next, perPage: 20);
      if (!mounted || generation != _generation) return;
      setState(() {
        final items = <int, ProductModel>{
          if (!reset)
            for (final p in _products) p.id: p,
          for (final p in result.data) p.id: p
        };
        _products = items.values.toList();
        _page = next;
        _more = result.data.isNotEmpty && next < result.meta.lastPage;
        _loading = false;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _productError = true;
      });
    }
  }

  Future<void> _openProductDetail(ProductModel product) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(
          product: product.toJson(),
        ),
      ),
    );

    if (!mounted) return;
    await _syncCart();
    if (mounted) widget.onCartChanged?.call();
  }

  Widget _buildQuantityControl(ProductModel? product) {
    if (product == null) return const SizedBox.shrink();

    return CatalogQuantityControl(
      product: product,
      controller: _catalogCart,
    );
  }

  Future<void> _toggleWishlist(ProductModel product) async {
    try {
      await _wishlistService.addToWishlist(product.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${product.name} added to wishlist'),
            backgroundColor: AppColors.primary,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        String errorMessage;
        final errorString = e.toString().toLowerCase();

        if (errorString.contains('already') &&
            errorString.contains('wishlist')) {
          errorMessage = '${product.name} is already in your wishlist';
        } else if (errorString.contains('network') ||
            errorString.contains('connection')) {
          errorMessage = 'Network error. Please check your connection';
        } else if (errorString.contains('unauthorized') ||
            errorString.contains('401')) {
          errorMessage = 'Please login to add items to wishlist';
        } else {
          errorMessage = 'Unable to add to wishlist. Please try again';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.orange.shade700,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final whatsapp =
        _setting('business_whatsapp', '').replaceAll(RegExp(r'[^0-9]'), '');
    final chatEnabled = whatsapp.length >= 8 && whatsapp.length <= 15;
    return Scaffold(
      floatingActionButton: chatEnabled
          ? FloatingActionButton(
              backgroundColor: const Color(0xFF25D366),
              foregroundColor: Colors.white,
              tooltip: 'WhatsApp support',
              shape: const CircleBorder(),
              child: const FaIcon(
                FontAwesomeIcons.whatsapp,
                size: 34,
              ),
              onPressed: () async {
                final start = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                            title: Text(_setting('site_name', 'AS Mobitech')),
                            content: Text(_setting('business_whatsapp_greeting',
                                'How can we help you?')),
                            actions: [
                              TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Close')),
                              ElevatedButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Start Chat'))
                            ]));
                if (start != true || !mounted) return;
                try {
                  if (await launchUrl(Uri.https('wa.me', '/$whatsapp'),
                      mode: LaunchMode.externalApplication)) return;
                } catch (_) {}
                if (mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Unable to open WhatsApp')));
              })
          : null,
      backgroundColor: isDark ? AppColors.backgroundDark : Colors.white,
      body: Column(
        children: [
          // Header with Search and Notification
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  color: const Color(0xFFFF0000),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 11,
                  ),
                  child: Text(
                    'COD ORDER TOKEN PAYMENT REQUIRED &\n'
                    'Prepaid Order Delivery FREE \u2726 Credit Cards Accepted\n'
                    'No Any Extra Charge',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.breeSerif(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w400,
                      height: 1.45,
                    ),
                  ),
                ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final s = constraints.maxWidth / 691.0;

                    return Container(
                      width: double.infinity,
                      height: 180 * s,
                      color: Colors.white,
                      child: Stack(
                        children: [
                          Positioned(
                            left: 30 * s,
                            top: 23 * s,
                            width: 97 * s,
                            height: 97 * s,
                            child: _setting('site_logo', '').isNotEmpty
                                ? Image.network(
                                    _setting('site_logo', ''),
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) =>
                                        Image.asset('assets/logo.png'),
                                  )
                                : Image.asset(
                                    'assets/logo.png',
                                    fit: BoxFit.contain,
                                  ),
                          ),
                          Positioned(
                            left: 156 * s,
                            right: 20 * s,
                            top: 33 * s,
                            child: Text(
                              _setting('site_name', 'AS MOBITECH')
                                  .toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.breeSerif(
                                color: const Color(0xFF061A38),
                                fontSize: 32 * s,
                                height: 1.15,
                              ),
                            ),
                          ),
                          Positioned(
                            left: 156 * s,
                            right: 20 * s,
                            top: 78 * s,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _setting(
                                  'site_tagline',
                                  'Mobile Accessories Wholesale B2B Store',
                                ),
                                style: GoogleFonts.breeSerif(
                                  color: const Color(0xFF061A38),
                                  fontSize: 28 * s,
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ),
                          if (chatEnabled)
                            Positioned(
                              left: 76 * s,
                              top: 126 * s,
                              width: 36 * s,
                              height: 36 * s,
                              child: GestureDetector(
                                onTap: () async {
                                  await launchUrl(
                                    Uri.https('wa.me', '/$whatsapp'),
                                    mode: LaunchMode.externalApplication,
                                  );
                                },
                                child: Container(
                                  alignment: Alignment.center,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF25D366),
                                    shape: BoxShape.circle,
                                  ),
                                  child: FaIcon(
                                    FontAwesomeIcons.whatsapp,
                                    color: Colors.white,
                                    size: 25 * s,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
                _buildHeader(isDark),
              ],
            ),
          ),

          // Main Content
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshHome,
              child: SingleChildScrollView(
                controller: _homeScroll,
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 0),

                    // Banner Slider
                    _buildBannerSlider(),

                    const SizedBox(height: 0),

                    _buildCategories(isDark),
                    KeyedSubtree(
                      key: _productsSectionKey,
                      child: _buildProducts(isDark),
                    ),
                    const SizedBox(height: 24),
                    HomeFooter(
                      settings: _settings,
                      onHome: () {
                        if (_homeScroll.hasClients) {
                          _homeScroll.animateTo(
                            0,
                            duration: const Duration(milliseconds: 450),
                            curve: Curves.easeInOut,
                          );
                        }
                      },
                      onProducts: () {
                        final target = _productsSectionKey.currentContext;
                        if (target != null) {
                          Scrollable.ensureVisible(
                            target,
                            duration: const Duration(milliseconds: 450),
                            curve: Curves.easeInOut,
                          );
                        }
                      },
                      onAccount: () async {
                        if (!await CartFeedback.ensureLoggedIn(context)) {
                          return;
                        }
                        if (!mounted) return;

                        await Navigator.of(this.context, rootNavigator: true)
                            .push(
                          MaterialPageRoute(
                            builder: (_) => const ProfileScreen(),
                          ),
                        );
                      },
                      onOrders: () async {
                        if (!await CartFeedback.ensureLoggedIn(context)) {
                          return;
                        }
                        if (!mounted) return;

                        await Navigator.of(this.context, rootNavigator: true)
                            .pushNamed('/order-list');
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final s = constraints.maxWidth / 691.0;

        return Padding(
          padding: EdgeInsets.fromLTRB(
            31 * s,
            13 * s,
            31 * s,
            24 * s,
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14 * s),
            onTap: () async {
              await Navigator.of(
                context,
                rootNavigator: true,
              ).pushNamed('/search');

              if (!mounted) return;
              await _syncCart();
              if (mounted) widget.onCartChanged?.call();
            },
            child: Container(
              height: 76 * s,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14 * s),
                border: Border.all(
                  color: const Color(0xFFEAEAEA),
                  width: 2 * s,
                ),
              ),
              child: Row(
                children: [
                  SizedBox(width: 8 * s),
                  Icon(
                    Icons.search,
                    size: 34 * s,
                    color: Colors.grey.shade600,
                  ),
                  SizedBox(width: 10 * s),
                  Expanded(
                    child: Text(
                      'Search ASMobitech.in',
                      style: TextStyle(
                        fontSize: 28 * s,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _retry(String message, VoidCallback retry) =>
      Center(child: TextButton(onPressed: retry, child: Text(message)));
  Widget _image(String? raw, {BoxFit fit = BoxFit.contain}) {
    final value = raw?.trim() ?? '';
    final uri = Uri.tryParse(value);
    final url = value.isEmpty
        ? ''
        : (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')
            ? value
            : Uri.parse('https://asmobitech.in/').resolve(value).toString());
    const fallback = Center(
        child: Icon(Icons.image_not_supported_outlined, color: Colors.grey));
    return url.isEmpty
        ? fallback
        : Image.network(url,
            fit: fit,
            width: double.infinity,
            errorBuilder: (_, __, ___) => fallback);
  }

  Widget _buildBannerSlider() {
    if (_isLoadingBanners) {
      return const AspectRatio(
        aspectRatio: 691 / 389,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_bannerError) {
      return _retry('Could not load banners. Retry', _loadBanners);
    }

    if (_homeBanners.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final s = constraints.maxWidth / 691.0;

        return AspectRatio(
          aspectRatio: 691 / 389,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: _homeBanners.length,
                  onPageChanged: (index) => setState(() => _slide = index),
                  itemBuilder: (_, index) => _image(
                    _homeBanners[index].imageUrl,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              if (_homeBanners.length > 1) ...[
                Positioned(
                  left: 8 * s,
                  child: _arrow(Icons.chevron_left, -1),
                ),
                Positioned(
                  right: 8 * s,
                  child: _arrow(Icons.chevron_right, 1),
                ),
                Positioned(
                  bottom: 18 * s,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _homeBanners.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: EdgeInsets.symmetric(horizontal: 5 * s),
                        width: 12 * s,
                        height: 12 * s,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == _slide ? Colors.white : Colors.white54,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _arrow(IconData icon, int delta) => Material(
        color: Colors.black38,
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: delta < 0 ? 'Previous banner' : 'Next banner',
          constraints: const BoxConstraints(
            minWidth: 32,
            minHeight: 32,
          ),
          padding: EdgeInsets.zero,
          onPressed: () {
            _moveSlide(delta);
            _startTimer();
          },
          icon: Icon(icon, color: Colors.white, size: 24),
        ),
      );

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
        child: Text(
          text,
          style: GoogleFonts.breeSerif(fontSize: 20),
        ),
      );

  Widget _buildCategories(bool isDark) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final s = constraints.maxWidth / 691.0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                30 * s,
                35 * s,
                30 * s,
                48 * s,
              ),
              child: Text(
                'Categories',
                style: GoogleFonts.breeSerif(
                  fontSize: 34 * s,
                ),
              ),
            ),
            if (_isLoadingCategories)
              const Center(child: CircularProgressIndicator())
            else if (_categoryError)
              _retry('Could not load categories. Retry', _loadCategories)
            else if (_categories.isEmpty)
              const Center(child: Text('No categories available'))
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.symmetric(horizontal: 8 * s),
                itemCount: _categories.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  crossAxisSpacing: 0,
                  mainAxisSpacing: 18 * s,
                  mainAxisExtent: 285 * s,
                ),
                itemBuilder: (_, i) {
                  final c = _categories[i];

                  return InkWell(
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CategoryProductsScreen(
                            categoryId: c.id,
                            categoryName: c.name,
                          ),
                        ),
                      );

                      if (!mounted) return;
                      await _syncCart();
                      if (mounted) widget.onCartChanged?.call();
                    },
                    child: Column(
                      children: [
                        Container(
                          width: 122 * s,
                          height: 122 * s,
                          decoration: BoxDecoration(
                            color:
                                isDark ? const Color(0xFF1A2633) : Colors.white,
                            borderRadius: BorderRadius.circular(8 * s),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: _image(c.image, fit: BoxFit.contain),
                        ),
                        SizedBox(height: 18 * s),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4 * s),
                          child: Text(
                            c.name,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.breeSerif(
                              fontSize: 26 * s,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }

  Widget _buildProducts(bool isDark) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final s = constraints.maxWidth / 720.0;

        return Container(
          color: isDark ? AppColors.backgroundDark : const Color(0xFFFAF9F7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  32 * s,
                  12 * s,
                  32 * s,
                  38 * s,
                ),
                child: Text(
                  'All Products',
                  style: GoogleFonts.breeSerif(
                    fontSize: 36 * s,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_products.isEmpty && !_productError)
                const Center(child: Text('No products available'))
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(horizontal: 32 * s),
                  itemCount: _products.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16 * s,
                    mainAxisSpacing: 16 * s,
                    mainAxisExtent: 650 * s,
                  ),
                  itemBuilder: (_, i) => _productCard(_products[i], isDark),
                ),
              if (_productError)
                _retry(
                  'Could not load products. Retry',
                  () => _loadProducts(reset: _page == 0),
                )
              else if (_loadingMore)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (!_loading && _more)
                Center(
                  child: OutlinedButton(
                    onPressed: () => _loadProducts(),
                    child: const Text('Load more products'),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showModels(ProductModel product) async {
    const red = Color(0xFFB50029);

    final future = _productService
        .getProductDetail(product.id)
        .timeout(const Duration(seconds: 20));

    final selected = await showModalBottomSheet<ProductModel>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.white,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
      ),
      builder: (sheetContext) {
        final s = MediaQuery.sizeOf(sheetContext).width / 720;

        TextStyle serif(
          double size, {
          Color color = Colors.black,
          bool bold = false,
        }) {
          return GoogleFonts.breeSerif(
            fontSize: size * s,
            color: color,
            height: 1.25,
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          );
        }

        return Material(
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: MediaQuery.sizeOf(sheetContext).height * 0.60,
              child: Column(
                children: [
                  Container(
                    height: 108 * s,
                    color: const Color(0xFFFF002B),
                    padding: EdgeInsets.symmetric(horizontal: 46 * s),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Select Variant',
                            style: serif(34, color: Colors.white, bold: true),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          tooltip: 'Close',
                          icon: Icon(
                            Icons.cancel_presentation_outlined,
                            color: Colors.white,
                            size: 48 * s,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: FutureBuilder<ProductModel>(
                      future: future,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        final detail = snapshot.data ?? product;

                        final models = <int, ProductModel>{
                          detail.id: detail,
                          for (final v in product.variants) v.id: v,
                          for (final v in detail.variants) v.id: v,
                        }.values.toList();

                        return Column(
                          children: [
                            if (snapshot.hasError)
                              const Padding(
                                padding: EdgeInsets.all(8),
                                child: Text(
                                  'Could not refresh models. Close and retry.',
                                ),
                              ),
                            Expanded(
                              child: ListView.separated(
                                primary: false,
                                padding: EdgeInsets.all(32 * s),
                                itemCount: models.length,
                                separatorBuilder: (_, __) =>
                                    SizedBox(height: 18 * s),
                                itemBuilder: (context, index) {
                                  final model = models[index];

                                  return Material(
                                    color: Colors.white,
                                    surfaceTintColor: Colors.transparent,
                                    shape: RoundedRectangleBorder(
                                      side: const BorderSide(
                                        color: Color(0xFFE8E8E8),
                                        width: 1.4,
                                      ),
                                      borderRadius:
                                          BorderRadius.circular(22 * s),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: Padding(
                                      padding: EdgeInsets.all(18 * s),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          GestureDetector(
                                            onTap: () => Navigator.pop(
                                              sheetContext,
                                              model,
                                            ),
                                            child: Container(
                                              width: 176 * s,
                                              height: 220 * s,
                                              color: Colors.white,
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        14 * s),
                                                child: _image(
                                                  model.primaryImage,
                                                  fit: BoxFit.contain,
                                                ),
                                              ),
                                            ),
                                          ),
                                          SizedBox(width: 30 * s),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                SizedBox(height: 8 * s),
                                                Text(
                                                  product.name,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: serif(28),
                                                ),
                                                SizedBox(height: 14 * s),
                                                Wrap(
                                                  spacing: 10 * s,
                                                  runSpacing: 4 * s,
                                                  crossAxisAlignment:
                                                      WrapCrossAlignment.center,
                                                  children: [
                                                    Text(
                                                      '\u20B9${model.finalPrice.toStringAsFixed(model.finalPrice % 1 == 0 ? 0 : 2)}',
                                                      style:
                                                          serif(28, bold: true),
                                                    ),
                                                    if (model.price >
                                                        model.finalPrice)
                                                      Text(
                                                        '\u20B9${model.price.toStringAsFixed(0)}',
                                                        style:
                                                            serif(24).copyWith(
                                                          decoration:
                                                              TextDecoration
                                                                  .lineThrough,
                                                        ),
                                                      ),
                                                    if (model
                                                            .discountPercentage >
                                                        0)
                                                      Text(
                                                        '${model.discountPercentage.toInt()}% off',
                                                        style: serif(
                                                          22,
                                                          color:
                                                              Colors.deepOrange,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                                SizedBox(height: 12 * s),
                                                Text(
                                                  'Min Order Qty - ${model.minimumOrderQuantity}',
                                                  style: serif(26),
                                                ),
                                                SizedBox(height: 22 * s),
                                                Text(
                                                  model.name,
                                                  style: serif(28),
                                                ),
                                                SizedBox(height: 8 * s),
                                                Align(
                                                  alignment:
                                                      Alignment.centerRight,
                                                  child: ListenableBuilder(
                                                    listenable: _catalogCart,
                                                    builder: (context, _) {
                                                      final qty = _catalogCart
                                                          .quantity(model.id);

                                                      if (qty > 0) {
                                                        return FittedBox(
                                                          fit: BoxFit.scaleDown,
                                                          alignment: Alignment
                                                              .centerRight,
                                                          child: SizedBox(
                                                            width: 140,
                                                            child:
                                                                CatalogQuantityControl(
                                                              product: model,
                                                              controller:
                                                                  _catalogCart,
                                                              explicitModel:
                                                                  true,
                                                            ),
                                                          ),
                                                        );
                                                      }

                                                      return SizedBox(
                                                        width: 160 * s,
                                                        height: 80 * s,
                                                        child: OutlinedButton(
                                                          style: OutlinedButton
                                                              .styleFrom(
                                                            foregroundColor:
                                                                red,
                                                            padding:
                                                                EdgeInsets.zero,
                                                            side:
                                                                const BorderSide(
                                                                    color: red),
                                                            shape:
                                                                RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          16 *
                                                                              s),
                                                            ),
                                                          ),
                                                          onPressed: _catalogCart
                                                                  .busy
                                                              ? null
                                                              : _catalogCart
                                                                      .failed
                                                                  ? _catalogCart
                                                                      .refresh
                                                                  : model
                                                                          .canPurchase
                                                                      ? () =>
                                                                          _catalogCart
                                                                              .add(
                                                                            context,
                                                                            model,
                                                                            explicitModel:
                                                                                true,
                                                                          )
                                                                      : null,
                                                          child: FittedBox(
                                                            fit: BoxFit
                                                                .scaleDown,
                                                            child: Text(
                                                              _catalogCart
                                                                      .failed
                                                                  ? 'Retry'
                                                                  : model.canPurchase
                                                                      ? 'ADD'
                                                                      : 'Unavailable',
                                                              style: serif(26,
                                                                  bold: true),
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
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (!mounted) return;

    if (selected != null) {
      await _openProductDetail(selected);
    } else {
      await _syncCart();
      if (mounted) widget.onCartChanged?.call();
    }
  }

  Widget _productCard(ProductModel p, bool isDark) {
    final s = MediaQuery.sizeOf(context).width / 720.0;
    final ink = isDark ? Colors.white : const Color(0xFF171717);
    const red = Color(0xFFB50029);

    return Container(
      padding: EdgeInsets.all(16 * s),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A2633) : Colors.white,
        borderRadius: BorderRadius.circular(24 * s),
        border: Border.all(
          color: isDark ? Colors.white24 : const Color(0xFFE1E1E1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => _openProductDetail(p),
            child: Container(
              height: 282 * s,
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFF0F0F0)),
                borderRadius: BorderRadius.circular(20 * s),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _image(p.primaryImage),
                  if (p.discountPercentage > 0)
                    Positioned(
                      right: 14 * s,
                      top: 14 * s,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 15 * s,
                          vertical: 9 * s,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF781C),
                          borderRadius: BorderRadius.circular(9 * s),
                        ),
                        child: Text(
                          '${p.discountPercentage.toInt()}% off',
                          style: GoogleFonts.breeSerif(
                            color: Colors.white,
                            fontSize: 24 * s,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(height: 14 * s),
          InkWell(
            onTap: () => _openProductDetail(p),
            child: Text(
              p.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.breeSerif(
                fontSize: 28 * s,
                height: 1.35,
                color: ink,
              ),
            ),
          ),
          SizedBox(height: 8 * s),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                Text(
                  '\u20B9${p.finalPrice.toStringAsFixed(p.finalPrice % 1 == 0 ? 0 : 2)}',
                  style: GoogleFonts.breeSerif(
                    fontSize: 30 * s,
                    fontWeight: FontWeight.bold,
                    color: ink,
                  ),
                ),
                if (p.finalPrice < p.price) ...[
                  SizedBox(width: 12 * s),
                  Text(
                    '\u20B9${p.price.toStringAsFixed(p.price % 1 == 0 ? 0 : 2)}',
                    style: GoogleFonts.breeSerif(
                      fontSize: 26 * s,
                      color: Colors.grey.shade600,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (p.minimumOrderQuantity > 1)
            Text(
              'MOQ: ${p.minimumOrderQuantity}',
              style: TextStyle(
                fontSize: 20 * s,
                color: Colors.grey.shade600,
              ),
            ),
          const Spacer(),
          if (p.hasVariants || p.variants.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(bottom: 14 * s),
              child: SizedBox(
                height: 74 * s,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.grey.shade700,
                    side: const BorderSide(color: Colors.grey),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16 * s),
                    ),
                    padding: EdgeInsets.symmetric(horizontal: 12 * s),
                  ),
                  onPressed: _catalogCart.busy
                      ? null
                      : () => (p.hasVariants || p.variants.isNotEmpty)
                          ? _showModels(p)
                          : _catalogCart.add(context, p),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Select Model',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.breeSerif(fontSize: 24 * s),
                        ),
                      ),
                      Icon(Icons.keyboard_arrow_down, size: 26 * s),
                    ],
                  ),
                ),
              ),
            ),
          ListenableBuilder(
            listenable: _catalogCart,
            builder: (context, _) {
              final qty = _catalogCart.quantity(p.id);
              final hasModels = p.hasVariants || p.variants.isNotEmpty;

              if (qty > 0 && !hasModels) {
                return _buildQuantityControl(p);
              }

              return SizedBox(
                height: 80 * s,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: red,
                    side: const BorderSide(color: red, width: 1.2),
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16 * s),
                    ),
                  ),
                  onPressed: _catalogCart.busy
                      ? null
                      : _catalogCart.failed
                          ? _catalogCart.refresh
                          : (hasModels || p.canPurchase)
                              ? () => (p.hasVariants || p.variants.isNotEmpty)
                                  ? _showModels(p)
                                  : _catalogCart.add(context, p)
                              : null,
                  child: Text(
                    _catalogCart.failed
                        ? 'Retry cart'
                        : _catalogCart.isProductBusy(p.id)
                            ? 'Loading...'
                            : hasModels || p.canPurchase
                                ? 'ADD'
                                : 'Unavailable',
                    style: GoogleFonts.breeSerif(
                      fontSize: 28 * s,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
