import 'package:flutter/material.dart';
import 'package:cartxis_app/data/services/order_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState
    extends State<NotificationsScreen> {
  final OrderService _service = OrderService();

  List<Order> _orders = [];
  bool _loading = true;
  bool _failed = false;
  bool _hasMore = false;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders({bool append = false}) async {
    if (append && (_loading || !_hasMore)) return;

    setState(() {
      _loading = true;
      _failed = false;
    });

    try {
      final page = append ? _page + 1 : 1;
      final result = await _service.getOrders(page: page);

      if (!mounted) return;

      setState(() {
        _orders = append
            ? [..._orders, ...result.orders]
            : result.orders;
        _page = page;
        _hasMore = result.hasMore;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  IconData _statusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'delivered':
      case 'completed':
        return Icons.check_circle_outline;
      case 'shipped':
        return Icons.local_shipping_outlined;
      case 'cancelled':
      case 'canceled':
        return Icons.cancel_outlined;
      case 'processing':
        return Icons.inventory_2_outlined;
      default:
        return Icons.receipt_long_outlined;
    }
  }

  String _statusLabel(String status) {
    final value = status.replaceAll('_', ' ').trim();
    if (value.isEmpty) return 'Unknown';
    return value[0].toUpperCase() + value.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            onPressed: _loading
                ? null
                : () => _loadOrders(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading && _orders.isEmpty
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : RefreshIndicator(
              onRefresh: () => _loadOrders(),
              child: ListView(
                physics:
                    const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Order Updates',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'View the current status of your orders.',
                  ),
                  const SizedBox(height: 16),
                  if (_failed)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            const Text(
                              'Unable to load order updates.',
                            ),
                            TextButton(
                              onPressed: () => _loadOrders(),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (_orders.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 80),
                      child: Column(
                        children: [
                          Icon(
                            Icons.notifications_none,
                            size: 64,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 16),
                          Text('No order updates yet'),
                        ],
                      ),
                    ),
                  ..._orders.map(
                    (order) => Card(
                      margin: const EdgeInsets.only(
                        bottom: 12,
                      ),
                      child: ListTile(
                        contentPadding:
                            const EdgeInsets.all(12),
                        leading: CircleAvatar(
                          backgroundColor:
                              colors.primaryContainer,
                          child: Icon(
                            _statusIcon(order.status),
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                        title: Text(
                          'Order ${order.orderNumber}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          'Current status: '
                          '${_statusLabel(order.status)}',
                        ),
                      ),
                    ),
                  ),
                  if (_hasMore && !_failed)
                    TextButton(
                      onPressed: _loading
                          ? null
                          : () => _loadOrders(append: true),
                      child: Text(
                        _loading ? 'Loading...' : 'Load more',
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}