import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../cart/cart_screen.dart';
import '../../utils/cart_update_notifier.dart';
import '../../utils/catalog_cart_controller.dart';
import '../../widgets/catalog_quantity_control.dart';
import 'package:cartxis_app/core/constants/app_colors.dart';
import 'package:cartxis_app/data/models/product_model.dart';
import 'package:cartxis_app/data/services/product_service.dart';
import 'package:cartxis_app/data/services/cart_service.dart';
import 'package:cartxis_app/presentation/utils/cart_feedback.dart';
import 'package:cartxis_app/presentation/widgets/price_text.dart';

class ProductDetailScreen extends StatefulWidget {
  final Map<String, dynamic> product;
  const ProductDetailScreen({super.key, required this.product});
  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  final _products = ProductService();
  final _cart = CartService();
  final _catalog = CatalogCartController();
  final _page = PageController();
  ProductModel? _main, _selected;
  List<ProductModel> _related = [];
  bool _loading = true, _adding = false, _relatedLoading = true;
  String? _error, _relatedError;
  int _quantity = 1, _index = 0;

  @override
  void initState() { super.initState(); _load(); _catalog.refresh(); }
  @override
  void dispose() { _page.dispose(); _catalog.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; _relatedLoading = true; _relatedError = null; _related = []; });
    try {
      final id = int.tryParse('${widget.product['id']}');
      if (id == null || id <= 0) throw Exception('Invalid product ID');
      final product = await _products.getProductDetail(id);
      if (!mounted) return;
      setState(() { _main = product; _selected = product; _quantity = product.minimumOrderQuantity; _index = 0; _loading = false; });
      try {
        final related = await _products.getRelatedProducts(id);
        if (!mounted) return;
        setState(() { _related = related.where((p) => p.id != id).toList(); _relatedLoading = false; });
      } catch (_) {
        if (mounted) setState(() { _relatedError = 'Unable to load related products'; _relatedLoading = false; });
      }
    } catch (_) {
      if (mounted) setState(() { _error = 'Unable to load product details. Please try again.'; _loading = false; });
    }
  }

  void _select(ProductModel product) {
    setState(() { _selected = product; _quantity = product.minimumOrderQuantity; _index = 0; });
    if (_page.hasClients) _page.jumpToPage(0);
  }

  Future<void> _add(ProductModel product, int quantity, {bool buyNow = false}) async {
    if (_adding || !product.canPurchase || !product.isValidQuantity(quantity)) return;
    setState(() => _adding = true);
    try {
      if (!await CartFeedback.ensureLoggedIn(context) || !mounted) return;
      final success = await _cart.addToCart(productId: product.id, quantity: quantity);
      if (!success) throw Exception('Unable to add product');
      CartUpdateNotifier.notifyChanged();
      await _catalog.refresh();
      if (!mounted) return;
      if (buyNow) {
        await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (cartContext) => CartScreen(onContinueShopping: () => Navigator.of(cartContext).pop())));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${product.name} added to cart')));
      }
    } catch (e) {
      if (mounted) CartFeedback.showAddError(context, e);
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  List<String> _images(ProductModel product) {
    final urls = <String>[];
    void add(dynamic value) { final url = value?.toString() ?? ''; if (url.isNotEmpty && !urls.contains(url)) urls.add(url); }
    add(product.primaryImage);
    for (final image in product.images) {
      if (image is Map) { add(image['url'] ?? image['path'] ?? image['thumbnail']); }
      else if (image is String) { add(image); }
    }
    return urls;
  }

  Widget _image(String url) => url.isEmpty ? const Center(child: Icon(Icons.image_outlined, size: 48)) : Image.network(url, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, size: 40)));

  @override
  Widget build(BuildContext context) {
    final p = _selected;
    final main = _main;
    return Scaffold(
      appBar: AppBar(title: const Text('Product Details')),
      bottomNavigationBar: !_loading && _error == null && p != null ? SafeArea(child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [Expanded(child: CatalogQuantityControl(product: p, controller: _catalog, explicitModel: true)), const SizedBox(width: 8), Expanded(child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white), onPressed: !_adding && p.canPurchase ? () async { if (_catalog.busy) return; if (_catalog.quantity(p.id) > 0) { await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (cartContext) => CartScreen(onContinueShopping: () => Navigator.of(cartContext).pop()))); await _catalog.refresh(); } else { await _add(p, p.minimumOrderQuantity, buyNow: true); } } : null, child: Text(_adding ? 'Please wait...' : 'Buy Now')))]))) : null,
      body: _loading ? const Center(child: CircularProgressIndicator()) : _error != null || p == null || main == null ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error ?? 'Product unavailable'), TextButton(onPressed: _load, child: const Text('Retry'))])) : _content(main, p),
    );
  }

  String _plainDescription(String value) {
    return value.replaceAll(RegExp(r'<(script|style)\b[^>]*>[\s\S]*?</\1\s*>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<br\s*/?>|</(?:p|div|li|h[1-6])\s*>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ').replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&quot;', '"').trim();
  }

  Widget _content(ProductModel main, ProductModel p) {
    final images = _images(p);
    final max = p.maximumOrderQuantity;
    final models = [main, ...main.variants.where((v) => v.id != main.id)];
    final description = p.description?.trim().isNotEmpty == true ? p.description! : (main.description ?? main.shortDescription ?? '');
    return ListView(padding: const EdgeInsets.all(16), children: [
      Card(clipBehavior: Clip.antiAlias, child: SizedBox(height: (MediaQuery.of(context).size.width - 32).clamp(240.0, 420.0).toDouble(), child: images.isEmpty ? _image('') : PageView.builder(controller: _page, itemCount: images.length, onPageChanged: (i) => setState(() => _index = i), itemBuilder: (_, i) => _image(images[i])))),
      OutlinedButton.icon(onPressed: () async { try { if (await launchUrl(Uri.https('wa.me', '/919949602514', {'text': 'Enquiry about ${p.name} (SKU: ${p.sku})'}), mode: LaunchMode.externalApplication)) return; } catch (_) {} if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to open WhatsApp'))); }, icon: const Icon(Icons.chat_outlined, color: Colors.green), label: const Text('WhatsApp enquiry')),
      if (images.length > 1) Center(child: Text('${_index + 1} / ${images.length}')),
      const SizedBox(height: 16),
      Text(main.name, style: Theme.of(context).textTheme.headlineSmall),
      if (p.id != main.id) Text(p.name, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      Wrap(spacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [StyledPriceText(amount: p.finalPrice, fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.primary), if (p.price > p.finalPrice) StyledPriceText(amount: p.price, fontSize: 16, decoration: TextDecoration.lineThrough)]),
      Text(p.inStock ? 'In Stock' : 'Out of Stock', style: TextStyle(color: p.inStock ? Colors.green : Colors.red)),
      Text('SKU: ${p.sku}'),
      if (models.length > 1) ...[
        const SizedBox(height: 16),
        const Text('Select Model', style: TextStyle(fontWeight: FontWeight.bold)),
        DropdownButtonFormField<int>(value: p.id, isExpanded: true, decoration: const InputDecoration(border: OutlineInputBorder()), items: models.map((v) => DropdownMenuItem<int>(value: v.id, child: Text('${v.id == main.id ? "Main Product" : v.name} - ₹${v.finalPrice.toStringAsFixed(2)}', overflow: TextOverflow.ellipsis))).toList(), onChanged: _adding ? null : (id) { if (id != null) _select(models.firstWhere((v) => v.id == id)); }),
      ],
      const SizedBox(height: 16),
      Text('Minimum order quantity: ${p.minimumOrderQuantity}', style: const TextStyle(fontWeight: FontWeight.bold)),
      if (max != null) Text('Maximum available quantity: $max'),
      if (p.attributes.isNotEmpty || main.attributes.isNotEmpty)
        Card(child: ExpansionTile(initiallyExpanded: true, title: const Text('Specifications'), children: [
          for (final attr in (p.attributes.isNotEmpty ? p.attributes : main.attributes).whereType<Map>())
            if (attr['value'] != null && attr['value'].toString().trim().isNotEmpty)
              ListTile(dense: true, title: Text(attr['name']?.toString() ?? 'Attribute ${attr['attribute_id']}'), subtitle: Text(attr['value'].toString())),
        ])),
      const SizedBox(height: 20),
      if (description.isNotEmpty) Card(child: ExpansionTile(initiallyExpanded: true, title: const Text('Description'), children: [Padding(padding: const EdgeInsets.all(16), child: Text(_plainDescription(description)))])),
      Card(child: ExpansionTile(title: const Text('Shipping Info'), children: const [Padding(padding: EdgeInsets.all(16), child: Text('Available shipping methods and charges are shown at checkout.'))])),
      const SizedBox(height: 16),
      Text('Reviews (${main.reviewsSummary.totalReviews})', style: Theme.of(context).textTheme.titleLarge),
      if (main.reviewsSummary.totalReviews > 0) Text('Average rating: ${main.reviewsSummary.averageRating.toStringAsFixed(1)} / 5') else const Text('No reviews yet'),
      const SizedBox(height: 24),
      Text('Related Products', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      if (_relatedLoading) const Center(child: CircularProgressIndicator()) else if (_relatedError != null) Text(_relatedError!) else if (_related.isEmpty) const Text('No related products available') else GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: _related.length, gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8, mainAxisExtent: 260), itemBuilder: (_, i) {
        final r = _related[i];
        final urls = _images(r);
        void open() { Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductDetailScreen(product: {'id': r.id}))); }
        return Card(clipBehavior: Clip.antiAlias, child: Padding(padding: const EdgeInsets.all(8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: InkWell(onTap: open, child: _image(urls.isEmpty ? '' : urls.first))), Text(r.name, maxLines: 2, overflow: TextOverflow.ellipsis), StyledPriceText(amount: r.finalPrice, fontSize: 15, fontWeight: FontWeight.bold), Text('MOQ: ${r.minimumOrderQuantity}'), OutlinedButton(onPressed: _adding ? null : r.hasVariants ? open : r.canPurchase ? () => _add(r, r.minimumOrderQuantity) : null, child: Text(r.hasVariants ? 'Select Model' : 'ADD'))])));
      }),
      const SizedBox(height: 24),
    ]);
  }
}
