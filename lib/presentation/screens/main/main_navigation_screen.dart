import 'package:cartxis_app/presentation/utils/cart_feedback.dart';
import 'package:cartxis_app/presentation/utils/cart_update_notifier.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:cartxis_app/core/constants/app_colors.dart';
import 'package:cartxis_app/presentation/screens/home/home_screen.dart';
import 'package:cartxis_app/presentation/screens/categories/categories_screen.dart';
import 'package:cartxis_app/presentation/screens/categories/category_products_screen.dart';
import 'package:cartxis_app/presentation/screens/cart/cart_screen.dart';
import 'package:cartxis_app/presentation/screens/wishlist/wishlist_screen.dart';
import 'package:cartxis_app/presentation/screens/profile/profile_screen.dart';
import 'package:cartxis_app/presentation/screens/products/new_arrivals_screen.dart';
import 'package:cartxis_app/presentation/screens/products/flash_sales_screen.dart';
import 'package:cartxis_app/presentation/screens/products/featured_products_screen.dart';
import 'package:cartxis_app/data/services/cart_service.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> with WidgetsBindingObserver {
  final _homeNavigatorKey = GlobalKey<NavigatorState>();
  final _homeScreenKey = GlobalKey<HomeScreenState>();
  final _categoryNavigatorKey = GlobalKey<NavigatorState>();
  bool _handlingBack = false;

  Future<void> _handleSystemBack() async {
    if (!mounted || _handlingBack) return;

    _handlingBack = true;

    try {
      final navigator = _selectedIndex == 0
          ? _homeNavigatorKey.currentState
          : _selectedIndex == 1
              ? _categoryNavigatorKey.currentState
              : null;

      if (navigator != null && await navigator.maybePop()) {
        return;
      }

      if (!mounted) return;

      if (_selectedIndex != 0) {
        _onTabTapped(0);
        return;
      }

      final exit = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Exit AS Mobitech?'),
          content: const Text(
            'Are you sure you want to exit the app?',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              child: const Text('Exit'),
            ),
          ],
        ),
      );

      if (exit == true && mounted) {
        await SystemNavigator.pop();
      }
    } finally {
      _handlingBack = false;
    }
  }

  int _selectedIndex = 0;
  int _cartCount = 0;
  final CartService _cartService = CartService();
  int _cartRefreshKey = 0; // Used to force cart screen rebuild
  int _wishlistRefreshKey = 0; // Used to force wishlist screen rebuild

  @override
  void initState() {
    super.initState();
    CartUpdateNotifier.revision.addListener(_loadCartCount);
    WidgetsBinding.instance.addObserver(this);
    _loadCartCount();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    CartUpdateNotifier.revision.removeListener(_loadCartCount);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _homeScreenKey.currentState?.refreshCart();
      // Reload cart count and refresh cart when app resumes
      _loadCartCount();
      _refreshCart();
    }
  }

  void _refreshCart() {
    // Force cart screen to rebuild by changing its key
    setState(() {
      _cartRefreshKey++;
    });
  }

  void _onTabTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    
    if (index == 0) {
      _homeScreenKey.currentState?.refreshCart();
      _loadCartCount();
    }

    // Reload cart when cart tab is selected
    if (index == 2) {
      _refreshCart();
      _loadCartCount();
    }

    // Reload wishlist when wishlist tab is selected
    if (index == 3) {
      setState(() {
        _wishlistRefreshKey++;
      });
    }
  }

  Future<void> _loadCartCount() async {
    try {
      final count = await _cartService.getCartCount();
      if (mounted) {
        setState(() {
          _cartCount = count;
        });
      }
    } catch (e) {
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _handleSystemBack();
        }
      },
      child: Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          Navigator(
            key: _homeNavigatorKey,
            initialRoute: '/',
            onGenerateRoute: (settings) {
              if (settings.name == '/new-arrivals') {
                return MaterialPageRoute(
                  builder: (context) => NewArrivalsScreen(
                    onCartChanged: _loadCartCount,
                  ),
                );
              }
              if (settings.name == '/flash-sales') {
                return MaterialPageRoute(
                  builder: (context) => FlashSalesScreen(
                    onCartChanged: _loadCartCount,
                  ),
                );
              }
              if (settings.name == '/featured-products') {
                return MaterialPageRoute(
                  builder: (context) => FeaturedProductsScreen(
                    onCartChanged: _loadCartCount,
                  ),
                );
              }
              // Default route for Home (/ or null)
              return MaterialPageRoute(
                builder: (context) => HomeScreen(key: _homeScreenKey, onCartChanged: _loadCartCount),
              );
            },
          ),
          Navigator(
            key: _categoryNavigatorKey,
            onGenerateRoute: (settings) {
              if (settings.name == '/category-products') {
                final args = settings.arguments as Map<String, dynamic>?;
                return MaterialPageRoute(
                  builder: (context) => CategoryProductsScreen(
                    categoryId: args?['categoryId'] ?? 1,
                    categoryName: args?['categoryName'] ?? 'Products',
                  ),
                );
              }
              return MaterialPageRoute(
                builder: (context) => const CategoriesScreen(),
              );
            },
          ),
          CartScreen(
            key: ValueKey('cart_$_cartRefreshKey'),
            onCartChanged: _loadCartCount,
            onContinueShopping: () => _onTabTapped(0),
          ),
          WishlistScreen(key: ValueKey('wishlist_$_wishlistRefreshKey')),
          const ProfileScreen(),
        ],
      ),
      bottomNavigationBar: _buildBottomNavBar(isDark),
      ),
    );
  }

  Widget _buildOrdersNavItem(bool isDark) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        if (!await CartFeedback.ensureLoggedIn(context)) return;
        if (!mounted) return;
        await Navigator.of(context, rootNavigator: true)
            .pushNamed('/order-list');
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.receipt_long_outlined,
              size: 24,
              color: Colors.grey.shade600),
          const SizedBox(height: 4),
          Text('Orders',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade600,
              )),
        ],
      ),
    );
  }

  Widget _buildBottomNavBar(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A2633) : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
          ),
        ),
        borderRadius: BorderRadius.zero,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildNavItem(Icons.home, 'Home', 0, isDark),
              _buildOrdersNavItem(isDark),
              _buildNavItemWithBadge(Icons.shopping_cart_outlined, 'Cart', 2, isDark, _cartCount > 0 ? '$_cartCount' : null),
              
              _buildNavItem(Icons.person_outline, 'Account', 4, isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItemWithBadge(
    IconData icon,
    String label,
    int index,
    bool isDark,
    String? badgeCount,
  ) {
    final isSelected = _selectedIndex == index;
    
    return GestureDetector(
      onTap: () {
        _onTabTapped(index);
        _loadCartCount();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                icon,
                size: 24,
                color: isSelected 
                    ? AppColors.primary 
                    : (isDark ? Colors.grey.shade400 : Colors.grey.shade400),
              ),
              if (badgeCount != null)
                Positioned(
                  top: -4,
                  right: -4,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      badgeCount,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: isSelected 
                  ? AppColors.primary 
                  : (isDark ? Colors.grey.shade400 : Colors.grey.shade400),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, int index, bool isDark) {
    final isSelected = _selectedIndex == index;
    
    return GestureDetector(
      onTap: () {
        _onTabTapped(index);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 24,
            color: isSelected 
                ? AppColors.primary 
                : (isDark ? Colors.grey.shade400 : Colors.grey.shade400),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: isSelected 
                  ? AppColors.primary 
                  : (isDark ? Colors.grey.shade400 : Colors.grey.shade400),
            ),
          ),
        ],
      ),
    );
  }
}
