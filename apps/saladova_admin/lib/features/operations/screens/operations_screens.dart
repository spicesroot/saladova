import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_state_widgets.dart';

num _parseNum(dynamic val) {
  if (val == null) return 0;
  if (val is num) return val;
  return num.tryParse(val.toString()) ?? 0;
}

class CustomersScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const CustomersScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _searchCtrl = TextEditingController();
  List<dynamic> _customers = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(CustomersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await widget.session.apiClient.getCustomers(
        search: _searchCtrl.text,
      );
      if (!mounted) return;
      setState(() {
        _customers = list;
        _isLoading = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    }
  }

  Future<void> _updateStatusDialog(
    String customerId,
    String name,
    String newStatus,
  ) async {
    final reasonController = TextEditingController(
      text: 'Administrative review by Owner/Admin',
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Update Status: $name -> $newStatus'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Provide an audited reason for this status change:'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Reason',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  newStatus == 'BLOCKED' ? AppColors.coral : AppColors.brandPurple,
            ),
            child: const Text('Confirm', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await widget.session.apiClient.updateCustomerStatus(
          customerId,
          newStatus,
          reasonController.text.trim(),
        );
        await _load();
      } on AdminApiException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.coral),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canMutateStatus = widget.session.currentRole?.isOwnerAdmin == true;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Search by Customer Name, Phone, or ID...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                onSubmitted: (_) => _load(),
              ),
            ),
            const SizedBox(width: AppSpacing.space3),
            ElevatedButton(
              onPressed: _load,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandPurple,
                foregroundColor: Colors.white,
              ),
              child: const Text('Search'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.space4),
        Expanded(
          child: _isLoading
              ? const AdminLoadingView(label: 'Loading customer directory...')
              : _error != null
                  ? AdminErrorBanner(message: _error!, onRetry: _load)
                  : _customers.isEmpty
                      ? const AdminEmptyState(
                          icon: Icons.people_outline,
                          title: 'No Customers Found',
                          subtitle: 'Try adjusting your search query.',
                        )
                      : ListView.separated(
                          itemCount: _customers.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final c = _customers[idx] as Map<String, dynamic>;
                            final status = (c['status'] ?? 'ACTIVE').toString();
                            final isBlocked =
                                status == 'BLOCKED' || status == 'SUSPENDED';
                            final name = (c['fullName'] ?? 'Customer').toString();

                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: isBlocked
                                    ? AppColors.coral
                                    : AppColors.lavenderLight,
                                child: Text(
                                  name.isNotEmpty ? name[0].toUpperCase() : 'C',
                                  style: TextStyle(
                                    color: isBlocked
                                        ? Colors.white
                                        : AppColors.brandPurple,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              title: Text(
                                '$name (${c['phone']})',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                'Status: $status | Orders: ${c['totalOrders']} | Subs: ${c['totalSubscriptions']} | ${c['statusReason'] ?? ''}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SaladovaNutritionBadge(text: status),
                                  if (canMutateStatus) ...[
                                    const SizedBox(width: 8),
                                    PopupMenuButton<String>(
                                      onSelected: (newStatus) =>
                                          _updateStatusDialog(
                                        c['id'].toString(),
                                        name,
                                        newStatus,
                                      ),
                                      itemBuilder: (context) => const [
                                        PopupMenuItem(
                                          value: 'ACTIVE',
                                          child: Text('Mark ACTIVE'),
                                        ),
                                        PopupMenuItem(
                                          value: 'SUSPENDED',
                                          child: Text('SUSPEND Customer'),
                                        ),
                                        PopupMenuItem(
                                          value: 'BLOCKED',
                                          child: Text('BLOCK Customer'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
        ),
      ],
    );
  }
}

class OrdersScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const OrdersScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _searchCtrl = TextEditingController();
  List<dynamic> _orders = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(OrdersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await widget.session.apiClient.getOrders(
        search: _searchCtrl.text,
      );
      if (!mounted) return;
      setState(() {
        _orders = list;
        _isLoading = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    }
  }

  Future<void> _changeOrderStatus(String orderId, String newStatus) async {
    try {
      await widget.session.apiClient.updateOrderStatus(orderId, newStatus);
      await _load();
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.coral),
      );
    }
  }

  Future<void> _openOrderDetails(String orderId) async {
    showDialog<void>(
      context: context,
      builder: (ctx) => FutureBuilder<Map<String, dynamic>>(
        future: widget.session.apiClient.getOrderDetail(orderId),
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const AlertDialog(
              content: SizedBox(
                width: 420,
                height: 160,
                child: AdminLoadingView(label: 'Loading order details...'),
              ),
            );
          }
          if (snap.hasError) {
            return AlertDialog(
              title: const Text('Order Details'),
              content: Text('Failed to load order: ${snap.error}'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Close'),
                ),
              ],
            );
          }
          final order = snap.data ?? {};
          final items = (order['items'] as List<dynamic>? ?? [])
              .cast<Map<String, dynamic>>();
          return AlertDialog(
            title: Text('Order ${order['orderNumber'] ?? ''}'),
            content: SizedBox(
              width: 560,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Customer: ${order['customer']?['fullName'] ?? '-'} (${order['customer']?['phone'] ?? '-'})',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Status: ${order['status']} · Total: ₹${order['totalAmount']} · Payment: ${order['paymentStatus']}',
                      style: const TextStyle(fontSize: 13),
                    ),
                    const Divider(height: 20),
                    const Text(
                      'Order Items',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    ...items.map((item) {
                      final cfg = item['customConfiguration'];
                      final isByos = cfg is Map &&
                          (cfg['type'] == 'BYOS' ||
                              cfg['itemizedSummary'] is List);
                      final summary = isByos
                          ? (cfg['itemizedSummary'] as List<dynamic>? ?? [])
                          : const [];
                      return Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.borderSubtle),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${item['itemNameSnapshot']} × ${item['quantity']} (${item['unitSnapshot']}) — ₹${item['totalPriceSnapshot']}',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            if (isByos) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Custom BYOS Bowl · Base: ₹${cfg['baseSaladPrice'] ?? '-'} · Extras: ₹${cfg['extraIngredientsPrice'] ?? 0} · Weight: ${cfg['totalWeightGrams'] ?? '-'}g',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.brandPurple,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              ...summary.map((ing) => Text(
                                    '• [${ing['category'] ?? ''}] ${ing['name'] ?? ''} × ${ing['portions']} (${ing['weightGrams'] ?? ''}${ing['unitOfMeasure'] ?? 'g'}) — +₹${ing['extraPrice'] ?? 0}',
                                    style: const TextStyle(fontSize: 12),
                                  )),
                            ],
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Search orders by Order # or Customer phone...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                onSubmitted: (_) => _load(),
              ),
            ),
            const SizedBox(width: AppSpacing.space3),
            ElevatedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Load Orders'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandPurple,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.space4),
        Expanded(
          child: _isLoading
              ? const AdminLoadingView(label: 'Loading orders queue...')
              : _error != null
                  ? AdminErrorBanner(message: _error!, onRetry: _load)
                  : _orders.isEmpty
                      ? const AdminEmptyState(
                          icon: Icons.shopping_bag_outlined,
                          title: 'No Orders Found',
                          subtitle: 'Orders matching your filters will appear here.',
                        )
                      : ListView.separated(
                          itemCount: _orders.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final o = _orders[idx] as Map<String, dynamic>;
                            return ListTile(
                              onTap: () => _openOrderDetails(o['id'].toString()),
                              leading: const Icon(
                                Icons.lunch_dining_outlined,
                                color: AppColors.brandPurple,
                              ),
                              title: Text(
                                '${o['orderNumber']} — ₹${o['totalAmount']}',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                'Customer: ${o['customerName']} (${o['customerPhone']}) | Slot: ${o['deliverySlot']} | Date: ${o['deliveryDate']}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SaladovaNutritionBadge(
                                    text: (o['status'] ?? 'RECEIVED').toString(),
                                  ),
                                  const SizedBox(width: 8),
                                  PopupMenuButton<String>(
                                    onSelected: (newStatus) => _changeOrderStatus(
                                      o['id'].toString(),
                                      newStatus,
                                    ),
                                    itemBuilder: (context) => const [
                                      PopupMenuItem(
                                        value: 'CONFIRMED',
                                        child: Text('Confirm Order (Reserve Stock)'),
                                      ),
                                      PopupMenuItem(
                                        value: 'PREPARING',
                                        child: Text('Mark PREPARING'),
                                      ),
                                      PopupMenuItem(
                                        value: 'READY_FOR_DISPATCH',
                                        child: Text('Ready for Dispatch'),
                                      ),
                                      PopupMenuItem(
                                        value: 'DISPATCHED',
                                        child: Text('Mark DISPATCHED'),
                                      ),
                                      PopupMenuItem(
                                        value: 'DELIVERED',
                                        child: Text('Mark DELIVERED (Consume Stock)'),
                                      ),
                                      PopupMenuItem(
                                        value: 'CANCELLED',
                                        child: Text('Cancel Order (Release Stock)'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
        ),
      ],
    );
  }
}

class KitchenScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const KitchenScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<KitchenScreen> createState() => _KitchenScreenState();
}

class _KitchenScreenState extends State<KitchenScreen> {
  List<dynamic> _queue = [];
  List<dynamic> _batches = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(KitchenScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final api = widget.session.apiClient;
      final res = await Future.wait<dynamic>([
        api.getKitchenQueue(),
        api.getKitchenBatches(),
      ]);
      if (!mounted) return;
      final q = res[0] as Map<String, dynamic>;
      setState(() {
        _queue = (q['orders'] as List<dynamic>?) ?? [];
        _batches = res[1] as List<dynamic>;
        _isLoading = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    }
  }

  Future<void> _generateBatchDialog() async {
    try {
      final slots = await widget.session.apiClient.getDeliverySlots();
      if (!mounted || slots.isEmpty) return;
      String selectedSlot = slots[0]['id'].toString();
      final todayStr = DateTime.now().toIso8601String().split('T')[0];

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('Generate Preparation Batch'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Date: $todayStr'),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedSlot,
                  decoration: const InputDecoration(
                    labelText: 'Delivery Slot',
                    border: OutlineInputBorder(),
                  ),
                  items: slots
                      .map<DropdownMenuItem<String>>(
                        (s) => DropdownMenuItem(
                          value: s['id'].toString(),
                          child: Text(s['name'].toString()),
                        ),
                      )
                      .toList(),
                  onChanged: (val) => setDialogState(() => selectedSlot = val!),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandPurple,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Generate'),
              ),
            ],
          ),
        ),
      );
      if (confirmed == true) {
        await widget.session.apiClient.generateKitchenBatch(todayStr, selectedSlot);
        await _load();
      }
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.coral),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _batches.isEmpty && _queue.isEmpty) {
      return const AdminLoadingView(label: 'Loading kitchen preparation queue...');
    }
    if (_error != null) {
      return AdminErrorBanner(message: _error!, onRetry: _load);
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Kitchen Live Preparation Queue', style: AppTypography.heading3),
              ElevatedButton.icon(
                onPressed: _generateBatchDialog,
                icon: const Icon(Icons.playlist_add_check, size: 16),
                label: const Text('Generate Preparation Batch'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandPurple,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          Text(
            'Generated Daily Batches (${_batches.length})',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),
          if (_batches.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('No batches generated for today.'),
            )
          else
            ..._batches.map((b) {
              final batch = b as Map<String, dynamic>;
              return Card(
                elevation: 0,
                color: AppColors.lavenderLight,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(
                    'Batch #${batch['id'].toString().substring(0, 8)} — Slot: ${batch['deliverySlot']?['name'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    'Portions: ${batch['totalPortions']} | Status: ${batch['status']} | Date: ${batch['batchDate']}',
                  ),
                  trailing: DropdownButton<String>(
                    value: batch['status']?.toString(),
                    items: const [
                      'PLANNED',
                      'IN_PREPARATION',
                      'COMPLETED',
                      'CANCELLED',
                    ]
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (val) async {
                      if (val == null) return;
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        await widget.session.apiClient.updateBatchStatus(
                          batch['id'].toString(),
                          val,
                        );
                        await _load();
                      } on AdminApiException catch (e) {
                        if (!mounted) return;
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(e.message),
                            backgroundColor: AppColors.coral,
                          ),
                        );
                      }
                    },
                  ),
                ),
              );
            }),
          const SizedBox(height: AppSpacing.space6),
          Text(
            'Individual Queue Items (${_queue.length})',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),
          if (_queue.isEmpty)
            const AdminEmptyState(
              icon: Icons.soup_kitchen_outlined,
              title: 'Queue Clear',
              subtitle: 'No pending orders in today kitchen queue.',
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _queue.length,
              itemBuilder: (ctx, idx) {
                final item = _queue[idx] as Map<String, dynamic>;
                return Card(
                  elevation: 0,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    side: const BorderSide(color: AppColors.borderSubtle),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    title: Text('Order #${item['orderNumber']} — ${item['slot']}'),
                    subtitle: Text('Address: ${item['address']}'),
                    trailing: SaladovaNutritionBadge(
                      text: (item['status'] ?? '').toString(),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class InventoryScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const InventoryScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  List<dynamic> _items = [];
  Map<String, dynamic> _valuation = {};
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(InventoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final api = widget.session.apiClient;
      final res = await Future.wait<dynamic>([
        api.getInventoryItems(),
        api.getInventoryValuation(),
      ]);
      if (!mounted) return;
      setState(() {
        _items = res[0] as List<dynamic>;
        _valuation = res[1] as Map<String, dynamic>;
        _isLoading = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    }
  }

  Future<void> _manualAdjustmentDialog() async {
    if (_items.isEmpty) return;
    String selectedItem = _items[0]['id'].toString();
    String movementType = 'STOCK_ADJUSTMENT';
    final qtyController = TextEditingController(text: '100');
    final reasonController = TextEditingController(
      text: 'Routine stock count reconciliation',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Manual Stock Adjustment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selectedItem,
                decoration: const InputDecoration(
                  labelText: 'Item',
                  border: OutlineInputBorder(),
                ),
                items: _items
                    .map<DropdownMenuItem<String>>(
                      (it) => DropdownMenuItem(
                        value: it['id'].toString(),
                        child: Text('${it['name']} (${it['sku']})'),
                      ),
                    )
                    .toList(),
                onChanged: (val) => setDialogState(() => selectedItem = val!),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: movementType,
                decoration: const InputDecoration(
                  labelText: 'Operation Type',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  'STOCK_ADJUSTMENT',
                  'STOCK_WASTAGE',
                  'STOCK_EXPIRY',
                  'STOCK_CORRECTION',
                ]
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (val) => setDialogState(() => movementType = val!),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: qtyController,
                decoration: const InputDecoration(
                  labelText: 'Quantity Delta (+/-)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonController,
                decoration: const InputDecoration(
                  labelText: 'Audited Reason',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandPurple,
                foregroundColor: Colors.white,
              ),
              child: const Text('Save Adjustment'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      try {
        await widget.session.apiClient.adjustInventoryStock({
          'inventoryItemId': selectedItem,
          'movementType': movementType,
          'quantityDelta': double.tryParse(qtyController.text) ?? 0.0,
          'reason': reasonController.text,
        });
        await _load();
      } on AdminApiException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.coral),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _items.isEmpty) {
      return const AdminLoadingView(label: 'Loading inventory valuation & stock...');
    }
    if (_error != null) {
      return AdminErrorBanner(message: _error!, onRetry: _load);
    }

    final totalVal = _valuation['totalStockValuation'] ?? 0;
    final lowStock = _valuation['lowStockCount'] ?? 0;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.space4,
            runSpacing: AppSpacing.space3,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SaladovaLavenderBadge(text: 'Valuation: ₹$totalVal'),
              SaladovaNutritionBadge(text: 'Low Stock Alerts: $lowStock'),
              ElevatedButton.icon(
                onPressed: _items.isEmpty ? null : _manualAdjustmentDialog,
                icon: const Icon(Icons.tune, size: 16),
                label: const Text('Manual Stock Adjustment'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandPurple,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space5),
          Text(
            'Tracked Stock Items (${_items.length})',
            style: AppTypography.heading3,
          ),
          const SizedBox(height: AppSpacing.space3),
          if (_items.isEmpty)
            const AdminEmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'No Inventory Items',
              subtitle: 'No inventory SKUs are configured yet.',
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('SKU')),
                  DataColumn(label: Text('Item Name')),
                  DataColumn(label: Text('Category')),
                  DataColumn(label: Text('Current Stock')),
                  DataColumn(label: Text('Reserved')),
                  DataColumn(label: Text('Available')),
                  DataColumn(label: Text('Unit Cost')),
                  DataColumn(label: Text('Status')),
                ],
                rows: _items.map<DataRow>((raw) {
                  final it = raw as Map<String, dynamic>;
                  final avail = _parseNum(it['availableStock']);
                  final reorder = _parseNum(it['reorderLevel']);
                  final isLow = avail <= reorder;
                  return DataRow(
                    cells: [
                      DataCell(Text((it['sku'] ?? '').toString())),
                      DataCell(
                        Text(
                          (it['name'] ?? '').toString(),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      DataCell(Text((it['category'] ?? '').toString())),
                      DataCell(Text('${it['currentStock']} ${it['unitOfMeasure']}')),
                      DataCell(Text('${it['reservedStock']} ${it['unitOfMeasure']}')),
                      DataCell(
                        Text(
                          '${it['availableStock']} ${it['unitOfMeasure']}',
                          style: TextStyle(
                            color: isLow ? AppColors.coral : Colors.black,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      DataCell(Text('₹${it['unitCost']}')),
                      DataCell(
                        SaladovaNutritionBadge(
                          text: isLow ? 'LOW STOCK' : 'OPTIMAL',
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}

class SuppliersScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const SuppliersScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  List<dynamic> _suppliers = [];
  List<dynamic> _purchaseOrders = [];
  List<dynamic> _inventoryItems = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(SuppliersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final api = widget.session.apiClient;
      final res = await Future.wait<dynamic>([
        api.getSuppliers(),
        api.getPurchaseOrders(),
        api.getInventoryItems(),
      ]);
      if (!mounted) return;
      setState(() {
        _suppliers = res[0] as List<dynamic>;
        _purchaseOrders = res[1] as List<dynamic>;
        _inventoryItems = res[2] as List<dynamic>;
        _isLoading = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    }
  }

  Future<void> _createPoDialog() async {
    if (_suppliers.isEmpty || _inventoryItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Need at least one active supplier and inventory item.'),
        ),
      );
      return;
    }
    String selectedSup = _suppliers[0]['id'].toString();
    String selectedInv = _inventoryItems[0]['id'].toString();
    final qtyCtrl = TextEditingController(text: '1000');
    final costCtrl = TextEditingController(text: '0.50');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Draft Purchase Order'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selectedSup,
                decoration: const InputDecoration(
                  labelText: 'Supplier',
                  border: OutlineInputBorder(),
                ),
                items: _suppliers
                    .map<DropdownMenuItem<String>>(
                      (s) => DropdownMenuItem(
                        value: s['id'].toString(),
                        child: Text(s['name'].toString()),
                      ),
                    )
                    .toList(),
                onChanged: (val) => setDialogState(() => selectedSup = val!),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: selectedInv,
                decoration: const InputDecoration(
                  labelText: 'Item',
                  border: OutlineInputBorder(),
                ),
                items: _inventoryItems
                    .map<DropdownMenuItem<String>>(
                      (i) => DropdownMenuItem(
                        value: i['id'].toString(),
                        child: Text('${i['name']} (${i['unitOfMeasure']})'),
                      ),
                    )
                    .toList(),
                onChanged: (val) => setDialogState(() => selectedInv = val!),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: qtyCtrl,
                decoration: const InputDecoration(
                  labelText: 'Ordered Quantity',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: costCtrl,
                decoration: const InputDecoration(
                  labelText: 'Unit Cost (₹)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandPurple,
                foregroundColor: Colors.white,
              ),
              child: const Text('Submit PO'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      final inv = _inventoryItems.cast<Map<String, dynamic>>().firstWhere(
            (x) => x['id'].toString() == selectedInv,
            orElse: () => {'unitOfMeasure': 'g'},
          );
      try {
        await widget.session.apiClient.createPurchaseOrder({
          'supplierId': selectedSup,
          'items': [
            {
              'inventoryItemId': selectedInv,
              'orderedQuantity': double.tryParse(qtyCtrl.text) ?? 1000.0,
              'unitOfMeasure': (inv['unitOfMeasure'] ?? 'g').toString(),
              'unitCost': double.tryParse(costCtrl.text) ?? 0.5,
            }
          ],
        });
        await _load();
      } on AdminApiException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.coral),
        );
      }
    }
  }

  Future<void> _receivePoStockDialog(Map<String, dynamic> po) async {
    final items = po['items'] as List<dynamic>? ?? [];
    if (items.isEmpty) return;
    final poItem = items[0] as Map<String, dynamic>;
    final remaining = _parseNum(poItem['orderedQuantity']) -
        _parseNum(poItem['receivedQuantity']);
    final qtyCtrl = TextEditingController(text: remaining.toString());

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Receive Stock for ${po['poNumber']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Item: ${poItem['inventoryItem']?['name']}'),
            Text(
              'Ordered: ${poItem['orderedQuantity']} | Already Received: ${poItem['receivedQuantity']}',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: qtyCtrl,
              decoration: const InputDecoration(
                labelText: 'Receiving Quantity Now',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brandPurple,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm Receipt'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await widget.session.apiClient.receivePurchaseOrderStock(
          po['id'].toString(),
          {
            'receivedItems': [
              {
                'purchaseOrderItemId': poItem['id'],
                'receivedQuantity': double.tryParse(qtyCtrl.text) ?? 0.0,
                'batchNumber':
                    'BATCH-REC-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
              }
            ],
          },
        );
        await _load();
      } on AdminApiException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.coral),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _purchaseOrders.isEmpty && _suppliers.isEmpty) {
      return const AdminLoadingView(label: 'Loading suppliers & purchase orders...');
    }
    if (_error != null) {
      return AdminErrorBanner(message: _error!, onRetry: _load);
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Purchase Orders (${_purchaseOrders.length})',
                style: AppTypography.heading3,
              ),
              ElevatedButton.icon(
                onPressed: _createPoDialog,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('New Purchase Order'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandPurple,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space3),
          ..._purchaseOrders.map((raw) {
            final po = raw as Map<String, dynamic>;
            final st = (po['status'] ?? '').toString();
            return Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: AppColors.borderSubtle),
                borderRadius: BorderRadius.circular(8),
              ),
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  '${po['poNumber']} — Supplier: ${po['supplier']?['name']} — ₹${po['totalAmount']}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  'Status: $st | Items: ${(po['items'] as List?)?.length ?? 0} | Date: ${po['createdAt']}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SaladovaNutritionBadge(text: st),
                    const SizedBox(width: 8),
                    if (st == 'PENDING_APPROVAL')
                      ElevatedButton(
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            await widget.session.apiClient
                                .approvePurchaseOrder(po['id'].toString());
                            await _load();
                          } on AdminApiException catch (e) {
                            if (!mounted) return;
                            messenger.showSnackBar(
                              SnackBar(content: Text(e.message)),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.electricLime,
                          foregroundColor: AppColors.darkCharcoal,
                        ),
                        child: const Text('Approve PO'),
                      )
                    else if (st == 'APPROVED' ||
                        st == 'ORDERED' ||
                        st == 'PARTIALLY_RECEIVED')
                      ElevatedButton(
                        onPressed: () => _receivePoStockDialog(po),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.brandPurple,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Receive Stock'),
                      ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: AppSpacing.space6),
          Text(
            'Approved Produce & Packaging Suppliers (${_suppliers.length})',
            style: AppTypography.heading3,
          ),
          const SizedBox(height: AppSpacing.space3),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Code')),
                DataColumn(label: Text('Supplier Name')),
                DataColumn(label: Text('Contact')),
                DataColumn(label: Text('Phone')),
                DataColumn(label: Text('Terms')),
              ],
              rows: _suppliers
                  .map<DataRow>(
                    (s) => DataRow(
                      cells: [
                        DataCell(Text((s['code'] ?? '').toString())),
                        DataCell(
                          Text(
                            (s['name'] ?? '').toString(),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataCell(Text((s['contactPerson'] ?? '').toString())),
                        DataCell(Text((s['phone'] ?? '').toString())),
                        DataCell(Text((s['paymentTerms'] ?? '').toString())),
                      ],
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class DeliveryScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const DeliveryScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<DeliveryScreen> createState() => _DeliveryScreenState();
}

class _DeliveryScreenState extends State<DeliveryScreen> {
  Map<String, dynamic> _dashboard = {};
  List<dynamic> _personnel = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(DeliveryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final api = widget.session.apiClient;
      final res = await Future.wait<dynamic>([
        api.getDeliveryDashboard(),
        api.getDeliveryPersonnel(),
      ]);
      if (!mounted) return;
      setState(() {
        _dashboard = res[0] as Map<String, dynamic>;
        _personnel = res[1] as List<dynamic>;
        _isLoading = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _personnel.isEmpty && _dashboard.isEmpty) {
      return const AdminLoadingView(label: 'Loading delivery fleet status...');
    }
    if (_error != null) {
      return AdminErrorBanner(message: _error!, onRetry: _load);
    }

    final m = _dashboard['metrics'] as Map<String, dynamic>? ?? {};

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.space4,
            runSpacing: AppSpacing.space3,
            children: [
              SaladovaLavenderBadge(text: 'Active Agents: ${_personnel.length}'),
              SaladovaNutritionBadge(
                text: 'Ready For Dispatch: ${m['readyOrders'] ?? 0}',
              ),
              SaladovaNutritionBadge(
                text: 'Out For Delivery: ${m['outForDelivery'] ?? 0}',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space5),
          Text(
            'Registered Delivery Executives (${_personnel.length})',
            style: AppTypography.heading3,
          ),
          const SizedBox(height: AppSpacing.space3),
          if (_personnel.isEmpty)
            const AdminEmptyState(
              icon: Icons.two_wheeler_outlined,
              title: 'No Delivery Personnel Registered',
              subtitle: 'Delivery personnel records will appear once added.',
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Agent ID')),
                  DataColumn(label: Text('Name')),
                  DataColumn(label: Text('Phone')),
                  DataColumn(label: Text('Vehicle')),
                  DataColumn(label: Text('Active Deliveries')),
                  DataColumn(label: Text('Status')),
                ],
                rows: _personnel
                    .map<DataRow>(
                      (p) => DataRow(
                        cells: [
                          DataCell(Text((p['agentId'] ?? '').toString())),
                          DataCell(
                            Text(
                              (p['name'] ?? '').toString(),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          DataCell(Text((p['phone'] ?? '').toString())),
                          DataCell(Text((p['vehicleType'] ?? 'EV_SCOOTER').toString())),
                          DataCell(Text('${p['currentDeliveriesCount'] ?? 0}')),
                          DataCell(
                            SaladovaNutritionBadge(
                              text: p['isActive'] == true ? 'ACTIVE' : 'OFFLINE',
                            ),
                          ),
                        ],
                      ),
                    )
                    .toList(),
              ),
            ),
        ],
      ),
    );
  }
}

class SubscriptionsScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const SubscriptionsScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends State<SubscriptionsScreen> {
  List<dynamic> _subscriptions = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(SubscriptionsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await widget.session.apiClient.getSubscriptions();
      if (!mounted) return;
      setState(() {
        _subscriptions = list;
        _isLoading = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _subscriptions.isEmpty) {
      return const AdminLoadingView(label: 'Loading subscription roster...');
    }
    if (_error != null) {
      return AdminErrorBanner(message: _error!, onRetry: _load);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Subscriber Roster & Payment Verification (${_subscriptions.length})',
          style: AppTypography.heading3,
        ),
        const SizedBox(height: AppSpacing.space4),
        Expanded(
          child: _subscriptions.isEmpty
              ? const AdminEmptyState(
                  icon: Icons.calendar_month_outlined,
                  title: 'No Subscriptions Found',
                  subtitle: 'Customer subscriptions will appear here.',
                )
              : ListView.separated(
                  itemCount: _subscriptions.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (ctx, idx) {
                    final sub = _subscriptions[idx] as Map<String, dynamic>;
                    final isPending = sub['paymentStatus'] == 'PENDING';
                    return ListTile(
                      leading: const Icon(Icons.stars, color: AppColors.brandPurple),
                      title: Text(
                        '${sub['subscriptionNumber']} — ${sub['plan']?['name']}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Customer: ${sub['customer']?['fullName']} (${sub['customer']?['phone']}) | Status: ${sub['status']} | Prepaid: ₹${sub['prepaidAmount']}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SaladovaNutritionBadge(
                            text: (sub['paymentStatus'] ?? '').toString(),
                          ),
                          if (isPending) ...[
                            const SizedBox(width: 8),
                            ElevatedButton(
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  await widget.session.apiClient
                                      .activateSubscription(sub['id'].toString());
                                  await _load();
                                } on AdminApiException catch (e) {
                                  if (!mounted) return;
                                  messenger.showSnackBar(
                                    SnackBar(content: Text(e.message)),
                                  );
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.electricLime,
                                foregroundColor: AppColors.darkCharcoal,
                              ),
                              child: const Text('Verify & Activate'),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class ReportsScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const ReportsScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  Map<String, dynamic> _sales = {};
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ReportsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final rep = await widget.session.apiClient.getSalesReports();
      if (!mounted) return;
      setState(() {
        _sales = rep;
        _isLoading = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _sales.isEmpty) {
      return const AdminLoadingView(label: 'Loading sales reports...');
    }
    if (_error != null) {
      return AdminErrorBanner(message: _error!, onRetry: _load);
    }
    final s = _sales['summary'] as Map<String, dynamic>? ?? {};

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Operational Analytics & Sales Reports', style: AppTypography.heading3),
              OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Refresh Report'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          Wrap(
            spacing: AppSpacing.space4,
            runSpacing: AppSpacing.space4,
            children: [
              _statBox('Gross Revenue', '₹${s['totalRevenue'] ?? 0}'),
              _statBox('Booked Pipeline', '₹${s['bookedRevenue'] ?? 0}'),
              _statBox('Discounts Absorbed', '₹${s['totalDiscounts'] ?? 0}'),
              _statBox('Estimated GST (5%)', '₹${s['estimatedGst'] ?? 0}'),
              _statBox('Average Order Value', '₹${s['averageOrderValue'] ?? 0}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statBox(String label, String val) {
    return Container(
      width: 220,
      padding: const EdgeInsets.all(AppSpacing.space4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 6),
          Text(val, style: AppTypography.heading2),
        ],
      ),
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const NotificationsScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<dynamic> _templates = [];
  List<dynamic> _logs = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(NotificationsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final api = widget.session.apiClient;
      final res = await Future.wait<dynamic>([
        api.getNotificationTemplates(),
        api.getNotificationLogs(),
      ]);
      if (!mounted) return;
      setState(() {
        _templates = res[0] as List<dynamic>;
        _logs = res[1] as List<dynamic>;
        _isLoading = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _templates.isEmpty && _logs.isEmpty) {
      return const AdminLoadingView(label: 'Loading notification templates & logs...');
    }
    if (_error != null) {
      return AdminErrorBanner(message: _error!, onRetry: _load);
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Configured Notification Event Templates (${_templates.length})',
            style: AppTypography.heading3,
          ),
          const SizedBox(height: AppSpacing.space3),
          ..._templates.map((raw) {
            final t = raw as Map<String, dynamic>;
            return Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: AppColors.borderSubtle),
                borderRadius: BorderRadius.circular(8),
              ),
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                title: Text(
                  (t['eventCode'] ?? '').toString(),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                subtitle: Text(
                  (t['bodyTemplate'] ?? '').toString(),
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: SaladovaNutritionBadge(
                  text: (t['channel'] ?? 'SMS').toString(),
                ),
              ),
            );
          }),
          const SizedBox(height: AppSpacing.space6),
          Text(
            'Recent Notification Logs (${_logs.length})',
            style: AppTypography.heading3,
          ),
          const SizedBox(height: AppSpacing.space3),
          if (_logs.isEmpty)
            const AdminEmptyState(
              icon: Icons.notifications_none,
              title: 'No Notification Logs Yet',
              subtitle: 'Notification delivery events will appear here.',
            )
          else
            ..._logs.map((raw) {
              final l = raw as Map<String, dynamic>;
              return ListTile(
                dense: true,
                title: Text('${l['eventCode']} -> ${l['recipientPhone']}'),
                subtitle: Text('${l['message']} (Ref: ${l['providerReference']})'),
                trailing: Text(
                  (l['status'] ?? 'SENT').toString(),
                  style: const TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
