import 'package:flutter/material.dart';
import 'package:cartxis_app/data/services/address_service.dart';
import 'package:cartxis_app/data/services/checkout_service.dart';
import 'add_address_screen.dart';
import 'review_screen.dart';

Future<Map<String, dynamic>?> selectDeliveryAddress(BuildContext context) =>
    showModalBottomSheet<Map<String, dynamic>>(context: context, isScrollControlled: true,
      useSafeArea: true, builder: (_) => const _AddressPicker());

class _AddressPicker extends StatefulWidget {
  const _AddressPicker();
  @override
  State<_AddressPicker> createState() => _AddressPickerState();
}
class _AddressPickerState extends State<_AddressPicker> {
  List<Map<String,dynamic>> addresses = [];
  Map<String,dynamic>? selected;
  bool loading = true;
  String? error;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final result = await AddressService().getAddresses();
      if (!mounted) return;
      setState(() {
        addresses = result.whereType<Map>().map((a) => Map<String,dynamic>.from(a)).where((a) => int.tryParse('${a['id']}') != null).toList();
        selected = addresses.isEmpty ? null : addresses.firstWhere((a) => a['is_default_shipping'] == true || a['is_default_shipping'] == 1, orElse: () => addresses.first);
      });
    } catch (_) { if (mounted) setState(() => error = 'Unable to load addresses.'); }
    finally { if (mounted) setState(() => loading = false); }
  }
  @override
  Widget build(BuildContext context) => SizedBox(height: MediaQuery.sizeOf(context).height * .75,
    child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
      const Text('Select Delivery Address', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      Expanded(child: loading ? const Center(child: CircularProgressIndicator()) : error != null ? Center(child: TextButton(onPressed: load, child: Text('$error Retry'))) : addresses.isEmpty ? const Center(child: Text('Add a delivery address to continue.')) : ListView(children: addresses.map((a) => RadioListTile<int>(value: int.parse('${a['id']}'), groupValue: int.tryParse('${selected?['id']}'), onChanged: (_) => setState(() => selected = a), title: Text('${a['company'] ?? a['full_name'] ?? 'Delivery address'}'), subtitle: Text([a['address_line1'] ?? a['address1'] ?? a['address_line_1'], a['city'], a['state'], a['postal_code'] ?? a['zip_code'], a['phone']].where((v) => v != null && '$v'.trim().isNotEmpty).join(', ')))).toList())),
      OutlinedButton.icon(onPressed: loading ? null : () async { await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AddAddressScreen())); if (mounted) await load(); }, icon: const Icon(Icons.add), label: const Text('Add Address')),
      SizedBox(width: double.infinity, child: FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700), onPressed: loading || error != null || selected == null ? null : () => Navigator.pop(context, selected), child: const Text('Continue'))),
    ])));
}

class CheckoutScreen extends StatefulWidget {
  final Map<String,dynamic> checkoutData;
  const CheckoutScreen({super.key, required this.checkoutData});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}
class _CheckoutScreenState extends State<CheckoutScreen> {
  bool busy = false;
  String? error;
  @override
  void initState() { super.initState(); WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) start(); }); }
  Future<void> start() async {
    if (busy) return;
    setState(() { busy = true; error = null; });
    try {
      final address = await selectDeliveryAddress(context);
      if (!mounted) return;
      if (address == null) { Navigator.pop(context); return; }
      final service = CheckoutService();
      final id = int.parse('${address['id']}');
      await service.setShippingAddress(addressId: id);
      await service.setBillingAddress(addressId: id, useShippingAddress: true);
      final shipping = await service.getShippingMethods();
      final methods = await service.getPaymentMethods();
      if (shipping.isEmpty || methods.isEmpty) throw Exception('Delivery or payment unavailable');
      final method = Map<String,dynamic>.from(methods.firstWhere((m) => m['code'] == 'cod', orElse: () => methods.first));
      final summary = await service.getCheckoutSummary(paymentMethod: '${method['code']}');
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ReviewScreen(checkoutSummary: summary, selectedAddress: address, billingAddressId: id, selectedShippingMethod: Map<String,dynamic>.from(shipping.first), selectedPaymentMethod: method, paymentMethods: methods)));
    } catch (_) { if (mounted) setState(() => error = 'Unable to prepare checkout. Please retry.'); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Checkout')), body: Center(child: busy ? const CircularProgressIndicator() : TextButton(onPressed: start, child: Text(error ?? 'Select Address'))));
}
