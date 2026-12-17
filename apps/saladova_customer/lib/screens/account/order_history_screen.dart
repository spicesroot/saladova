import 'package:flutter/material.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

/// Order History & Order Details screens backed by `GET /orders/my-orders` and `GET /orders/:id`.
class OrderHistoryScreen extends StatefulWidget {
  final SaladovaApiClient apiClient;
  final VoidCallback onStartShopping;

  const OrderHistoryScreen({
    super.key,
    required this.apiClient,
    required this.onStartShopping,
  });

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _orders = [];

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final orders = await widget.apiClient.getCustomerOrders();
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _isLoading = false;
      });
    } on SaladovaApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load your orders right now. Please try again.';
      });
    }
  }

  String _formatDate(dynamic rawDate) {
    if (rawDate == null) return '—';
    final parsed = DateTime.tryParse(rawDate.toString());
    if (parsed == null) return rawDate.toString();
    final local = parsed.toLocal();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }

  double _toDouble(dynamic val) => double.tryParse(val?.toString() ?? '') ?? 0.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pureWhite,
      appBar: AppBar(
        backgroundColor: AppColors.pureWhite,
        surfaceTintColor: AppColors.pureWhite,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: IconButton(
            icon: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                size: 19,
                color: AppColors.darkCharcoal,
              ),
            ),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        title: const Text(
          'Order History',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.darkCharcoal,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: _buildBody(),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.brandPurple),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.cloud_off_rounded,
                  color: AppColors.error,
                  size: 28,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Could Not Load Order History',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkCharcoal,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 20),
              SaladovaPrimaryButton(
                label: 'Retry',
                icon: Icons.refresh_rounded,
                onPressed: _loadOrders,
              ),
            ],
          ),
        ),
      );
    }

    if (_orders.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxWidth: 460),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF8FC),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE9E2F2)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.lavenderLight,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.selectedBorder, width: 1.5),
                  ),
                  child: const Icon(
                    Icons.shopping_bag_outlined,
                    size: 32,
                    color: AppColors.brandPurple,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'No Orders Yet',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkCharcoal,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  "You haven't placed any orders yet. Discover fresh salads, delicious wraps, refreshing smoothies, and natural products.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13.5,
                    height: 1.55,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 24),
                SaladovaPrimaryButton(
                  label: 'Start Shopping',
                  icon: Icons.storefront_outlined,
                  fullWidth: true,
                  onPressed: () {
                    Navigator.of(context).maybePop();
                    widget.onStartShopping();
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadOrders,
      color: AppColors.brandPurple,
      child: ListView.separated(
        padding: const EdgeInsets.all(20),
        itemCount: _orders.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _buildOrderCard(_orders[index]),
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final id = (order['id'] ?? '').toString();
    final orderNumber = (order['orderNumber'] ?? id).toString();
    final status = (order['status'] ?? 'RECEIVED').toString().toUpperCase();
    final createdAt = _formatDate(order['createdAt']);
    final deliveryDate = _formatDate(order['deliveryDate']);
    final total = _toDouble(order['totalAmount']);
    final items = (order['items'] as List<dynamic>?) ?? const [];
    final slot = order['deliverySlot'] is Map<String, dynamic>
        ? order['deliverySlot'] as Map<String, dynamic>
        : null;
    final addr = order['deliveryAddress'] is Map<String, dynamic>
        ? order['deliveryAddress'] as Map<String, dynamic>
        : null;

    final itemNames = items
        .whereType<Map<String, dynamic>>()
        .map((it) {
          final qty = _toDouble(it['quantity']).toInt();
          final name = (it['itemNameSnapshot'] ?? 'Item').toString();
          return '${qty > 0 ? qty : 1}× $name';
        })
        .join(', ');

    final isDelivered = status == 'DELIVERED';
    final isCancelled = status == 'CANCELLED';
    final statusColor = isCancelled
        ? AppColors.error
        : (isDelivered ? const Color(0xFF0F8A43) : AppColors.brandPurple);

    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => OrderDetailScreen(
              apiClient: widget.apiClient,
              orderId: id,
              initialOrderSummary: order,
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.pureWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderSubtle),
          boxShadow: AppShadows.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '#$orderNumber',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Ordered $createdAt',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    status.replaceAll('_', ' '),
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            if (itemNames.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                itemNames,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.darkCharcoal,
                ),
              ),
            ],
            const SizedBox(height: 10),
            const Divider(height: 1, color: AppColors.borderSubtle),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    addr != null
                        ? '${addr['label'] ?? 'Address'} • $deliveryDate${slot != null ? ' (${slot['name']})' : ''}'
                        : 'Delivery: $deliveryDate',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '₹${total.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandPurple,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Detailed order view calling `GET /orders/:id`.
class OrderDetailScreen extends StatefulWidget {
  final SaladovaApiClient apiClient;
  final String orderId;
  final Map<String, dynamic>? initialOrderSummary;

  const OrderDetailScreen({
    super.key,
    required this.apiClient,
    required this.orderId,
    this.initialOrderSummary,
  });

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _order;

  @override
  void initState() {
    super.initState();
    _order = widget.initialOrderSummary;
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final full = await widget.apiClient.getCustomerOrderById(widget.orderId);
      if (!mounted) return;
      setState(() {
        _order = full;
        _isLoading = false;
      });
    } on SaladovaApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Could not load complete order details.';
      });
    }
  }

  double _toDouble(dynamic val) => double.tryParse(val?.toString() ?? '') ?? 0.0;

  String _formatDate(dynamic rawDate) {
    if (rawDate == null) return '—';
    final parsed = DateTime.tryParse(rawDate.toString());
    if (parsed == null) return rawDate.toString();
    final local = parsed.toLocal();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    final orderNumber = (order?['orderNumber'] ?? widget.orderId).toString();

    return Scaffold(
      backgroundColor: AppColors.pureWhite,
      appBar: AppBar(
        backgroundColor: AppColors.pureWhite,
        surfaceTintColor: AppColors.pureWhite,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: IconButton(
            icon: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                size: 19,
                color: AppColors.darkCharcoal,
              ),
            ),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        title: Text(
          'Order #$orderNumber',
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.darkCharcoal,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: _buildBody(),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _order == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.brandPurple),
      );
    }

    if (_errorMessage != null && _order == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13.5,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 16),
              SaladovaPrimaryButton(
                label: 'Retry',
                icon: Icons.refresh_rounded,
                onPressed: _loadDetail,
              ),
            ],
          ),
        ),
      );
    }

    final order = _order!;
    final status = (order['status'] ?? 'RECEIVED').toString().toUpperCase();
    final paymentStatus = (order['paymentStatus'] ?? 'PENDING').toString();
    final paymentMethod = (order['paymentMethod'] ?? '—').toString();
    final items = (order['items'] as List<dynamic>?) ?? const [];
    final addr = order['deliveryAddress'] as Map<String, dynamic>?;
    final slot = order['deliverySlot'] as Map<String, dynamic>?;
    final kitchen = order['kitchen'] as Map<String, dynamic>?;

    final subtotal = _toDouble(order['subtotalAmount']);
    final deliveryFee = _toDouble(order['deliveryFee']);
    final discount = _toDouble(order['discountAmount']);
    final total = _toDouble(order['totalAmount']);

    return RefreshIndicator(
      onRefresh: _loadDetail,
      color: AppColors.brandPurple,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_errorMessage != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: AppColors.error,
                      ),
                    ),
                  ),
                  TextButton(onPressed: _loadDetail, child: const Text('Retry')),
                ],
              ),
            ),

          _sectionCard(
            title: 'ORDER STATUS & SCHEDULE',
            child: Column(
              children: [
                _row('Order Status', status.replaceAll('_', ' '), bold: true),
                _row('Placed On', _formatDate(order['createdAt'])),
                _row('Delivery Date', _formatDate(order['deliveryDate'])),
                if (slot != null)
                  _row(
                    'Delivery Slot',
                    '${slot['name']} (${slot['startTime']} - ${slot['endTime']})',
                  ),
                _row('Payment Status', '$paymentStatus ($paymentMethod)'),
                if (kitchen != null) _row('Kitchen', (kitchen['name'] ?? '').toString()),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (addr != null) ...[
            _sectionCard(
              title: 'DELIVERY ADDRESS',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (addr['label'] ?? 'Address').toString(),
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${addr['flatHouse'] ?? ''}, ${addr['streetLandmark'] ?? ''} - ${addr['postalCode'] ?? ''}',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      color: AppColors.textMuted,
                    ),
                  ),
                  if (addr['contactPhone'] != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Phone: ${addr['contactPhone']}',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          _sectionCard(
            title: 'ITEMS ORDERED',
            child: Column(
              children: items.whereType<Map<String, dynamic>>().map((it) {
                final qty = _toDouble(it['quantity']).toInt();
                final name = (it['itemNameSnapshot'] ?? 'Product').toString();
                final lineTotal = _toDouble(it['totalPriceSnapshot']);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lavenderLight,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${qty > 0 ? qty : 1}x',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.brandPurple,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          name,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                      ),
                      Text(
                        '₹${lineTotal.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),

          _sectionCard(
            title: 'PAYMENT SUMMARY',
            child: Column(
              children: [
                _row('Subtotal', '₹${subtotal.toStringAsFixed(2)}'),
                _row(
                  'Delivery Fee',
                  deliveryFee == 0 ? 'FREE' : '₹${deliveryFee.toStringAsFixed(2)}',
                ),
                if (discount > 0)
                  _row('Discount', '-₹${discount.toStringAsFixed(2)}'),
                const Divider(height: 18, color: AppColors.borderSubtle),
                _row('Order Total', '₹${total.toStringAsFixed(2)}', bold: true),
              ],
            ),
          ),
          if (order['shipmentStatus'] != null ||
              order['courierName'] != null ||
              order['trackingNumber'] != null ||
              (order['returnStatus'] != null &&
                  order['returnStatus'].toString() != 'NONE')) ...[
            const SizedBox(height: 14),
            _sectionCard(
              title: 'SHIPPING & TRACKING',
              child: Column(
                children: [
                  if (order['shipmentStatus'] != null)
                    _row('Shipment Status', order['shipmentStatus'].toString()),
                  if (order['courierName'] != null)
                    _row('Courier', order['courierName'].toString()),
                  if (order['trackingNumber'] != null)
                    _row('AWB / Tracking #', order['trackingNumber'].toString()),
                  if (order['trackingUrl'] != null &&
                      order['trackingUrl'].toString().trim().isNotEmpty)
                    _row('Tracking Link', order['trackingUrl'].toString()),
                  if (order['returnStatus'] != null &&
                      order['returnStatus'].toString() != 'NONE')
                    _row('Return Status', order['returnStatus'].toString()),
                ],
              ),
            ),
          ],
          if (status == 'RECEIVED' || status == 'CONFIRMED') ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () async {
                await widget.apiClient.cancelCustomerOrder(
                  widget.orderId,
                  reason: 'Cancelled by customer',
                );
                await _loadDetail();
              },
              icon: const Icon(Icons.cancel_outlined, color: AppColors.error),
              label: const Text(
                'Cancel Order',
                style: TextStyle(color: AppColors.error),
              ),
            ),
          ],
          if (status == 'DELIVERED' &&
              (order['returnStatus']?.toString() ?? 'NONE') == 'NONE') ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () async {
                await widget.apiClient.requestCustomerReturn(
                  widget.orderId,
                  reason: 'Customer requested return',
                );
                await _loadDetail();
              },
              icon: const Icon(Icons.assignment_return_outlined),
              label: const Text('Request Return'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionCard({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: AppColors.brandPurple,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12.5,
                color: AppColors.textMuted,
              ),
            ),
          ),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: bold ? 14.5 : 12.5,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                color: bold ? AppColors.brandPurple : AppColors.darkCharcoal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
