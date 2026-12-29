import 'package:cartxis_app/core/config/api_config.dart';
import 'package:cartxis_app/core/network/api_client.dart';

Map<String, dynamic> orderMap(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : {};
String? orderText(dynamic v) => v is String || v is num ? (v.toString().trim().isEmpty ? null : v.toString().trim()) : null;
double? orderAmount(dynamic v) => double.tryParse(v?.toString() ?? '');
int orderInt(dynamic v) => int.tryParse(v?.toString() ?? '') ?? 0;
class OrderItem {
  final int id, quantity;
  final String productName;
  final String? productImage;
  final double price, subtotal;
  final Map<String,dynamic> raw;
  const OrderItem({required this.id, required this.productName, this.productImage, required this.quantity, required this.price, required this.subtotal, this.raw = const {}});
  factory OrderItem.fromJson(Map<String,dynamic> j) {
    final p = orderMap(j['product']);
    final images = p['images'];
    final image = images is List && images.isNotEmpty ? orderMap(images.first)['url'] : null;
    final qty = orderInt(j['quantity']);
    final price = orderAmount(j['price'] ?? j['unit_price']) ?? 0;
    return OrderItem(id: orderInt(j['id']), productName: orderText(j['product_name'] ?? j['name'] ?? p['name']) ?? 'Product name unavailable', productImage: orderText(j['product_image'] ?? j['image'] ?? p['image'] ?? image), quantity: qty, price: price, subtotal: orderAmount(j['subtotal'] ?? j['row_total']) ?? price * qty, raw: j);
  }
}
class Order {
  final int id;
  final String orderNumber, status, currency, createdAt;
  final double total;
  final List<OrderItem> items;
  final Map<String,dynamic> raw;
  const Order({required this.id, required this.orderNumber, required this.status, required this.total, required this.currency, required this.createdAt, required this.items, this.raw = const {}});
  factory Order.fromJson(Map<String,dynamic> j) {
    final t = orderMap(j['totals']);
    final items = j['items'];
    return Order(id: orderInt(j['id']), orderNumber: orderText(j['order_number'] ?? j['order_no']) ?? '#${j['id']}', status: orderText(j['status']) ?? 'Unknown', total: orderAmount(t['grand_total'] ?? j['grand_total'] ?? j['total']) ?? 0, currency: orderText(t['currency'] ?? j['currency']) ?? 'INR', createdAt: orderText(j['ordered_at'] ?? j['created_at']) ?? '', items: items is List ? items.whereType<Map>().map((e) => OrderItem.fromJson(orderMap(e))).toList() : [], raw: j);
  }
  int get itemsCount => items.fold(0, (sum, item) => sum + item.quantity);
  double? amount(List<String> keys) {
    final totals = orderMap(raw['totals']);
    for (final key in keys) { final v = orderAmount(totals[key] ?? raw[key]); if (v != null) return v; }
    return null;
  }
  Map<String,dynamic> address(String type) {
    final direct = orderMap(raw['${type}_address']);
    if (direct.isNotEmpty) return direct;
    final addresses = raw['addresses'];
    if (addresses is Map) return orderMap(addresses[type]);
    if (addresses is List) { for (final a in addresses) { final m = orderMap(a); if ((m['type'] ?? m['address_type']) == type) return m; } }
    return {};
  }
}
class OrdersResult {
  final List<Order> orders;
  final bool hasMore;
  const OrdersResult({required this.orders, required this.hasMore});
}
class OrderService {
  final ApiClient _apiClient = ApiClient();
  Future<List<int>> downloadInvoice(int id) {
    if (id <= 0) throw Exception('Invalid order');
    return _apiClient.downloadPdf('${ApiConfig.customerOrderDetail(id)}/invoice');
  }
  Future<OrdersResult> getOrders({String? status, int page = 1}) async {
    final response = await _apiClient.get(ApiConfig.customerOrders, queryParameters: {'page': page.toString(), if (status != null && status.isNotEmpty) 'status': status});
    if (response['success'] != true) throw Exception(response['message'] ?? 'Failed to fetch orders');
    final data = response['data'];
    final m = orderMap(data);
    final rows = data is List ? data : m['orders'] ?? m['data'];
    if (rows is! List) throw Exception('Unexpected orders response');
    final orders = rows.whereType<Map>().map((e) => Order.fromJson(orderMap(e))).toList();
    final meta = {...m, ...orderMap(m['meta']), ...orderMap(response['meta'])};
    final last = orderInt(meta['last_page']);
    return OrdersResult(orders: orders, hasMore: orders.isNotEmpty && (last > 0 ? page < last : true));
  }
  Future<Map<String, dynamic>> trackOrder(int orderId) async {
    if (orderId <= 0) throw Exception('Order ID unavailable');
    final response = await _apiClient.get('${ApiConfig.customerOrderDetail(orderId)}/track');
    if (response['success'] != true) throw Exception('Tracking unavailable');
    return orderMap(response['data']);
  }
  Future<Order> getOrderDetail(int orderId) async {
    if (orderId <= 0) throw Exception('Order ID unavailable');
    final response = await _apiClient.get(ApiConfig.customerOrderDetail(orderId));
    if (response['success'] != true) throw Exception(response['message'] ?? 'Failed to fetch order details');
    final data = orderMap(response['data']);
    final j = data['order'] is Map ? orderMap(data['order']) : data;
    if (j.isEmpty) throw Exception('Order details unavailable');
    return Order.fromJson(j);
  }
}
