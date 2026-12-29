import 'package:flutter/material.dart';
import 'checkout_screen.dart';
import 'package:flutter/services.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:cartxis_app/core/constants/app_colors.dart';
import 'package:cartxis_app/data/services/checkout_service.dart';
import 'package:cartxis_app/data/services/cart_service.dart';
import 'package:cartxis_app/payments/gateways/paypal_service.dart';
import 'package:cartxis_app/payments/gateways/phonepe_service.dart';
import 'package:cartxis_app/payments/gateways/razorpay_service.dart';
import 'package:cartxis_app/payments/gateways/stripe_service.dart';
import 'package:cartxis_app/presentation/widgets/price_text.dart';

class ReviewScreen extends StatefulWidget {
  final Map<String, dynamic> checkoutSummary;
  final Map<String, dynamic> selectedAddress;
  final int? billingAddressId;
  final Map<String, dynamic> selectedShippingMethod;
  final Map<String, dynamic> selectedPaymentMethod;
  final List<dynamic> paymentMethods;

  const ReviewScreen({
    super.key,
    required this.checkoutSummary,
    required this.selectedAddress,
    this.billingAddressId,
    required this.selectedShippingMethod,
    required this.selectedPaymentMethod,
    this.paymentMethods = const [],
  });

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  final CheckoutService _checkoutService = CheckoutService();
  final CartService _cartService = CartService();
  final PayPalService _paypalService = PayPalService();
  final PhonePeService _phonePeService = PhonePeService();
  final RazorpayService _razorpayService = RazorpayService();
  final StripeService _stripeService = StripeService();
  final TextEditingController _notesController = TextEditingController();
  List<Map<String, dynamic>> _cartItems = [];
  bool _isLoading = true;
  bool _isPlacingOrder = false;
  bool _quoting = false;
  bool _quoteFailed = false;
  late Map<String, dynamic> _summary = widget.checkoutSummary;
  late Map<String, dynamic> _address = widget.selectedAddress;
  late Map<String, dynamic> _payment = widget.selectedPaymentMethod;
  int? get _billingId => int.tryParse('${_address['id']}');
  Future<void> _refreshQuote(Map<String, dynamic> method,
      {bool changeAddress = false}) async {
    if (_quoting || _isPlacingOrder) return;
    setState(() {
      _quoting = true;
      _quoteFailed = false;
    });
    try {
      if (changeAddress) {
        final address = await selectDeliveryAddress(context);
        if (!mounted || address == null) return;
        final id = int.parse('${address['id']}');
        await _checkoutService.setShippingAddress(addressId: id);
        await _checkoutService.setBillingAddress(
            addressId: id, useShippingAddress: true);
        if (!mounted) return;
        setState(() => _address = address);
      }
      final summary = await _checkoutService.getCheckoutSummary(
          paymentMethod: '${method['code']}');
      final total =
          double.tryParse('${summary['grand_total'] ?? summary['total']}');
      if (total == null || !total.isFinite || total < 0)
        throw Exception('Invalid total');
      if (mounted)
        setState(() {
          _summary = summary;
          _payment = method;
        });
    } catch (_) {
      if (mounted) setState(() => _quoteFailed = true);
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _loadCartItems();
  }

  Future<void> _loadCartItems() async {
    try {
      final cartModel = await _cartService.getCart();
      if (!mounted) return;
      setState(() {
        _cartItems = cartModel.items.map((item) {
          String imageUrl = '';
          if (item.product.images.isNotEmpty) {
            final firstImage = item.product.images[0];
            if (firstImage is String) {
              imageUrl = firstImage;
            } else if (firstImage is Map<String, dynamic>) {
              imageUrl = firstImage['url']?.toString() ??
                  firstImage['path']?.toString() ??
                  firstImage['image']?.toString() ??
                  '';
            }
          }
          return {
            'product': {
              'name': item.product.name,
              'image_url': imageUrl,
              'price': item.price,
            },
            'quantity': item.quantity,
            'price': item.price,
          };
        }).toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  double? _number(dynamic value) => double.tryParse(value?.toString() ?? '');
  double? _amount(List<String> keys) {
    final nested = _summary['summary'];
    for (final key in keys) {
      final value = _number(_summary[key]) ??
          (nested is Map ? _number(nested[key]) : null);
      if (value != null && value.isFinite) return value;
    }
    return null;
  }

  double get _subtotal => _amount(['subtotal', 'sub_total']) ?? 0;
  double get _shipping =>
      _amount(
          ['shipping_cost', 'shipping_amount', 'shipping_total', 'shipping']) ??
      0;
  double get _tax => _amount(['tax', 'tax_amount', 'tax_total']) ?? 0;
  double get _discount =>
      _amount(['discount', 'discount_amount', 'discount_total']) ?? 0;
  double get _total => _amount(['grand_total', 'total']) ?? 0;
  bool get _hasTotal =>
      _amount(['grand_total', 'total']) != null && _total >= 0;

  String _field(Map address, List<String> keys) {
    for (final key in keys) {
      final value = address[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  String _company(Map address) {
    final name = _field(address, ['company', 'full_name', 'name']);
    if (name.isNotEmpty) return name;
    return '${address['first_name'] ?? ''} ${address['last_name'] ?? ''}'
        .trim();
  }

  String _addressText(Map address) => [
        _field(address,
            ['address1', 'address_line1', 'address_line_1', 'address']),
        _field(address, ['address2', 'address_line2', 'address_line_2']),
        [
          address['city'],
          address['state'],
          _field(address, ['postal_code', 'zip_code'])
        ].where((v) => v != null && v.toString().trim().isNotEmpty).join(', '),
        if (_field(address, ['phone']).isNotEmpty) 'Phone: ${address['phone']}',
      ].where((v) => v.isNotEmpty).join('\n');
  @override
  void dispose() {
    _notesController.dispose();
    _razorpayService.dispose();
    _stripeService.dispose();
    super.dispose();
  }

  Future<void> _placeOrder() async {
    if (_quoting ||
        _quoteFailed ||
        _isPlacingOrder ||
        _isLoading ||
        _cartItems.isEmpty ||
        !_hasTotal) return;
    setState(() {
      _isPlacingOrder = true;
    });

    try {
      // Extract required data

      final shippingAddressId = int.tryParse(_address['id'].toString());
      final paymentMethodCode = _payment['code'] as String?;
      final notes = _notesController.text.trim();

      if (shippingAddressId == null) {
        throw Exception('Shipping address is required');
      }
      if (paymentMethodCode == null) {
        throw Exception('Payment method is required');
      }

      // Check if Razorpay payment
      if (paymentMethodCode.toLowerCase() == 'razorpay') {
        await _processRazorpayPayment(
          shippingAddressId: shippingAddressId,
          notes: notes.isNotEmpty ? notes : null,
        );
      } else if (paymentMethodCode.toLowerCase() == 'stripe') {
        await _processStripePayment(
          shippingAddressId: shippingAddressId,
          notes: notes.isNotEmpty ? notes : null,
        );
      } else if (paymentMethodCode.toLowerCase() == 'paypal') {
        await _processPayPalPayment(
          shippingAddressId: shippingAddressId,
          notes: notes.isNotEmpty ? notes : null,
        );
      } else if (paymentMethodCode.toLowerCase() == 'phonepe') {
        await _processPhonePePayment(
          shippingAddressId: shippingAddressId,
          notes: notes.isNotEmpty ? notes : null,
        );
      } else {
        // COD, Bank Transfer, etc.
        await _placeOrderDirect(
          shippingAddressId: shippingAddressId,
          paymentMethod: paymentMethodCode,
          notes: notes.isNotEmpty ? notes : null,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to place order: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
      setState(() {
        _isPlacingOrder = false;
      });
    }
  }

  Future<void> _processRazorpayPayment({
    required int shippingAddressId,
    String? notes,
  }) async {
    try {
      // Step 1: get gateway config for UI branding (name, theme)
      final paymentMethodData =
          await _checkoutService.setPaymentMethod('razorpay');
      final gatewayConfig =
          paymentMethodData['gateway_config'] as Map<String, dynamic>?;
      final businessName = gatewayConfig?['name'] as String? ?? 'AS Mobitech';
      final themeColor = gatewayConfig?['theme_color'] as String? ?? '#3399cc';

      // Step 2: place order first — backend creates internal order + Razorpay order
      final orderResult = await _checkoutService.placeOrder(
        shippingAddressId: shippingAddressId,
        billingAddressId: _billingId,
        paymentMethod: 'razorpay',
        notes: notes,
      );

      final internalOrderId = (orderResult['order_id'] as num?)?.toInt() ??
          (orderResult['id'] as num?)?.toInt();
      final orderNumber = orderResult['order_number'] as String? ??
          '#VX-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
      final razorpayOrderId = orderResult['razorpay_order_id'] as String?;
      final razorpayKey = (orderResult['razorpay_key_id'] as String?) ??
          (gatewayConfig?['key_id'] as String?);

      if (internalOrderId == null) {
        throw Exception('Order creation failed — no order ID returned');
      }
      if (razorpayOrderId == null || razorpayOrderId.isEmpty) {
        throw Exception(
            'Razorpay order not created. Check Razorpay gateway configuration.');
      }
      if (razorpayKey == null || razorpayKey.isEmpty) {
        throw Exception('Razorpay key not found');
      }

      // Step 3: set up callbacks — order already placed, just verify on success
      _razorpayService.onSuccess = (PaymentSuccessResponse response) async {
        try {
          await _checkoutService.verifyPayment(
            orderId: internalOrderId,
            razorpayPaymentId: response.paymentId,
            razorpayOrderId: response.orderId,
            razorpaySignature: response.signature,
          );

          try {
            await _cartService.clearCart();
          } catch (_) {}

          if (mounted) {
            Navigator.pushNamed(
              context,
              '/order-success',
              arguments: {
                'orderNumber': orderNumber,
                'totalAmount': _total,
                'estimatedDelivery': 'To be confirmed',
              },
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Payment verification failed: $e'),
                backgroundColor: Colors.red,
              ),
            );
          }
        } finally {
          if (mounted) {
            setState(() {
              _isPlacingOrder = false;
            });
          }
        }
      };

      _razorpayService.onError = (PaymentFailureResponse response) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content:
                  Text(_razorpayService.getErrorMessage(response.code ?? 0)),
              backgroundColor: Colors.red,
            ),
          );
          setState(() {
            _isPlacingOrder = false;
          });
        }
      };

      _razorpayService.onExternalWallet = (ExternalWalletResponse response) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('External wallet selected: ${response.walletName}'),
            ),
          );
        }
      };

      // Step 4: open Razorpay checkout with the server-created order ID
      final amountInPaise = (_total * 100).round();
      final customerPhone = _address['phone']?.toString() ?? '';
      final customerEmail = _address['email']?.toString() ?? '';

      _razorpayService.openCheckout(
        amount: amountInPaise,
        key: razorpayKey,
        orderId: razorpayOrderId,
        name: businessName,
        description: 'Order Payment',
        prefillContact: customerPhone,
        prefillEmail: customerEmail,
        themeColor: themeColor,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Payment initialization failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() {
          _isPlacingOrder = false;
        });
      }
    }
  }

  Future<void> _processStripePayment({
    required int shippingAddressId,
    String? notes,
  }) async {
    try {
      // First, set the payment method to get gateway configuration
      final paymentMethodData =
          await _checkoutService.setPaymentMethod('stripe');

      final gatewayConfig =
          paymentMethodData['gateway_config'] as Map<String, dynamic>?;

      if (gatewayConfig == null) {
        throw Exception('Gateway configuration not available for Stripe');
      }

      // Try multiple possible key names for publishable key
      final publishableKey = gatewayConfig['publishable_key'] as String? ??
          gatewayConfig['key'] as String? ??
          gatewayConfig['stripe_key'] as String? ??
          gatewayConfig['public_key'] as String?;

      // Try multiple possible key names for client secret
      final clientSecret = gatewayConfig['client_secret'] as String? ??
          gatewayConfig['payment_intent_client_secret'] as String?;

      final merchantName = gatewayConfig['name'] as String? ??
          gatewayConfig['merchant_name'] as String? ??
          'AS Mobitech';

      if (publishableKey == null || publishableKey.isEmpty) {
        throw Exception(
            'Stripe publishable key not found in gateway configuration. Available keys: ${gatewayConfig.keys.join(", ")}');
      }

      if (clientSecret == null || clientSecret.isEmpty) {
        throw Exception(
            'Payment intent client secret not found. Backend must create a Payment Intent and return the client_secret.');
      }

      // Initialize Stripe with publishable key
      await _stripeService.initialize(publishableKey);

      // Small delay to ensure Stripe SDK is fully initialized
      await Future.delayed(const Duration(milliseconds: 300));

      // Setup Stripe callbacks
      _stripeService.onSuccess = (String paymentIntentId) async {
        try {
          // placeOrder first (same pattern as Razorpay/PhonePe)
          final result = await _checkoutService.placeOrder(
            shippingAddressId: shippingAddressId,
            billingAddressId: _billingId,
            paymentMethod: 'stripe',
            notes: notes,
            paymentId: paymentIntentId,
          );

          final internalOrderId = (result['order_id'] as num?)?.toInt() ??
              (result['id'] as num?)?.toInt();
          final orderNumber = result['order_number'] ??
              '#VX-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

          if (internalOrderId != null) {
            await _checkoutService.verifyPayment(
              orderId: internalOrderId,
              paymentIntentId: paymentIntentId,
            );
          }

          try {
            await _cartService.clearCart();
          } catch (_) {}

          if (mounted) {
            Navigator.pushNamed(
              context,
              '/order-success',
              arguments: {
                'orderNumber': orderNumber,
                'totalAmount': _total,
                'estimatedDelivery': 'To be confirmed',
              },
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Order placement failed: $e'),
                backgroundColor: Colors.red,
              ),
            );
          }
        } finally {
          if (mounted) {
            setState(() {
              _isPlacingOrder = false;
            });
          }
        }
      };

      _stripeService.onError = (String errorMessage) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Payment failed: $errorMessage'),
              backgroundColor: Colors.red,
            ),
          );
          setState(() {
            _isPlacingOrder = false;
          });
        }
      };

      _stripeService.onCancelled = () {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Payment cancelled'),
              backgroundColor: Colors.orange,
            ),
          );
          setState(() {
            _isPlacingOrder = false;
          });
        }
      };

      // Present Stripe payment sheet
      // Get billing address from checkout summary
      final billingAddressData = _summary['billing_address'];

      // Determine which address to use for billing
      Map<String, dynamic> addressToUse;

      if (billingAddressData is Map<String, dynamic>) {
        // Check if it's a flag indicating to use shipping address
        final useShippingAddress =
            billingAddressData['use_shipping_address'] == true;

        // Check if billing address has street address (try both field name formats)
        final hasAddress = (billingAddressData['address1']?.toString() ??
                billingAddressData['address_line1']?.toString() ??
                billingAddressData['address_line_1']?.toString() ??
                '')
            .isNotEmpty;

        if (useShippingAddress || !hasAddress) {
          // Backend says to use shipping address OR billing address is incomplete
          addressToUse = _address;
        } else {
          // Use the billing address from checkout summary
          addressToUse = billingAddressData;
        }
      } else {
        // No billing address in summary, use shipping address
        addressToUse = _address;
      }

      // Map the address fields - API uses different field names (address1, address_line1, or address_line_1)
      final customerEmail =
          addressToUse['email']?.toString() ?? _address['email']?.toString();
      final customerName = _company(addressToUse);
      final customerPhone = addressToUse['phone']?.toString();
      final addressLine1 = addressToUse['address1']?.toString() ??
          addressToUse['address_line1']?.toString() ??
          addressToUse['address_line_1']?.toString();
      final addressLine2 = addressToUse['address2']?.toString() ??
          addressToUse['address_line2']?.toString() ??
          addressToUse['address_line_2']?.toString();
      final city = addressToUse['city']?.toString();
      final state = addressToUse['state']?.toString();
      final postalCode = addressToUse['zip_code']?.toString() ??
          addressToUse['postal_code']?.toString() ??
          addressToUse['zipcode']?.toString();
      final country = addressToUse['country']?.toString() ?? 'IN';

      // Validate required fields for Indian regulations
      if (customerName.isEmpty) {
        throw Exception(
            'Customer name is required. Please update your address.');
      }
      if (addressLine1 == null || addressLine1.isEmpty) {
        throw Exception(
            'Street address is required. Please update your address with complete street address.');
      }
      if (city == null || city.isEmpty) {
        throw Exception('City is required. Please update your address.');
      }
      if (postalCode == null || postalCode.isEmpty) {
        throw Exception(
            'Postal/ZIP code is required. Please update your address with postal code.');
      }

      await _stripeService.presentPaymentSheet(
        clientSecret: clientSecret,
        merchantDisplayName: merchantName,
        customerEmail: customerEmail,
        customerName: customerName,
        phone: customerPhone,
        addressLine1: addressLine1,
        addressLine2: addressLine2,
        city: city,
        state: state,
        postalCode: postalCode,
        country: country,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Payment initialization failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() {
          _isPlacingOrder = false;
        });
      }
    }
  }

  Future<void> _processPhonePePayment({
    required int shippingAddressId,
    String? notes,
  }) async {
    try {
      // 1. Set payment method on the session — also returns environment.
      final paymentMethodData =
          await _checkoutService.setPaymentMethod('phonepe');
      final gatewayConfig =
          paymentMethodData['gateway_config'] as Map<String, dynamic>?;
      final envString =
          (gatewayConfig?['environment'] as String?)?.toUpperCase() ?? 'UAT';
      final sdkEnvironment = (envString == 'PRODUCTION')
          ? PhonePeEnvironment.production
          : PhonePeEnvironment.sandbox;

      // 2. Place the order first — the backend creates a PhonePe order linked
      //    to this internal order and returns the authoritative token.
      final orderResult = await _checkoutService.placeOrder(
        shippingAddressId: shippingAddressId,
        billingAddressId: _billingId,
        paymentMethod: 'phonepe',
        notes: notes,
      );

      final internalOrderId = (orderResult['id'] as num?)?.toInt() ??
          (orderResult['order_id'] as num?)?.toInt();

      final merchantId = (orderResult['merchant_id'] as String?) ?? '';
      final orderToken = (orderResult['phonepe_token'] as String?) ?? '';
      final phonePeOrderId = (orderResult['phonepe_order_id'] as String?) ?? '';

      if (merchantId.isEmpty || orderToken.isEmpty || phonePeOrderId.isEmpty) {
        throw Exception('PhonePe credentials missing from placeOrder response. '
            'Please ensure PhonePe is configured in the admin panel.');
      }

      // 3. Initialise the PhonePe SDK.
      await _phonePeService.initialize(
        merchantId: merchantId,
        environment: sdkEnvironment,
        enableLogging: true,
      );

      // 4. Launch the PhonePe payment sheet.
      final phonePeResult = await _phonePeService.startTransaction(
        orderId: phonePeOrderId,
        merchantId: merchantId,
        token: orderToken,
      );

      if (phonePeResult.isCancelled) {
        // Order exists in pending state — user can retry from order history.
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('PhonePe payment was cancelled.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      if (!phonePeResult.isSuccess) {
        throw Exception(
            phonePeResult.errorMessage ?? 'PhonePe payment failed.');
      }

      // 5. Verify payment server-side with the internal order_id.
      if (internalOrderId != null) {
        await _checkoutService.verifyPayment(
          orderId: internalOrderId,
          transactionId: phonePeResult.transactionId,
        );
      }

      // 6. Clear cart (best-effort) and navigate to success.
      try {
        await _cartService.clearCart();
      } catch (_) {}

      final orderNumber = orderResult['order_number'] ??
          '#VX-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

      if (mounted) {
        Navigator.pushNamed(
          context,
          '/order-success',
          arguments: {
            'orderNumber': orderNumber,
            'totalAmount': _total,
            'estimatedDelivery': 'To be confirmed',
          },
        );
      }
    } catch (e) {
      if (mounted) {
        final message = e is MissingPluginException
            ? 'PhonePe SDK is not ready. Please reinstall the app.'
            : 'PhonePe payment failed: $e';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPlacingOrder = false;
        });
      }
    }
  }

  // ─────────────────────────────────────────────────────────── PayPal ──

  Future<void> _processPayPalPayment({
    required int shippingAddressId,
    String? notes,
  }) async {
    try {
      // 1. Place order first — backend creates PayPal Order (v2) and returns
      //    paypal_order_id + approve_url.
      final orderResult = await _checkoutService.placeOrder(
        shippingAddressId: shippingAddressId,
        billingAddressId: _billingId,
        paymentMethod: 'paypal',
        notes: notes,
      );

      final internalOrderId = (orderResult['order_id'] as num?)?.toInt() ??
          (orderResult['id'] as num?)?.toInt();

      final paypalOrderId = orderResult['paypal_order_id'] as String?;
      final approveUrl = orderResult['approve_url'] as String?;

      if (paypalOrderId == null || approveUrl == null) {
        throw Exception('PayPal order details missing from server response. '
            'Please ensure PayPal is configured in the admin panel.');
      }

      // 2. Open PayPal WebView — user logs in and approves payment.
      if (!mounted) return;
      final paypalResult = await _paypalService.launchCheckout(
        context: context,
        approveUrl: approveUrl,
      );

      if (paypalResult.isCancelled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('PayPal payment was cancelled.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      if (!paypalResult.isSuccess) {
        throw Exception(paypalResult.errorMessage ?? 'PayPal payment failed.');
      }

      // 3. Verify payment — backend CAPTURES the PayPal order and marks it paid.
      if (internalOrderId != null) {
        await _checkoutService.verifyPayment(
          orderId: internalOrderId,
          // Prefer the token echoed back by PayPal; fall back to the ID we got
          // from placeOrder (they are the same value).
          paypalOrderId: paypalResult.paypalOrderId?.isNotEmpty == true
              ? paypalResult.paypalOrderId
              : paypalOrderId,
        );
      }

      // 4. Clear cart (best-effort) and navigate to success screen.
      try {
        await _cartService.clearCart();
      } catch (_) {}

      final orderNumber = orderResult['order_number'] ??
          '#VX-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

      if (mounted) {
        Navigator.pushNamed(
          context,
          '/order-success',
          arguments: {
            'orderNumber': orderNumber,
            'totalAmount': _total,
            'estimatedDelivery': 'To be confirmed',
          },
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PayPal payment failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPlacingOrder = false;
        });
      }
    }
  }

  Future<void> _placeOrderDirect({
    required int shippingAddressId,
    required String paymentMethod,
    String? notes,
  }) async {
    try {
      // Set the payment method on the checkout session first (required by backend)
      await _checkoutService.setPaymentMethod(paymentMethod);

      // Place the order via API
      final result = await _checkoutService.placeOrder(
        shippingAddressId: shippingAddressId,
        billingAddressId: _billingId,
        paymentMethod: paymentMethod,
        notes: notes,
      );

      final orderNumber = result['order_number'] ??
          '#VX-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

      // Backend already clears cart items in placeOrder; treat clear as best-effort
      // so a post-order cart call cannot block success navigation.
      try {
        await _cartService.clearCart();
      } catch (_) {}

      // Navigate to success screen
      if (mounted) {
        Navigator.pushNamed(
          context,
          '/order-success',
          arguments: {
            'orderNumber': orderNumber,
            'totalAmount':
                _number(result['grand_total'] ?? result['total']) ?? _total,
            'estimatedDelivery': 'To be confirmed',
          },
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPlacingOrder = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? AppColors.darkText : const Color(0xFF0F172A);

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
      body: Stack(
        children: [
          // Main scrollable content
          CustomScrollView(
            slivers: [
              // App Bar
              SliverAppBar(
                pinned: true,
                surfaceTintColor: Colors.transparent,
                scrolledUnderElevation: 0,
                elevation: 0,
                backgroundColor: isDark
                    ? AppColors.backgroundDark
                    : AppColors.backgroundLight,
                foregroundColor: titleColor,
                iconTheme: IconThemeData(color: titleColor),
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
                title: Text(
                  'Review Order',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: titleColor,
                  ),
                ),
                centerTitle: true,
              ),

              // Content
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 180),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Progress Steps

                      const SizedBox(height: 24),

                      _buildCartItemsSection(isDark),
                      const SizedBox(height: 24),
                      _buildShippingPaymentSection(isDark),
                      const SizedBox(height: 24),
                      _buildOrderNotesSection(isDark),
                      const SizedBox(height: 24),
                      _buildOrderSummarySection(isDark),
                    ],
                  ),
                ),
              ),
            ],
          ),
          _buildBottomBar(),
        ],
      ),
    );
  }

  Widget _buildProgressSteps(bool isDark) {
    return Column(
      children: [
        // Tab Labels
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Shipping',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.primary,
                ),
              ),
              Text(
                'Payment',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.primary,
                ),
              ),
              Text(
                'Review',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),

        // Progress Bar
        Container(
          height: 6,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
            borderRadius: BorderRadius.circular(3),
          ),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: 1.0, // 3/3 progress - completed
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Step indicator
        Text(
          'Step 3 of 3',
          style: TextStyle(
            fontSize: 13,
            color: isDark ? Colors.grey.shade500 : Colors.grey.shade500,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildCartItemsSection(bool isDark) {
    final titleColor = isDark ? AppColors.darkText : const Color(0xFF0F172A);
    final mutedColor =
        isDark ? AppColors.darkTextSecondary : Colors.grey.shade600;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Items in your cart',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: titleColor,
          ),
        ),
        const SizedBox(height: 12),
        if (_isLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20.0),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_cartItems.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Text(
                'No items in cart',
                style: TextStyle(color: mutedColor),
              ),
            ),
          )
        else
          ..._cartItems.map((item) => _buildCartItem(item, isDark)).toList(),
      ],
    );
  }

  Widget _buildCartItem(Map<String, dynamic> item, bool isDark) {
    final product = item['product'] ?? {};
    final productName = product['name'] ?? item['name'] ?? 'Product';
    final productImage = product['image_url'] ?? item['image'] ?? '';
    final quantity = item['quantity'] ?? 1;
    final variant = item['variant'];
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor =
        isDark ? AppColors.darkDivider : const Color(0xFFF1F1F1);
    final titleColor = isDark ? AppColors.darkText : const Color(0xFF0F172A);
    final mutedColor =
        isDark ? AppColors.darkTextSecondary : Colors.grey.shade600;
    final chipBg = isDark ? const Color(0xFF334155) : const Color(0xFFF1F1F1);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 70,
              height: 70,
              color: isDark ? const Color(0xFF334155) : Colors.grey[200],
              child: productImage.isNotEmpty
                  ? Image.network(
                      productImage,
                      fit: BoxFit.cover,
                      width: 70,
                      height: 70,
                      errorBuilder: (_, __, ___) =>
                          Icon(Icons.image, color: mutedColor),
                    )
                  : Icon(Icons.image, color: mutedColor),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  productName,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: titleColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: chipBg,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'Qty: $quantity',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: titleColor,
                        ),
                      ),
                    ),
                    if (variant != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        'Size: ${variant['size'] ?? ''} • ${variant['color'] ?? ''}',
                        style: TextStyle(
                          fontSize: 12,
                          color: mutedColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          StyledPriceText(
            amount: (_number(item['price']) ?? 0) * (_number(quantity) ?? 1),
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
          ),
        ],
      ),
    );
  }

  Widget _buildShippingPaymentSection(bool isDark) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildInfoCard(
              isDark: isDark,
              icon: Icons.location_on,
              title: 'DELIVERY ADDRESS',
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_company(_address)),
                    Text(_addressText(_address)),
                    TextButton(
                        onPressed: _quoting || _isPlacingOrder
                            ? null
                            : () =>
                                _refreshQuote(_payment, changeAddress: true),
                        child: const Text('Change'))
                  ])),
          const SizedBox(height: 16),
          const Text('Payment Method',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ...(widget.paymentMethods.isEmpty
                  ? [_payment]
                  : widget.paymentMethods)
              .whereType<Map>()
              .map((m) => RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  value: '${m['code']}',
                  groupValue: '${_payment['code']}',
                  title: Text(m['code'] == 'cod'
                      ? 'Cash on Delivery'
                      : '${m['name'] ?? m['code']}'),
                  onChanged: _quoting || _isPlacingOrder
                      ? null
                      : (_) => _refreshQuote(Map<String, dynamic>.from(m)))),
          if (_quoting) const LinearProgressIndicator(),
          if (_quoteFailed)
            TextButton(
                onPressed: () => _refreshQuote(_payment, changeAddress: true),
                child: const Text(
                    'Checkout update failed. Select address and retry.')),
        ],
      );

  Widget _buildInfoCard({
    required bool isDark,
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor =
        isDark ? AppColors.darkDivider : const Color(0xFFF1F1F1);
    final labelColor =
        isDark ? AppColors.darkTextSecondary : Colors.grey.shade500;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: labelColor,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: labelColor,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              GestureDetector(
                onTap: () {
                  if (!_isPlacingOrder) Navigator.pop(context);
                },
                child: const Text(
                  'Edit',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(left: 28),
            child: child,
          ),
        ],
      ),
    );
  }

  Widget _buildOrderNotesSection(bool isDark) {
    final titleColor = isDark ? AppColors.darkText : const Color(0xFF0F172A);
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor =
        isDark ? AppColors.darkDivider : const Color(0xFFF1F1F1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Order Notes',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: titleColor,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.2 : 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TextField(
            controller: _notesController,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Add a note to your order (optional)',
              hintStyle: TextStyle(
                color: isDark ? AppColors.darkTextSecondary : Colors.grey[400],
                fontSize: 14,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.all(16),
            ),
            style: TextStyle(
              fontSize: 14,
              color: titleColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOrderSummarySection(bool isDark) {
    final titleColor = isDark ? AppColors.darkText : const Color(0xFF0F172A);
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor =
        isDark ? AppColors.darkDivider : const Color(0xFFF1F1F1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Order Summary',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: titleColor,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.2 : 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              _buildSummaryRow('Subtotal', _subtotal, isDark: isDark),
              const SizedBox(height: 12),
              if (_amount([
                    'shipping_cost',
                    'shipping_amount',
                    'shipping_total',
                    'shipping'
                  ]) !=
                  null)
                _shipping == 0
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Shipping'),
                          Text('FREE',
                              style: TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                              )),
                        ],
                      )
                    : _buildSummaryRow('Shipping', _shipping, isDark: isDark)
              else
                const Text('Shipping charge not supplied by server'),
              const SizedBox(height: 12),
              _buildSummaryRow('Tax (Estimated)', _tax, isDark: isDark),
              const SizedBox(height: 12),
              if (_discount > 0)
                _buildSummaryRow(
                  'Discount',
                  -_discount,
                  isDark: isDark,
                  color: const Color(0xFF10B981),
                ),
              const SizedBox(height: 16),
              Container(
                height: 1,
                color: borderColor,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: titleColor,
                    ),
                  ),
                  StyledPriceText(
                    amount: _total,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: titleColor,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryRow(
    String label,
    double value, {
    required bool isDark,
    Color? color,
  }) {
    final mutedColor =
        isDark ? AppColors.darkTextSecondary : Colors.grey.shade600;
    final valueColor = isDark ? AppColors.darkText : const Color(0xFF0F172A);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: color ?? mutedColor,
            fontWeight: color != null ? FontWeight.w500 : FontWeight.normal,
          ),
        ),
        StyledPriceText(
          amount: value,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: color ?? valueColor,
        ),
      ],
    );
  }

  Widget _buildBottomBar() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          border: Border(
            top: BorderSide(
              color: isDark ? AppColors.darkDivider : const Color(0xFFE2E8F0),
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.3 : 0.1),
              blurRadius: 8,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: (_quoting ||
                      _quoteFailed ||
                      _isPlacingOrder ||
                      _isLoading ||
                      _cartItems.isEmpty ||
                      !_hasTotal)
                  ? null
                  : _placeOrder,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_isPlacingOrder)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  else
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Order Now',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 16),
                          StyledPriceText(
                            amount: _total,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
