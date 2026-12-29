import 'dart:io';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'package:cartxis_app/data/services/app_settings_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cartxis_app/data/services/order_service.dart';
import 'package:intl/intl.dart';

class OrderDetailScreen extends StatefulWidget {
  final int? orderId;
  final String orderNumber, orderDate, orderStatus;
  final double totalAmount;
  const OrderDetailScreen({super.key, this.orderId, required this.orderNumber, required this.orderDate, required this.orderStatus, required this.totalAmount});
  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}
class _OrderDetailScreenState extends State<OrderDetailScreen> {
  bool _invoiceBusy = false;
  Future<void> _invoice(Order order) async {
    if (_invoiceBusy) return;
    setState(() => _invoiceBusy = true);
    try {
      final bytes = await OrderService().downloadInvoice(order.id);
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/invoice-${order.id}.pdf');
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await Share.shareXFiles([XFile(file.path, mimeType: 'application/pdf')],
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invoice unavailable. Please try again later.')));
    } finally {
      if (mounted) setState(() => _invoiceBusy = false);
    }
  }
  Future<Order>? _future;
  int _id = 0;
  Future<Map<String, dynamic>?>? _settings;
  Future<Map<String, dynamic>>? _tracking;
  Future<void> _chat(String phone, String number) async {
    try {
      final uri = Uri.https('wa.me', '/$phone', {'text': 'Hello, I need help with order $number.'});
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to open WhatsApp.')));
  }
  Widget _trackingCard() => FutureBuilder<Map<String, dynamic>>(
    future: _tracking ??= OrderService().trackOrder(_id),
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return _card('Tracking', [const LinearProgressIndicator()]);
      if (snapshot.hasError) return _card('Tracking', [const Text('Tracking unavailable.'), TextButton(onPressed: () => setState(() { _tracking = OrderService().trackOrder(_id); }), child: const Text('Retry'))]);
      final t = orderMap(snapshot.data?['tracking']);
      return _card('Tracking', [
        if (t.isEmpty) const Text('Shipment tracking is not available yet.'),
        for (final entry in {'tracking_number': 'Tracking number', 'carrier': 'Carrier', 'status': 'Shipment status'}.entries)
          if (orderText(t[entry.key]) != null) _row(entry.value, orderText(t[entry.key])!),
        if (orderText(t['estimated_delivery']) != null) _row('Estimated delivery', _date(orderText(t['estimated_delivery'])!)),
      ]);
    });
  Widget _support(Order o) => FutureBuilder<Map<String, dynamic>?>(future: _settings, builder: (context, snapshot) {
    final settings = snapshot.data;
    final enabled = settings?['business_whatsapp_enabled'].toString();
    final phone = (settings?['business_whatsapp'] ?? '').toString().replaceAll(RegExp(r'[^0-9]'), '');
    if ((enabled != '1' && enabled != 'true') || !RegExp(r'^[1-9][0-9]{7,14}$').hasMatch(phone)) return const SizedBox.shrink();
    return _card('Need help?', [OutlinedButton.icon(onPressed: () => _chat(phone, o.orderNumber), icon: const Icon(Icons.chat_outlined), label: const Text('Chat on WhatsApp'))]);
  });
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_future != null) return;
    _id = widget.orderId ?? orderInt(orderMap(ModalRoute.of(context)?.settings.arguments)['orderId']);
    _future = OrderService().getOrderDetail(_id);
    _settings = AppSettingsService().fetchSettings();
  }
  String _money(double? amount, String currency) => amount == null ? 'Unavailable' : '${currency == 'INR' ? '₹' : currency + ' '}${amount.toStringAsFixed(2)}';
  String _date(String raw) { final d = DateTime.tryParse(raw); return d == null ? (raw.isEmpty ? 'Unavailable' : raw) : DateFormat('dd MMM yyyy, hh:mm a').format(d.toLocal()); }
  Widget _card(String title, List<Widget> children) => Card(margin: const EdgeInsets.only(bottom: 16), child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)), const SizedBox(height: 12), ...children])));
  Widget _row(String label, String value) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Text(label)), const SizedBox(width: 12), Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600)))]));
  Widget _address(String title, Map<String,dynamic> a) {
    final name = orderText(a['company'] ?? a['company_name']) ?? orderText(a['full_name']) ?? [orderText(a['first_name']), orderText(a['last_name'])].whereType<String>().join(' ');
    final lines = [name, orderText(a['address_line_1'] ?? a['address1'] ?? a['address_line1']), orderText(a['address_line_2'] ?? a['address2'] ?? a['address_line2']), [orderText(a['city']), orderText(a['state']), orderText(a['postal_code'] ?? a['zip_code'])].whereType<String>().join(', '), orderText(a['phone'])].whereType<String>().where((s) => s.isNotEmpty).toList();
    return _card(title, [Text(lines.isEmpty ? 'Address unavailable' : lines.join('\n'))]);
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Order Details')), body: FutureBuilder<Order>(future: _future, builder: (context, snapshot) {
    if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
    if (snapshot.hasError || !snapshot.hasData) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Unable to load order details.'), TextButton(onPressed: () => setState(() { _future = OrderService().getOrderDetail(_id); }), child: const Text('Retry'))])));
    final o = snapshot.data!;
    final payment = orderMap(o.raw['payment']);
    final method = o.raw['payment_method'] ?? payment['method'];
    final methodText = orderText(method) ?? orderText(orderMap(method)['name'] ?? orderMap(method)['code']);
    return RefreshIndicator(onRefresh: () async { final next = OrderService().getOrderDetail(_id); setState(() { _future = next; _tracking = null; _settings = AppSettingsService().fetchSettings(); }); try { await next; } catch (_) {} }, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
      _card('Order ${o.orderNumber}', [_row('Date', _date(o.createdAt)), _row('Status', o.status.toUpperCase())]),
      _card('Items (${o.itemsCount})', [if (o.items.isEmpty) const Text('Items unavailable'), for (final i in o.items) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(children: [SizedBox(width: 64, height: 64, child: i.productImage == null ? const Icon(Icons.shopping_bag_outlined) : Image.network(i.productImage!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported))), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(i.productName, style: const TextStyle(fontWeight: FontWeight.w600)), Text('Qty: ${i.quantity}'), Text('Unit price: ${_money(orderAmount(i.raw['price'] ?? i.raw['unit_price']), o.currency)}')])), Text(_money(orderAmount(i.raw['subtotal'] ?? i.raw['row_total']) ?? (orderAmount(i.raw['price'] ?? i.raw['unit_price']) == null ? null : i.subtotal), o.currency))]))]),
      _address('Delivery Address', o.address('shipping')),
      _trackingCard(),
      _card('Payment', [_row('Method', methodText ?? 'Unavailable'), _row('Status', orderText(o.raw['payment_status'] ?? payment['status']) ?? 'Unavailable')]),
      _card('Invoice', [OutlinedButton.icon(onPressed: _invoiceBusy ? null : () => _invoice(o), icon: const Icon(Icons.picture_as_pdf), label: Text(_invoiceBusy ? 'Downloading…' : 'Download / Share invoice'))]),
      _support(o),
      _card('Order Summary', [_row('Subtotal', _money(o.amount(['subtotal','sub_total']), o.currency)), _row('Shipping', _money(o.amount(['shipping_amount','shipping_cost','shipping_total','shipping']), o.currency)), _row('Discount', _money(o.amount(['discount_amount','discount_total','discount']), o.currency)), _row('Tax', _money(o.amount(['tax_amount','tax_total','tax']), o.currency)), const Divider(), _row('Grand Total', _money(o.amount(['grand_total','total']), o.currency))]),
    ]));
  }));
}
