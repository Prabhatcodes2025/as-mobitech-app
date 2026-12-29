import 'product_model.dart';

int? _cartInt(dynamic value) {
  return int.tryParse(value?.toString() ?? '');
}

double _cartDouble(dynamic value) {
  return double.tryParse(value?.toString() ?? '') ?? 0.0;
}


/// Cart Model
class CartModel {
  final int id;
  final List<CartItemModel> items;
  final CartSummary summary;
  final CartCoupon coupon;
  final String createdAt;
  final String updatedAt;

  CartModel({
    required this.id,
    required this.items,
    required this.summary,
    required this.coupon,
    required this.createdAt,
    required this.updatedAt,
  });

  factory CartModel.fromJson(Map<String, dynamic> json) {
    return CartModel(
      id: _cartInt(json['id']) ?? 0,
      items: json['items'] != null
          ? (json['items'] as List<dynamic>)
              .map((item) => CartItemModel.fromJson(item as Map<String, dynamic>? ?? {}))
              .toList()
          : [],
      summary: json['summary'] != null
          ? CartSummary.fromJson(json['summary'] as Map<String, dynamic>)
          : CartSummary(itemsCount: 0, subtotal: 0.0, discount: 0.0, total: 0.0, currency: 'INR'),
      coupon: json['coupon'] != null
          ? CartCoupon.fromJson(json['coupon'] as Map<String, dynamic>)
          : CartCoupon(),
      createdAt: json['created_at'] as String? ?? '',
      updatedAt: json['updated_at'] as String? ?? '',
    );
  }
}

/// Cart Item Model
class CartItemModel {
  final int id;
  final int productId;
  final int? variantId;
  final ProductModel product;
  final int quantity;
  final double price;
  final double subtotal;
  final String currency;

  CartItemModel({
    required this.id,
    required this.productId,
    required this.variantId,
    required this.product,
    required this.quantity,
    required this.price,
    required this.subtotal,
    required this.currency,
  });

  factory CartItemModel.fromJson(Map<String, dynamic> json) {
    return CartItemModel(
      id: _cartInt(json['id']) ?? 0,
      productId: _cartInt(json['product_id']) ?? (json['product'] is Map ? _cartInt(json['product']['id']) : null) ?? 0,
      variantId: _cartInt(json['variant_id']),
      product: ProductModel.fromJson(json['product'] as Map<String, dynamic>? ?? {}),
      quantity: _cartInt(json['quantity']) ?? 1,
      price: _cartDouble(json['price']),
      subtotal: _cartDouble(json['subtotal']),
      currency: json['currency'] as String? ?? 'INR',
    );
  }
}

/// Cart Summary
class CartSummary {
  final int itemsCount;
  final double subtotal;
  final double discount;
  final double total;
  final String currency;

  CartSummary({
    required this.itemsCount,
    required this.subtotal,
    required this.discount,
    required this.total,
    required this.currency,
  });

  factory CartSummary.fromJson(Map<String, dynamic> json) {
    return CartSummary(
      itemsCount: _cartInt(json['items_count']) ?? 0,
      subtotal: _cartDouble(json['subtotal']),
      discount: _cartDouble(json['discount']),
      total: _cartDouble(json['total']),
      currency: json['currency'] as String? ?? 'INR',
    );
  }
}

/// Cart Coupon
class CartCoupon {
  final String? code;
  final double discountAmount;

  CartCoupon({
    this.code,
    this.discountAmount = 0.0,
  });

  factory CartCoupon.fromJson(Map<String, dynamic> json) {
    return CartCoupon(
      code: json['code'] as String?,
      discountAmount: _cartDouble(json['discount_amount']),
    );
  }
}
