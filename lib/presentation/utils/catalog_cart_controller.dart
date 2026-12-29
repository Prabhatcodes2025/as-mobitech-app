import 'cart_update_notifier.dart';
import 'package:flutter/material.dart';
import '../../data/models/cart_model.dart';
import '../../data/models/product_model.dart';
import '../../data/services/cart_service.dart';
import 'cart_feedback.dart';
import 'variant_selector.dart';

class CatalogCartController extends ChangeNotifier {
  final CartService _service = CartService();

  final Map<int, CartItemModel> _items = {};

  bool busy = false;
  int? _activeProductId;

  bool isProductBusy(int productId) {
    return busy && _activeProductId == productId;
  }
  bool failed = false;
  bool _disposed = false;

  int quantity(int productId) {
    return _items[productId]?.quantity ?? 0;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _fetch() async {
    try {
      final loggedIn = await CartFeedback.hasAuthToken();

      if (!loggedIn) {
        _items.clear();
        failed = false;
        return;
      }

      final cart = await _service.getCart();

      _items
        ..clear()
        ..addEntries(
          cart.items.map(
            (item) => MapEntry(item.productId, item),
          ),
        );

      failed = false;
    } catch (_) {
      _items.clear();
      failed = true;
    }
  }

  Future<void> refresh() async {
    if (busy || _disposed) return;

    busy = true;
    _notify();

    try {
      await _fetch();
    } finally {
      _activeProductId = null;
      busy = false;
      _notify();
    }
  }

  Future<void> add(
    BuildContext context,
    ProductModel product, {bool explicitModel = false}
  ) async {
    if (busy || _disposed) return;

    _activeProductId = product.id;
    busy = true;
    _notify();

    try {
      final selected = explicitModel ? product : await VariantSelector.select(
        context,
        product,
      );

      if (selected == null || !context.mounted) return;

      if (!await CartFeedback.ensureLoggedIn(context)) return;
      if (!context.mounted || _disposed) return;

      if (!selected.canPurchase) {
        throw Exception('Product unavailable');
      }

      final success = await _service.addToCart(
        productId: selected.id,
        quantity: selected.minimumOrderQuantity,
      );

      if (!success) {
        throw Exception('Unable to add product');
      }

      await _fetch();
      CartUpdateNotifier.notifyChanged();
    } catch (e) {
      if (context.mounted) {
        CartFeedback.showAddError(context, e);
      }
    } finally {
      _activeProductId = null;
      busy = false;
      _notify();
    }
  }

  Future<void> change(
    BuildContext context,
    ProductModel product,
    int delta,
  ) async {
    if (busy || _disposed) return;

    _activeProductId = product.id;
    busy = true;
    _notify();

    try {
      if (!await CartFeedback.ensureLoggedIn(context)) return;
      if (!context.mounted || _disposed) return;

      await _fetch();

      if (failed || !context.mounted || _disposed) return;

      final item = _items[product.id];

      if (item == null) return;

      final next = item.quantity + delta;

      if (next < product.minimumOrderQuantity) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Remove product?'),
            content: Text(
              'Minimum order quantity is '
              '${product.minimumOrderQuantity}. '
              'Remove this item from cart?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Remove'),
              ),
            ],
          ),
        );

        if (confirmed != true || _disposed) return;

        if (!await _service.removeFromCart(item.id)) {
          throw Exception('Unable to remove product');
        }
      } else {
        if (!product.isValidQuantity(next)) {
          throw Exception('Quantity exceeds allowed limit');
        }

        if (!await _service.updateCartItem(cartItemId: item.id, quantity: next)) {
          throw Exception('Unable to update quantity');
        }
      }

      await _fetch();
      CartUpdateNotifier.notifyChanged();
    } catch (e) {
      if (context.mounted) {
        CartFeedback.showAddError(context, e);
      }
    } finally {
      _activeProductId = null;
      busy = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
