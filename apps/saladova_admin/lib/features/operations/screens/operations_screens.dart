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
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unexpected error: $e';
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
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unexpected error: $e';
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
  List<dynamic> _ordersQueue = [];
  List<dynamic> _subsQueue = [];
  List<dynamic> _batches = [];
  List<dynamic> _slots = [];
  List<dynamic> _prepSheets = [];
  List<dynamic> _ingredientSummary = [];
  Map<String, dynamic> _metrics = {};
  bool _isLoading = true;
  String? _error;

  String _activeTab = 'BATCHES'; // BATCHES, QUEUE, PREP_SHEET
  String _selectedDate = DateTime.now().toIso8601String().split('T')[0];
  bool _showBatchHistory = false;
  String _selectedSlotId = 'ALL';
  late final TextEditingController _dateCtrl =
      TextEditingController(text: _selectedDate);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _dateCtrl.dispose();
    super.dispose();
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
      final slotParam = _selectedSlotId == 'ALL' ? null : _selectedSlotId;
      final res = await Future.wait<dynamic>([
        api.getKitchenDashboard(date: _selectedDate, slotId: slotParam),
        api.getKitchenQueue(date: _selectedDate, slotId: slotParam),
        api.getKitchenBatches(
          date: _showBatchHistory ? 'ALL' : _selectedDate,
          slotId: slotParam,
        ),
        api.getDailyPrepSheet(date: _selectedDate, slotId: slotParam),
        api.getDeliverySlots(),
      ]);
      if (!mounted) return;
      final dash = res[0] as Map<String, dynamic>;
      final q = res[1] as Map<String, dynamic>;
      final sheet = res[3] as Map<String, dynamic>;
      setState(() {
        _metrics = (dash['metrics'] as Map<String, dynamic>?) ?? {};
        _ingredientSummary = (dash['ingredientSummary'] as List<dynamic>?) ?? [];
        _ordersQueue = (q['orders'] as List<dynamic>?) ?? [];
        _subsQueue = (q['subscriptions'] as List<dynamic>?) ?? [];
        _batches = res[2] as List<dynamic>;
        _prepSheets = (sheet['prepSheets'] as List<dynamic>?) ?? [];
        _slots = res[4] as List<dynamic>;
        _isLoading = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unexpected error: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _generateBatchDialog() async {
    try {
      final slots = _slots.isNotEmpty
          ? _slots
          : await widget.session.apiClient.getDeliverySlots();
      if (!mounted || slots.isEmpty) return;
      String selectedSlot = _selectedSlotId != 'ALL' &&
              slots.any((s) => s['id'].toString() == _selectedSlotId)
          ? _selectedSlotId
          : slots[0]['id'].toString();
      final dateCtrl = TextEditingController(text: _selectedDate);

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('Generate Preparation Batch'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: dateCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Delivery Date (YYYY-MM-DD)',
                    border: OutlineInputBorder(),
                  ),
                ),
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
        final targetDate = dateCtrl.text.trim();
        await widget.session.apiClient.generateKitchenBatch(targetDate, selectedSlot);
        setState(() {
          _selectedDate = targetDate;
          _dateCtrl.text = targetDate;
          _showBatchHistory = false;
        });
        await _load();
      }
      dateCtrl.dispose();
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.coral),
      );
    }
  }

  Future<void> _batchDetailsDialog(String batchId) async {
    try {
      final batch = await widget.session.apiClient.getKitchenBatchById(batchId);
      if (!mounted) return;
      final summary = (batch['summaryJson'] as Map<String, dynamic>?) ?? {};
      final prodBreakdown = (summary['productBreakdown'] as List<dynamic>?) ?? [];
      final ingReqs = (batch['liveIngredientRequirements'] as List<dynamic>?) ??
          (summary['ingredientRequirements'] as List<dynamic>?) ??
          [];
      final orders = (batch['orders'] as List<dynamic>?) ?? [];
      final subs = (batch['subscriptionDeliveries'] as List<dynamic>?) ?? [];

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            'Batch #${batch['id'].toString().substring(0, 8)} — ${batch['deliverySlot']?['name'] ?? ''}',
          ),
          content: SizedBox(
            width: 680,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Date: ${batch['batchDate'].toString().split('T').first} | Status: ${batch['status']} | Total Portions: ${batch['totalPortions']}',
                  ),
                  Text('Orders: ${orders.length} | Subscriptions: ${subs.length}'),
                  const Divider(height: 20),
                  const Text(
                    'Preparation Quantities',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  if (prodBreakdown.isEmpty)
                    const Text('No fresh food portions in this batch.')
                  else
                    ...prodBreakdown.map((p) => Text('• ${p['name']}: ${p['portions']} portions')),
                  const Divider(height: 20),
                  const Text(
                    'Ingredient Requirements & Stock',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  if (ingReqs.isEmpty)
                    const Text('No linked recipe/BYOS ingredients required.')
                  else
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('Ingredient')),
                          DataColumn(label: Text('Required')),
                          DataColumn(label: Text('Available')),
                          DataColumn(label: Text('Reserved')),
                          DataColumn(label: Text('Shortage')),
                        ],
                        rows: ingReqs.map<DataRow>((raw) {
                          final r = raw as Map<String, dynamic>;
                          final shortage = _parseNum(r['shortageQty']);
                          return DataRow(
                            cells: [
                              DataCell(Text('${r['name']} (${r['unit']})')),
                              DataCell(Text('${r['requiredQty']} ${r['unit']}')),
                              DataCell(Text('${r['availableStock']} ${r['unit']}')),
                              DataCell(Text('${r['reservedStock']} ${r['unit']}')),
                              DataCell(
                                Text(
                                  '${r['shortageQty']} ${r['unit']}',
                                  style: TextStyle(
                                    color: shortage > 0 ? AppColors.coral : Colors.green,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  const Divider(height: 20),
                  Text(
                    'Associated Orders (${orders.length})',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  ...orders.map((o) => Text('• #${o['orderNumber']} (${o['status']})')),
                  const SizedBox(height: 10),
                  Text(
                    'Associated Subscription Deliveries (${subs.length})',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  ...subs.map((s) {
                    final meal = (s['mealSnapshot'] as Map?) ?? {};
                    return Text(
                      '• ${s['subscription']?['subscriptionNumber'] ?? s['id']} — ${meal['name'] ?? 'Meal'} (${s['status']})',
                    );
                  }),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.coral),
      );
    }
  }

  Future<void> _showPrintablePrepSheet() async {
    final buf = StringBuffer()
      ..writeln('SALADOVA DAILY KITCHEN PREPARATION SHEET')
      ..writeln('Date: $_selectedDate')
      ..writeln('=' * 52);

    for (final raw in _prepSheets) {
      final s = raw as Map<String, dynamic>;
      buf
        ..writeln()
        ..writeln('SLOT: ${s['slotName']} (${s['slotTime']}) | Status: ${s['status']}')
        ..writeln('Portions: ${s['totalPortions']} | Orders: ${s['ordersCount']} | Subscriptions: ${s['subscriptionsCount']}');
      if ((s['preparationNotes'] ?? '').toString().isNotEmpty) {
        buf.writeln('Notes: ${s['preparationNotes']}');
      }
      buf.writeln('--- Ingredients ---');
      for (final ing in (s['ingredientRequirements'] as List<dynamic>? ?? [])) {
        buf.writeln(
          '  - ${ing['name']}: Req ${ing['requiredQty']} ${ing['unit']} | Avail ${ing['availableStock']} | Res ${ing['reservedStock']} | Shortage ${ing['shortageQty']}',
        );
      }
      buf.writeln('--- Products ---');
      for (final p in (s['productBreakdown'] as List<dynamic>? ?? [])) {
        buf.writeln('  - ${p['name']}: ${p['portions']} portions');
      }
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Printable Daily Prep Sheet — $_selectedDate'),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(
            child: SelectableText(
              buf.toString(),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _batches.isEmpty && _ordersQueue.isEmpty && _subsQueue.isEmpty) {
      return const AdminLoadingView(label: 'Loading kitchen preparation queue...');
    }
    if (_error != null) {
      return AdminErrorBanner(message: _error!, onRetry: _load);
    }

    final totalOrders = _metrics['totalTodayOrders'] ?? _ordersQueue.length;
    final totalSubs = _metrics['scheduledSubsCount'] ?? _subsQueue.length;
    final activeBatches = _metrics['activeBatches'] ?? _batches.length;
    final shortagesCount = _metrics['shortagesCount'] ?? 0;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('Kitchen Operations & Daily Batches', style: AppTypography.heading3),
              SaladovaLavenderBadge(text: 'Orders: $totalOrders'),
              SaladovaLavenderBadge(text: 'Subscriptions: $totalSubs'),
              SaladovaLavenderBadge(text: 'Batches: $activeBatches'),
              SaladovaNutritionBadge(text: 'Shortages: $shortagesCount'),
              ElevatedButton.icon(
                onPressed: _generateBatchDialog,
                icon: const Icon(Icons.playlist_add_check, size: 16),
                label: const Text('Generate Batch'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandPurple,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 150,
                child: TextField(
                  controller: _dateCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Date (YYYY-MM-DD)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (val) {
                    if (val.trim().isEmpty) return;
                    setState(() => _selectedDate = val.trim());
                    _load();
                  },
                ),
              ),
              DropdownButton<String>(
                value: _selectedSlotId == 'ALL' ||
                        _slots.any((s) => s['id'].toString() == _selectedSlotId)
                    ? _selectedSlotId
                    : 'ALL',
                items: [
                  const DropdownMenuItem(value: 'ALL', child: Text('All Delivery Slots')),
                  ..._slots.map<DropdownMenuItem<String>>(
                    (s) => DropdownMenuItem(
                      value: s['id'].toString(),
                      child: Text(s['name'].toString()),
                    ),
                  ),
                ],
                onChanged: (val) {
                  if (val == null) return;
                  setState(() => _selectedSlotId = val);
                  _load();
                },
              ),
              FilterChip(
                label: const Text('All Batch History'),
                selected: _showBatchHistory,
                onSelected: (v) {
                  setState(() => _showBatchHistory = v);
                  _load();
                },
              ),
              ChoiceChip(
                label: Text('Batches (${_batches.length})'),
                selected: _activeTab == 'BATCHES',
                onSelected: (_) => setState(() => _activeTab = 'BATCHES'),
              ),
              ChoiceChip(
                label: Text('Queue (${_ordersQueue.length + _subsQueue.length})'),
                selected: _activeTab == 'QUEUE',
                onSelected: (_) => setState(() => _activeTab = 'QUEUE'),
              ),
              ChoiceChip(
                label: Text('Prep Sheet (${_prepSheets.length})'),
                selected: _activeTab == 'PREP_SHEET',
                onSelected: (_) => setState(() => _activeTab = 'PREP_SHEET'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          if (_activeTab == 'BATCHES') _buildBatchesTab(),
          if (_activeTab == 'QUEUE') _buildQueueTab(),
          if (_activeTab == 'PREP_SHEET') _buildPrepSheetTab(),
        ],
      ),
    );
  }

  Widget _buildBatchesTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_ingredientSummary.isNotEmpty) ...[
          const Text(
            'Daily Ingredient Summary',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Ingredient')),
                DataColumn(label: Text('Required')),
                DataColumn(label: Text('Available')),
                DataColumn(label: Text('Reserved')),
                DataColumn(label: Text('Shortage')),
              ],
              rows: _ingredientSummary.map<DataRow>((raw) {
                final r = raw as Map<String, dynamic>;
                final shortage = _parseNum(r['shortageQty']);
                return DataRow(
                  cells: [
                    DataCell(Text('${r['name']} (${r['sku']})')),
                    DataCell(Text('${r['requiredQty']} ${r['unit']}')),
                    DataCell(Text('${r['availableStock']} ${r['unit']}')),
                    DataCell(Text('${r['reservedStock']} ${r['unit']}')),
                    DataCell(
                      Text(
                        '${r['shortageQty']} ${r['unit']}',
                        style: TextStyle(
                          color: shortage > 0 ? AppColors.coral : Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: AppSpacing.space5),
        ],
        if (_batches.isEmpty)
          const AdminEmptyState(
            icon: Icons.soup_kitchen_outlined,
            title: 'No Batches Found',
            subtitle: 'Generate a preparation batch for the selected date and slot.',
          )
        else
          ..._batches.map((b) {
            final batch = b as Map<String, dynamic>;
            final summary = (batch['summaryJson'] as Map<String, dynamic>?) ?? {};
            final count = (batch['_count'] as Map<String, dynamic>?) ?? {};
            final ordCount = count['orders'] ?? summary['ordersCount'] ?? 0;
            final subCount =
                count['subscriptionDeliveries'] ?? summary['subscriptionsCount'] ?? 0;
            final shortages = summary['shortagesCount'] ?? 0;
            return Card(
              elevation: 0,
              color: AppColors.lavenderLight,
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  'Batch #${batch['id'].toString().substring(0, 8)} — ${batch['deliverySlot']?['name'] ?? ''} (${batch['batchDate'].toString().split('T').first})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  'Portions: ${batch['totalPortions']} | Orders: $ordCount | Subs: $subCount | Shortages: $shortages | Status: ${batch['status']}',
                ),
                trailing: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton(
                      onPressed: () => _batchDetailsDialog(batch['id'].toString()),
                      child: const Text('Details'),
                    ),
                    DropdownButton<String>(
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
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildQueueTab() {
    if (_ordersQueue.isEmpty && _subsQueue.isEmpty) {
      return const AdminEmptyState(
        icon: Icons.soup_kitchen_outlined,
        title: 'Queue Clear',
        subtitle: 'No orders or subscription deliveries for the selected date/slot.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Standard Orders (${_ordersQueue.length})',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 8),
        ..._ordersQueue.map((raw) {
          final item = raw as Map<String, dynamic>;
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
        }),
        const SizedBox(height: AppSpacing.space4),
        Text(
          'Subscription Deliveries (${_subsQueue.length})',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 8),
        ..._subsQueue.map((raw) {
          final sd = raw as Map<String, dynamic>;
          final meal = (sd['mealSnapshot'] as Map?) ?? {};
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
                'Sub #${sd['subscriptionNumber']} — ${meal['name'] ?? 'Meal'} (${sd['slot']})',
              ),
              subtitle: Text('${sd['customerName']} · ${sd['address']}'),
              trailing: SaladovaNutritionBadge(
                text: (sd['status'] ?? '').toString(),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildPrepSheetTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Daily Kitchen Preparation Sheet — $_selectedDate',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            if (_prepSheets.isNotEmpty)
              ElevatedButton.icon(
                onPressed: _showPrintablePrepSheet,
                icon: const Icon(Icons.print, size: 16),
                label: const Text('Printable Prep Sheet'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandPurple,
                  foregroundColor: Colors.white,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_prepSheets.isEmpty)
          const AdminEmptyState(
            icon: Icons.assignment_outlined,
            title: 'No Prep Sheets',
            subtitle: 'Generate a preparation batch for this date to view the prep sheet.',
          )
        else
          ..._prepSheets.map((raw) {
            final s = raw as Map<String, dynamic>;
            final ingReqs = (s['ingredientRequirements'] as List<dynamic>?) ?? [];
            return Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: AppColors.borderSubtle),
                borderRadius: BorderRadius.circular(8),
              ),
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s['slotName']} (${s['slotTime']}) — ${s['totalPortions']} portions (${s['status']})',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    if ((s['preparationNotes'] ?? '').toString().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('Notes: ${s['preparationNotes']}'),
                      ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('Ingredient')),
                          DataColumn(label: Text('Required')),
                          DataColumn(label: Text('Available')),
                          DataColumn(label: Text('Reserved')),
                          DataColumn(label: Text('Shortage')),
                        ],
                        rows: ingReqs.map<DataRow>((rawIng) {
                          final r = rawIng as Map<String, dynamic>;
                          final shortage = _parseNum(r['shortageQty']);
                          return DataRow(
                            cells: [
                              DataCell(Text((r['name'] ?? '').toString())),
                              DataCell(Text('${r['requiredQty']} ${r['unit']}')),
                              DataCell(Text('${r['availableStock']} ${r['unit']}')),
                              DataCell(Text('${r['reservedStock']} ${r['unit']}')),
                              DataCell(
                                Text(
                                  '${r['shortageQty']} ${r['unit']}',
                                  style: TextStyle(
                                    color: shortage > 0 ? AppColors.coral : Colors.green,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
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
  static const List<String> _canonicalUnits = ['g', 'kg', 'ml', 'L', 'pcs'];
  static const List<String> _movementTypes = [
    'ALL',
    'STOCK_RECEIVED',
    'STOCK_ADJUSTMENT',
    'STOCK_RESERVED',
    'STOCK_CONSUMED',
    'STOCK_RELEASED',
    'STOCK_WASTAGE',
    'STOCK_EXPIRY',
    'STOCK_CORRECTION',
  ];

  List<dynamic> _items = [];
  List<dynamic> _lowStockAlerts = [];
  List<dynamic> _movements = [];
  Map<String, dynamic> _valuation = {};
  bool _isLoading = true;
  String? _error;

  String _activeView = 'ITEMS'; // ITEMS, ALERTS, MOVEMENTS
  String? _selectedDivision; // null = All, SALADOVA_FRESH, SPICES_ROOTS_PANTRY, UNCLASSIFIED
  bool _lowStockOnly = false;
  String _searchQuery = '';
  String _movementTypeFilter = 'ALL';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(InventoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  List<String> _compatibleUnitsFor(String? rawUnit) {
    final u = (rawUnit ?? '').trim().toLowerCase();
    if (u == 'g' || u == 'gm' || u == 'gms' || u == 'gram' || u == 'grams' ||
        u == 'kg' || u == 'kgs' || u == 'kilogram' || u == 'kilograms') {
      return const ['g', 'kg'];
    }
    if (u == 'ml' || u == 'milliliter' || u == 'milliliters' ||
        u == 'l' || u == 'lt' || u == 'ltr' || u == 'liter' || u == 'liters' ||
        u == 'litre' || u == 'litres') {
      return const ['ml', 'L'];
    }
    return const ['pcs'];
  }

  String _normalizeUnitLabel(String? rawUnit) {
    final u = (rawUnit ?? '').trim().toLowerCase();
    if (u == 'kg' || u == 'kgs' || u == 'kilogram' || u == 'kilograms') return 'kg';
    if (u == 'g' || u == 'gm' || u == 'gms' || u == 'gram' || u == 'grams') return 'g';
    if (u == 'l' || u == 'lt' || u == 'ltr' || u == 'liter' || u == 'liters' ||
        u == 'litre' || u == 'litres') {
      return 'L';
    }
    if (u == 'ml' || u == 'milliliter' || u == 'milliliters') return 'ml';
    return 'pcs';
  }

  String _divisionLabel(String? division) {
    switch (division) {
      case 'SALADOVA_FRESH':
        return 'SALADOVA Fresh';
      case 'SPICES_ROOTS_PANTRY':
        return 'Spices Roots Pantry';
      default:
        return 'Unclassified';
    }
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final api = widget.session.apiClient;
      final res = await Future.wait<dynamic>([
        api.getInventoryItems(
          division: _selectedDivision,
          search: _searchQuery,
          lowStockOnly: _lowStockOnly,
        ),
        api.getInventoryValuation(division: _selectedDivision),
        api.getLowStockAlerts(division: _selectedDivision),
        api.getInventoryMovements(
          type: _movementTypeFilter == 'ALL' ? null : _movementTypeFilter,
          limit: 60,
        ),
      ]);
      if (!mounted) return;
      setState(() {
        _items = res[0] as List<dynamic>;
        _valuation = res[1] as Map<String, dynamic>;
        _lowStockAlerts = res[2] as List<dynamic>;
        _movements = res[3] as List<dynamic>;
        _isLoading = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unexpected error: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _createItemDialog() async {
    final skuCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final categoryCtrl = TextEditingController(text: 'PRODUCE');
    final currentStockCtrl = TextEditingController(text: '0');
    final reorderCtrl = TextEditingController(text: '10');
    final maxStockCtrl = TextEditingController(text: '100');
    final unitCostCtrl = TextEditingController(text: '0');
    final storageCtrl = TextEditingController();
    String division = _selectedDivision == 'SPICES_ROOTS_PANTRY'
        ? 'SPICES_ROOTS_PANTRY'
        : 'SALADOVA_FRESH';
    String unit = division == 'SPICES_ROOTS_PANTRY' ? 'pcs' : 'g';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Create Inventory Item'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: division,
                    decoration: const InputDecoration(
                      labelText: 'Business Division',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'SALADOVA_FRESH',
                        child: Text('SALADOVA_FRESH (Fresh Food & Packaging)'),
                      ),
                      DropdownMenuItem(
                        value: 'SPICES_ROOTS_PANTRY',
                        child: Text('SPICES_ROOTS_PANTRY (Pantry & Spices)'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val == null) return;
                      setDialogState(() {
                        division = val;
                        if (val == 'SPICES_ROOTS_PANTRY' &&
                            categoryCtrl.text.trim() == 'PRODUCE') {
                          categoryCtrl.text = 'FINISHED_GOODS';
                        } else if (val == 'SALADOVA_FRESH' &&
                            categoryCtrl.text.trim() == 'FINISHED_GOODS') {
                          categoryCtrl.text = 'PRODUCE';
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: skuCtrl,
                          decoration: const InputDecoration(
                            labelText: 'SKU *',
                            hintText: 'e.g. INV-ROMAINE-01',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: unit,
                          decoration: const InputDecoration(
                            labelText: 'Canonical Unit *',
                            border: OutlineInputBorder(),
                          ),
                          items: _canonicalUnits
                              .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                              .toList(),
                          onChanged: (val) {
                            if (val != null) setDialogState(() => unit = val);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Item Name *',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: categoryCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Category *',
                      hintText: 'PRODUCE, DAIRY, PACKAGING, FINISHED_GOODS...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: currentStockCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Initial Stock',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: unitCostCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Unit Cost (₹)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: reorderCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Reorder Level',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: maxStockCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Max Stock',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: storageCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Storage Instructions (optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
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
              child: const Text('Create Item'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      if (skuCtrl.text.trim().isEmpty ||
          nameCtrl.text.trim().isEmpty ||
          categoryCtrl.text.trim().isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('SKU, Item Name, and Category are required.'),
            backgroundColor: AppColors.coral,
          ),
        );
        return;
      }
      try {
        await widget.session.apiClient.createInventoryItem({
          'sku': skuCtrl.text.trim(),
          'name': nameCtrl.text.trim(),
          'division': division,
          'category': categoryCtrl.text.trim().toUpperCase(),
          'unitOfMeasure': unit,
          'currentStock': double.tryParse(currentStockCtrl.text) ?? 0.0,
          'reorderLevel': double.tryParse(reorderCtrl.text) ?? 10.0,
          'maxStock': double.tryParse(maxStockCtrl.text) ?? 100.0,
          'unitCost': double.tryParse(unitCostCtrl.text) ?? 0.0,
          if (storageCtrl.text.trim().isNotEmpty)
            'storageInstructions': storageCtrl.text.trim(),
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

  Future<void> _editItemDialog(Map<String, dynamic> item) async {
    final nameCtrl = TextEditingController(text: (item['name'] ?? '').toString());
    final categoryCtrl =
        TextEditingController(text: (item['category'] ?? '').toString());
    final reorderCtrl =
        TextEditingController(text: (item['reorderLevel'] ?? 10).toString());
    final maxStockCtrl =
        TextEditingController(text: (item['maxStock'] ?? 100).toString());
    final unitCostCtrl =
        TextEditingController(text: (item['unitCost'] ?? 0).toString());
    final storageCtrl = TextEditingController(
      text: (item['storageInstructions'] ?? '').toString(),
    );
    String? division = item['division']?.toString();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Edit ${item['sku']}'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String?>(
                    initialValue: (division == 'SALADOVA_FRESH' ||
                            division == 'SPICES_ROOTS_PANTRY')
                        ? division
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Business Division',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Unclassified (Review Required)'),
                      ),
                      DropdownMenuItem<String?>(
                        value: 'SALADOVA_FRESH',
                        child: Text('SALADOVA_FRESH (Fresh Food & Packaging)'),
                      ),
                      DropdownMenuItem<String?>(
                        value: 'SPICES_ROOTS_PANTRY',
                        child: Text('SPICES_ROOTS_PANTRY (Pantry & Spices)'),
                      ),
                    ],
                    onChanged: (val) => setDialogState(() => division = val),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Item Name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: categoryCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Category',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: reorderCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Reorder (${item['unitOfMeasure']})',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: maxStockCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Max Stock (${item['unitOfMeasure']})',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: unitCostCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Unit Cost (₹)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: storageCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Storage Instructions',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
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
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      try {
        await widget.session.apiClient.updateInventoryItem(
          item['id'].toString(),
          {
            'name': nameCtrl.text.trim(),
            if (division != null) 'division': division,
            'category': categoryCtrl.text.trim().toUpperCase(),
            'reorderLevel': double.tryParse(reorderCtrl.text) ?? 10.0,
            'maxStock': double.tryParse(maxStockCtrl.text) ?? 100.0,
            'unitCost': double.tryParse(unitCostCtrl.text) ?? 0.0,
            'storageInstructions': storageCtrl.text.trim(),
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

  Future<void> _manualAdjustmentDialog({String? preselectedItemId}) async {
    if (_items.isEmpty) return;
    String selectedItem = preselectedItemId ?? _items[0]['id'].toString();
    Map<String, dynamic> selectedObj = _items.firstWhere(
      (it) => it['id'].toString() == selectedItem,
      orElse: () => _items[0],
    ) as Map<String, dynamic>;
    String selectedUnit =
        _normalizeUnitLabel(selectedObj['unitOfMeasure']?.toString());
    String movementType = 'STOCK_ADJUSTMENT';
    final qtyController = TextEditingController(text: '100');
    final reasonController = TextEditingController(
      text: 'Routine stock count reconciliation',
    );
    final batchController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final currentObj = _items.firstWhere(
            (it) => it['id'].toString() == selectedItem,
            orElse: () => _items[0],
          ) as Map<String, dynamic>;
          final compatibleUnits =
              _compatibleUnitsFor(currentObj['unitOfMeasure']?.toString());
          if (!compatibleUnits.contains(selectedUnit)) {
            selectedUnit = compatibleUnits.first;
          }

          return AlertDialog(
            title: const Text('Manual Stock Adjustment'),
            content: SingleChildScrollView(
              child: Column(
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
                            child: Text(
                              '${it['name']} (${it['sku']} · ${it['unitOfMeasure']})',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val == null) return;
                      final nextObj = _items.firstWhere(
                        (it) => it['id'].toString() == val,
                        orElse: () => _items[0],
                      ) as Map<String, dynamic>;
                      setDialogState(() {
                        selectedItem = val;
                        selectedUnit = _normalizeUnitLabel(
                          nextObj['unitOfMeasure']?.toString(),
                        );
                      });
                    },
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
                      'STOCK_RECEIVED',
                      'STOCK_WASTAGE',
                      'STOCK_EXPIRY',
                      'STOCK_CORRECTION',
                    ]
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (val) => setDialogState(() => movementType = val!),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: qtyController,
                          decoration: const InputDecoration(
                            labelText: 'Quantity Delta (+/-)',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedUnit,
                          decoration: const InputDecoration(
                            labelText: 'Unit',
                            border: OutlineInputBorder(),
                          ),
                          items: compatibleUnits
                              .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() => selectedUnit = val);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: reasonController,
                    decoration: const InputDecoration(
                      labelText: 'Audited Reason',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: batchController,
                    decoration: const InputDecoration(
                      labelText: 'Batch Number (optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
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
          );
        },
      ),
    );

    if (confirmed == true) {
      try {
        await widget.session.apiClient.adjustInventoryStock({
          'inventoryItemId': selectedItem,
          'movementType': movementType,
          'quantityDelta': double.tryParse(qtyController.text) ?? 0.0,
          'unitOfMeasure': selectedUnit,
          'reason': reasonController.text,
          if (batchController.text.trim().isNotEmpty)
            'batchNumber': batchController.text.trim(),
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

    final isOwnerAdmin = widget.session.currentRole?.isOwnerAdmin == true;
    final totalVal =
        _valuation['totalValuation'] ?? _valuation['totalStockValuation'] ?? 0;
    final lowStock = _valuation['lowStockCount'] ?? _lowStockAlerts.length;
    final outOfStock = _valuation['outOfStockCount'] ?? 0;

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
              SaladovaNutritionBadge(
                text: 'Low Stock: $lowStock · Out of Stock: $outOfStock',
              ),
              if (isOwnerAdmin)
                ElevatedButton.icon(
                  onPressed: _createItemDialog,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Create Inventory Item'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brandPurple,
                    foregroundColor: Colors.white,
                  ),
                ),
              ElevatedButton.icon(
                onPressed: _items.isEmpty ? null : () => _manualAdjustmentDialog(),
                icon: const Icon(Icons.tune, size: 16),
                label: const Text('Manual Stock Adjustment'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandPurple,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('All Divisions'),
                selected: _selectedDivision == null,
                onSelected: (_) {
                  setState(() => _selectedDivision = null);
                  _load();
                },
              ),
              ChoiceChip(
                label: const Text('SALADOVA Fresh'),
                selected: _selectedDivision == 'SALADOVA_FRESH',
                onSelected: (_) {
                  setState(() => _selectedDivision = 'SALADOVA_FRESH');
                  _load();
                },
              ),
              ChoiceChip(
                label: const Text('Spices Roots Pantry'),
                selected: _selectedDivision == 'SPICES_ROOTS_PANTRY',
                onSelected: (_) {
                  setState(() => _selectedDivision = 'SPICES_ROOTS_PANTRY');
                  _load();
                },
              ),
              ChoiceChip(
                label: const Text('Unclassified'),
                selected: _selectedDivision == 'UNCLASSIFIED',
                onSelected: (_) {
                  setState(() => _selectedDivision = 'UNCLASSIFIED');
                  _load();
                },
              ),
              const SizedBox(width: 12),
              FilterChip(
                label: const Text('Low Stock Only'),
                selected: _lowStockOnly,
                onSelected: (val) {
                  setState(() => _lowStockOnly = val);
                  _load();
                },
              ),
              SizedBox(
                width: 240,
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search SKU or name...',
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 18),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 16),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                              _load();
                            },
                          )
                        : null,
                    border: const OutlineInputBorder(),
                  ),
                  onSubmitted: (val) {
                    setState(() => _searchQuery = val.trim());
                    _load();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text('Stock Items (${_items.length})'),
                selected: _activeView == 'ITEMS',
                onSelected: (_) => setState(() => _activeView = 'ITEMS'),
              ),
              ChoiceChip(
                label: Text('Low Stock Alerts (${_lowStockAlerts.length})'),
                selected: _activeView == 'ALERTS',
                onSelected: (_) => setState(() => _activeView = 'ALERTS'),
              ),
              ChoiceChip(
                label: Text('Movement History (${_movements.length})'),
                selected: _activeView == 'MOVEMENTS',
                onSelected: (_) => setState(() => _activeView = 'MOVEMENTS'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          if (_activeView == 'ITEMS') _buildItemsView(isOwnerAdmin),
          if (_activeView == 'ALERTS') _buildAlertsView(),
          if (_activeView == 'MOVEMENTS') _buildMovementsView(),
        ],
      ),
    );
  }

  Widget _buildItemsView(bool isOwnerAdmin) {
    if (_items.isEmpty) {
      return const AdminEmptyState(
        icon: Icons.inventory_2_outlined,
        title: 'No Inventory Items',
        subtitle: 'No inventory SKUs match the current filters.',
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('SKU')),
          DataColumn(label: Text('Item Name')),
          DataColumn(label: Text('Division')),
          DataColumn(label: Text('Category')),
          DataColumn(label: Text('Current Stock')),
          DataColumn(label: Text('Reserved')),
          DataColumn(label: Text('Available')),
          DataColumn(label: Text('Unit Cost')),
          DataColumn(label: Text('Status')),
          DataColumn(label: Text('Actions')),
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
              DataCell(Text(_divisionLabel(it['division']?.toString()))),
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
              DataCell(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isOwnerAdmin)
                      IconButton(
                        tooltip: 'Edit Item',
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () => _editItemDialog(it),
                      ),
                    IconButton(
                      tooltip: 'Adjust Stock',
                      icon: const Icon(Icons.tune, size: 18),
                      onPressed: () => _manualAdjustmentDialog(
                        preselectedItemId: it['id'].toString(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildAlertsView() {
    if (_lowStockAlerts.isEmpty) {
      return const AdminEmptyState(
        icon: Icons.check_circle_outline,
        title: 'No Low Stock Alerts',
        subtitle: 'All active inventory items are above their reorder levels.',
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('SKU')),
          DataColumn(label: Text('Item Name')),
          DataColumn(label: Text('Division')),
          DataColumn(label: Text('Available')),
          DataColumn(label: Text('Reorder Level')),
          DataColumn(label: Text('Action')),
        ],
        rows: _lowStockAlerts.map<DataRow>((raw) {
          final it = raw as Map<String, dynamic>;
          return DataRow(
            cells: [
              DataCell(Text((it['sku'] ?? '').toString())),
              DataCell(
                Text(
                  (it['name'] ?? '').toString(),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              DataCell(Text(_divisionLabel(it['division']?.toString()))),
              DataCell(
                Text(
                  '${it['availableStock']} ${it['unitOfMeasure']}',
                  style: const TextStyle(
                    color: AppColors.coral,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              DataCell(Text('${it['reorderLevel']} ${it['unitOfMeasure']}')),
              DataCell(
                TextButton.icon(
                  icon: const Icon(Icons.add_circle_outline, size: 16),
                  label: const Text('Restock / Adjust'),
                  onPressed: () => _manualAdjustmentDialog(
                    preselectedItemId: it['id'].toString(),
                  ),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildMovementsView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButton<String>(
          value: _movementTypeFilter,
          items: _movementTypes
              .map((t) => DropdownMenuItem(value: t, child: Text('Type: $t')))
              .toList(),
          onChanged: (val) {
            if (val == null) return;
            setState(() => _movementTypeFilter = val);
            _load();
          },
        ),
        const SizedBox(height: 12),
        if (_movements.isEmpty)
          const AdminEmptyState(
            icon: Icons.history,
            title: 'No Stock Movements',
            subtitle: 'No stock movements recorded for the selected filter.',
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Date')),
                DataColumn(label: Text('Item')),
                DataColumn(label: Text('Type')),
                DataColumn(label: Text('Qty')),
                DataColumn(label: Text('Stock Change')),
                DataColumn(label: Text('Reference')),
                DataColumn(label: Text('Reason')),
              ],
              rows: _movements.map<DataRow>((raw) {
                final m = raw as Map<String, dynamic>;
                final inv = m['inventoryItem'] as Map<String, dynamic>?;
                final itemLabel = inv != null
                    ? '${inv['name']} (${inv['sku']})'
                    : (m['inventoryItemId'] ?? '').toString();
                final dateStr = (m['createdAt'] ?? '')
                    .toString()
                    .replaceFirst('T', ' ')
                    .split('.')
                    .first;
                return DataRow(
                  cells: [
                    DataCell(Text(dateStr)),
                    DataCell(Text(itemLabel)),
                    DataCell(Text((m['movementType'] ?? '').toString())),
                    DataCell(Text('${m['quantity']} ${m['unitOfMeasure']}')),
                    DataCell(Text('${m['previousStock']} -> ${m['newStock']}')),
                    DataCell(
                      Text(
                        '${m['referenceType'] ?? '-'} ${m['referenceId'] ?? ''}'.trim(),
                      ),
                    ),
                    DataCell(Text((m['reason'] ?? '').toString())),
                  ],
                );
              }).toList(),
            ),
          ),
      ],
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
  static const List<String> _poStatuses = [
    'ALL',
    'PENDING_APPROVAL',
    'APPROVED',
    'ORDERED',
    'PARTIALLY_RECEIVED',
    'RECEIVED',
    'CANCELLED',
  ];

  List<dynamic> _suppliers = [];
  List<dynamic> _purchaseOrders = [];
  List<dynamic> _inventoryItems = [];
  bool _isLoading = true;
  String? _error;

  // Filters
  String _activeTab = 'PO'; // PO, SUPPLIERS
  String _supSearch = '';
  String _supDivision = 'ALL';
  String _supActiveFilter = 'ALL';
  String _poSearch = '';
  String _poDivision = 'ALL';
  String _poStatus = 'ALL';
  String _poSupplierId = 'ALL';
  String _poFromDate = '';
  String _poToDate = '';
  final TextEditingController _supSearchCtrl = TextEditingController();
  final TextEditingController _poSearchCtrl = TextEditingController();
  final TextEditingController _poFromCtrl = TextEditingController();
  final TextEditingController _poToCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _supSearchCtrl.dispose();
    _poSearchCtrl.dispose();
    _poFromCtrl.dispose();
    _poToCtrl.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(SuppliersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  List<String> _compatibleUnitsFor(String? rawUnit) {
    final u = (rawUnit ?? '').trim().toLowerCase();
    if (u == 'g' || u == 'gm' || u == 'gms' || u == 'gram' || u == 'grams' ||
        u == 'kg' || u == 'kgs' || u == 'kilogram' || u == 'kilograms') {
      return const ['g', 'kg'];
    }
    if (u == 'ml' || u == 'milliliter' || u == 'milliliters' ||
        u == 'l' || u == 'lt' || u == 'ltr' || u == 'liter' || u == 'liters' ||
        u == 'litre' || u == 'litres') {
      return const ['ml', 'L'];
    }
    return const ['pcs'];
  }

  String _normalizeUnitLabel(String? rawUnit) {
    final u = (rawUnit ?? '').trim().toLowerCase();
    if (u == 'kg' || u == 'kgs' || u == 'kilogram' || u == 'kilograms') return 'kg';
    if (u == 'g' || u == 'gm' || u == 'gms' || u == 'gram' || u == 'grams') return 'g';
    if (u == 'l' || u == 'lt' || u == 'ltr' || u == 'liter' || u == 'liters' ||
        u == 'litre' || u == 'litres') {
      return 'L';
    }
    if (u == 'ml' || u == 'milliliter' || u == 'milliliters') return 'ml';
    return 'pcs';
  }

  String _divisionLabel(String? division) {
    switch (division) {
      case 'SALADOVA_FRESH':
        return 'SALADOVA Fresh';
      case 'SPICES_ROOTS_PANTRY':
        return 'Spices Roots Pantry';
      default:
        return 'Unclassified';
    }
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final api = widget.session.apiClient;
      final res = await Future.wait<dynamic>([
        api.getSuppliers(
          search: _supSearch,
          division: _supDivision == 'ALL' ? null : _supDivision,
          isActive: _supActiveFilter == 'ALL' ? null : _supActiveFilter,
        ),
        api.getPurchaseOrders(
          status: _poStatus == 'ALL' ? null : _poStatus,
          supplierId: _poSupplierId == 'ALL' ? null : _poSupplierId,
          division: _poDivision == 'ALL' ? null : _poDivision,
          search: _poSearch,
          fromDate: _poFromDate,
          toDate: _poToDate,
        ),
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
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unexpected error: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _supplierFormDialog({Map<String, dynamic>? existing}) async {
    final codeCtrl = TextEditingController(text: (existing?['code'] ?? '').toString());
    final nameCtrl = TextEditingController(text: (existing?['name'] ?? '').toString());
    final contactCtrl =
        TextEditingController(text: (existing?['contactPerson'] ?? '').toString());
    final phoneCtrl = TextEditingController(text: (existing?['phone'] ?? '').toString());
    final emailCtrl = TextEditingController(text: (existing?['email'] ?? '').toString());
    final addressCtrl =
        TextEditingController(text: (existing?['address'] ?? '').toString());
    final postalCtrl =
        TextEditingController(text: (existing?['postalCode'] ?? '').toString());
    final termsCtrl =
        TextEditingController(text: (existing?['paymentTerms'] ?? '').toString());
    final notesCtrl = TextEditingController(text: (existing?['notes'] ?? '').toString());
    final existingDivs = ((existing?['divisions'] as List?) ?? [])
        .map((e) => e.toString())
        .toSet();
    bool servesFresh = existingDivs.contains('SALADOVA_FRESH');
    bool servesPantry = existingDivs.contains('SPICES_ROOTS_PANTRY');
    bool isActive = existing?['isActive'] != false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Register Supplier' : 'Edit Supplier'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 480,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: codeCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Supplier Code *',
                            hintText: 'e.g. SUP_FRESH_01',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Supplier Name *',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: contactCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Contact Person',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: phoneCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Phone',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: emailCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: termsCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Payment Terms',
                            hintText: 'e.g. Net 15',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: addressCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Address',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: postalCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Postal Code',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Business Divisions Served',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilterChip(
                        label: const Text('SALADOVA_FRESH'),
                        selected: servesFresh,
                        onSelected: (v) => setDialogState(() => servesFresh = v),
                      ),
                      FilterChip(
                        label: const Text('SPICES_ROOTS_PANTRY'),
                        selected: servesPantry,
                        onSelected: (v) => setDialogState(() => servesPantry = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active Supplier'),
                    value: isActive,
                    onChanged: (v) => setDialogState(() => isActive = v),
                  ),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Notes',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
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
              child: Text(existing == null ? 'Create Supplier' : 'Save Supplier'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      if (codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Supplier Code and Name are required.'),
            backgroundColor: AppColors.coral,
          ),
        );
        return;
      }
      final divisions = <String>[
        if (servesFresh) 'SALADOVA_FRESH',
        if (servesPantry) 'SPICES_ROOTS_PANTRY',
      ];
      final payload = <String, dynamic>{
        'code': codeCtrl.text.trim(),
        'name': nameCtrl.text.trim(),
        'contactPerson': contactCtrl.text.trim(),
        'phone': phoneCtrl.text.trim(),
        'email': emailCtrl.text.trim(),
        'address': addressCtrl.text.trim(),
        'postalCode': postalCtrl.text.trim(),
        'paymentTerms': termsCtrl.text.trim(),
        'notes': notesCtrl.text.trim(),
        'divisions': divisions,
        'isActive': isActive,
      };
      try {
        if (existing == null) {
          await widget.session.apiClient.createSupplier(payload);
        } else {
          await widget.session.apiClient
              .updateSupplier(existing['id'].toString(), payload);
        }
        await _load();
      } on AdminApiException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.coral),
        );
      }
    }
  }

  Future<void> _supplierDetailsDialog(Map<String, dynamic> supplier) async {
    Map<String, dynamic> details = supplier;
    try {
      details = await widget.session.apiClient
          .getSupplierById(supplier['id'].toString());
    } catch (_) {}
    if (!mounted) return;
    final poHistory = (details['purchaseOrders'] as List?) ?? [];
    final divs = ((details['divisions'] as List?) ?? []).join(', ');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${details['name']} (${details['code']})'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Status: ${details['isActive'] != false ? 'ACTIVE' : 'INACTIVE'}'),
                Text('Divisions: ${divs.isEmpty ? 'Unclassified / All' : divs}'),
                Text('Contact: ${details['contactPerson'] ?? '-'} · ${details['phone'] ?? '-'}'),
                Text('Email: ${details['email'] ?? '-'}'),
                Text('Address: ${details['address'] ?? '-'} ${details['postalCode'] ?? ''}'),
                Text('Payment Terms: ${details['paymentTerms'] ?? '-'}'),
                if ((details['notes'] ?? '').toString().isNotEmpty)
                  Text('Notes: ${details['notes']}'),
                const Divider(height: 24),
                Text(
                  'Purchase Order History (${poHistory.length})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                if (poHistory.isEmpty)
                  const Text('No purchase orders recorded for this supplier.')
                else
                  ...poHistory.map((raw) {
                    final po = raw as Map<String, dynamic>;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${po['poNumber']} · ₹${po['totalAmount']}'),
                      subtitle: Text(
                        '${_divisionLabel(po['division']?.toString())} · Status: ${po['status']} · Items: ${(po['items'] as List?)?.length ?? 0}',
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _poFormDialog({Map<String, dynamic>? existing}) async {
    final activeSuppliers =
        _suppliers.where((s) => s['isActive'] != false).toList();
    if (activeSuppliers.isEmpty || _inventoryItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Need at least one active supplier and inventory item.'),
        ),
      );
      return;
    }

    String selectedDivision =
        existing?['division']?.toString() ?? 'SALADOVA_FRESH';
    String selectedSup = existing?['supplierId']?.toString() ??
        activeSuppliers[0]['id'].toString();
    final taxCtrl =
        TextEditingController(text: (existing?['taxAmount'] ?? 0).toString());
    final expDateCtrl = TextEditingController(
      text: (existing?['expectedDeliveryDate'] ?? '')
          .toString()
          .split('T')
          .first,
    );
    final notesCtrl =
        TextEditingController(text: (existing?['notes'] ?? '').toString());

    List<Map<String, dynamic>> divisionInventory(String div) {
      return _inventoryItems
          .cast<Map<String, dynamic>>()
          .where((it) => it['division'] == null || it['division'] == div)
          .toList();
    }

    List<Map<String, dynamic>> divisionSuppliers(String div) {
      return activeSuppliers
          .cast<Map<String, dynamic>>()
          .where((s) {
            final divs = (s['divisions'] as List?) ?? [];
            return divs.isEmpty || divs.contains(div);
          })
          .toList();
    }

    final initialInvList = divisionInventory(selectedDivision);
    final lines = <Map<String, dynamic>>[];
    if (existing != null && (existing['items'] as List?)?.isNotEmpty == true) {
      for (final raw in (existing['items'] as List)) {
        final it = raw as Map<String, dynamic>;
        lines.add({
          'inventoryItemId': it['inventoryItemId'].toString(),
          'qtyCtrl': TextEditingController(text: it['orderedQuantity'].toString()),
          'unit': _normalizeUnitLabel(it['unitOfMeasure']?.toString()),
          'costCtrl': TextEditingController(text: it['unitCost'].toString()),
        });
      }
    } else if (initialInvList.isNotEmpty) {
      lines.add({
        'inventoryItemId': initialInvList[0]['id'].toString(),
        'qtyCtrl': TextEditingController(text: '1000'),
        'unit': _normalizeUnitLabel(initialInvList[0]['unitOfMeasure']?.toString()),
        'costCtrl': TextEditingController(
          text: (initialInvList[0]['unitCost'] ?? 0).toString(),
        ),
      });
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final allowedSups = divisionSuppliers(selectedDivision);
          if (allowedSups.isNotEmpty &&
              !allowedSups.any((s) => s['id'].toString() == selectedSup)) {
            selectedSup = allowedSups[0]['id'].toString();
          }
          final allowedInv = divisionInventory(selectedDivision);

          double subtotal = 0;
          for (final l in lines) {
            final q = double.tryParse((l['qtyCtrl'] as TextEditingController).text) ?? 0;
            final c = double.tryParse((l['costCtrl'] as TextEditingController).text) ?? 0;
            subtotal += q * c;
          }
          final tax = double.tryParse(taxCtrl.text) ?? 0;
          final total = subtotal + tax;

          return AlertDialog(
            title: Text(
              existing == null
                  ? 'Create Purchase Order'
                  : 'Edit Purchase Order (${existing['poNumber']})',
            ),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 620,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: selectedDivision,
                            decoration: const InputDecoration(
                              labelText: 'Business Division *',
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'SALADOVA_FRESH',
                                child: Text('SALADOVA_FRESH'),
                              ),
                              DropdownMenuItem(
                                value: 'SPICES_ROOTS_PANTRY',
                                child: Text('SPICES_ROOTS_PANTRY'),
                              ),
                            ],
                            onChanged: (val) {
                              if (val == null) return;
                              setDialogState(() {
                                selectedDivision = val;
                                final nextInv = divisionInventory(val);
                                for (final l in lines) {
                                  if (nextInv.isNotEmpty &&
                                      !nextInv.any(
                                        (x) => x['id'].toString() == l['inventoryItemId'],
                                      )) {
                                    l['inventoryItemId'] = nextInv[0]['id'].toString();
                                    l['unit'] = _normalizeUnitLabel(
                                      nextInv[0]['unitOfMeasure']?.toString(),
                                    );
                                  }
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: allowedSups.any(
                                    (s) => s['id'].toString() == selectedSup)
                                ? selectedSup
                                : null,
                            decoration: const InputDecoration(
                              labelText: 'Supplier *',
                              border: OutlineInputBorder(),
                            ),
                            items: allowedSups
                                .map<DropdownMenuItem<String>>(
                                  (s) => DropdownMenuItem(
                                    value: s['id'].toString(),
                                    child: Text(s['name'].toString()),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) =>
                                setDialogState(() => selectedSup = val ?? ''),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Line Items (${lines.length})',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        TextButton.icon(
                          onPressed: allowedInv.isEmpty
                              ? null
                              : () => setDialogState(() {
                                    lines.add({
                                      'inventoryItemId': allowedInv[0]['id'].toString(),
                                      'qtyCtrl': TextEditingController(text: '100'),
                                      'unit': _normalizeUnitLabel(
                                        allowedInv[0]['unitOfMeasure']?.toString(),
                                      ),
                                      'costCtrl': TextEditingController(
                                        text: (allowedInv[0]['unitCost'] ?? 0).toString(),
                                      ),
                                    });
                                  }),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Add Item'),
                        ),
                      ],
                    ),
                    ...List.generate(lines.length, (idx) {
                      final line = lines[idx];
                      final invObj = allowedInv.firstWhere(
                        (x) => x['id'].toString() == line['inventoryItemId'],
                        orElse: () => allowedInv.isNotEmpty
                            ? allowedInv[0]
                            : {'id': line['inventoryItemId'], 'unitOfMeasure': 'g'},
                      );
                      final compatUnits =
                          _compatibleUnitsFor(invObj['unitOfMeasure']?.toString());
                      if (!compatUnits.contains(line['unit'])) {
                        line['unit'] = compatUnits.first;
                      }
                      final qtyCtrl = line['qtyCtrl'] as TextEditingController;
                      final costCtrl = line['costCtrl'] as TextEditingController;
                      final lineTotal = (double.tryParse(qtyCtrl.text) ?? 0) *
                          (double.tryParse(costCtrl.text) ?? 0);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: DropdownButtonFormField<String>(
                                initialValue: allowedInv.any((x) =>
                                        x['id'].toString() == line['inventoryItemId'])
                                    ? line['inventoryItemId'].toString()
                                    : null,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Item',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                items: allowedInv
                                    .map<DropdownMenuItem<String>>(
                                      (i) => DropdownMenuItem(
                                        value: i['id'].toString(),
                                        child: Text(
                                          '${i['name']} (${i['unitOfMeasure']})',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) {
                                  if (val == null) return;
                                  final chosen = allowedInv.firstWhere(
                                    (x) => x['id'].toString() == val,
                                  );
                                  setDialogState(() {
                                    line['inventoryItemId'] = val;
                                    line['unit'] = _normalizeUnitLabel(
                                      chosen['unitOfMeasure']?.toString(),
                                    );
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: qtyCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Qty',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                onChanged: (_) => setDialogState(() {}),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 78,
                              child: DropdownButtonFormField<String>(
                                initialValue: line['unit'].toString(),
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Unit',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                items: compatUnits
                                    .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) setDialogState(() => line['unit'] = val);
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: costCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Cost (₹)',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                onChanged: (_) => setDialogState(() {}),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('₹${lineTotal.toStringAsFixed(2)}'),
                            if (lines.length > 1)
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 18),
                                onPressed: () => setDialogState(() => lines.removeAt(idx)),
                              ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: taxCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Tax Amount (₹)',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (_) => setDialogState(() {}),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: expDateCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Expected Date (YYYY-MM-DD)',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Notes',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Subtotal: ₹${subtotal.toStringAsFixed(2)}   |   Total: ₹${total.toStringAsFixed(2)}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: lines.isEmpty || selectedSup.isEmpty
                    ? null
                    : () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandPurple,
                  foregroundColor: Colors.white,
                ),
                child: Text(existing == null ? 'Submit PO' : 'Save PO'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true) {
      final payload = <String, dynamic>{
        'supplierId': selectedSup,
        'division': selectedDivision,
        'taxAmount': double.tryParse(taxCtrl.text) ?? 0.0,
        if (expDateCtrl.text.trim().isNotEmpty)
          'expectedDeliveryDate': expDateCtrl.text.trim(),
        if (notesCtrl.text.trim().isNotEmpty) 'notes': notesCtrl.text.trim(),
        'items': lines
            .map((l) => {
                  'inventoryItemId': l['inventoryItemId'],
                  'orderedQuantity':
                      double.tryParse((l['qtyCtrl'] as TextEditingController).text) ??
                          0.0,
                  'unitOfMeasure': l['unit'],
                  'unitCost':
                      double.tryParse((l['costCtrl'] as TextEditingController).text) ??
                          0.0,
                })
            .toList(),
      };
      try {
        if (existing == null) {
          await widget.session.apiClient.createPurchaseOrder(payload);
        } else {
          await widget.session.apiClient
              .updatePurchaseOrder(existing['id'].toString(), payload);
        }
        await _load();
      } on AdminApiException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.coral),
        );
      }
    }
  }

  Future<void> _poDetailsDialog(Map<String, dynamic> po) async {
    final items = (po['items'] as List?) ?? [];
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${po['poNumber']} Details'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Supplier: ${po['supplier']?['name']}'),
                Text('Division: ${_divisionLabel(po['division']?.toString())}'),
                Text('Status: ${po['status']}'),
                Text('Subtotal: ₹${po['subtotal']} | Tax: ₹${po['taxAmount']} | Total: ₹${po['totalAmount']}'),
                if (po['approvedBy'] != null)
                  Text('Approved By: ${po['approvedBy']['fullName']}'),
                const Divider(height: 20),
                const Text('Line Items', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ...items.map((raw) {
                  final it = raw as Map<String, dynamic>;
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${it['inventoryItem']?['name']} (${it['inventoryItem']?['sku']})'),
                    subtitle: Text(
                      'Ordered: ${it['orderedQuantity']} ${it['unitOfMeasure']} · Received: ${it['receivedQuantity']} ${it['unitOfMeasure']} · Cost: ₹${it['unitCost']}',
                    ),
                    trailing: Text('₹${it['totalCost']}'),
                  );
                }),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  Future<void> _receivePoStockDialog(Map<String, dynamic> po) async {
    final items = (po['items'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>()
        .where(
          (it) =>
              _parseNum(it['orderedQuantity']) - _parseNum(it['receivedQuantity']) >
              0,
        )
        .toList();
    if (items.isEmpty) return;

    final recDateCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().split('T').first,
    );
    final entries = items.map((it) {
      final remaining =
          _parseNum(it['orderedQuantity']) - _parseNum(it['receivedQuantity']);
      return {
        'poItem': it,
        'remaining': remaining,
        'qtyCtrl': TextEditingController(text: remaining.toString()),
        'batchCtrl': TextEditingController(
          text:
              'BATCH-REC-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
        ),
        'expiryCtrl': TextEditingController(),
      };
    }).toList();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Receive Stock for ${po['poNumber']}'),
        content: SizedBox(
          width: 580,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: recDateCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Receiving Date (YYYY-MM-DD)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                ...entries.map((e) {
                  final poItem = e['poItem'] as Map<String, dynamic>;
                  final rem = e['remaining'];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${poItem['inventoryItem']?['name']} (${poItem['unitOfMeasure']})',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Ordered: ${poItem['orderedQuantity']} | Received: ${poItem['receivedQuantity']} | Remaining: $rem',
                            style: const TextStyle(fontSize: 12),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: e['qtyCtrl'] as TextEditingController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Receive Qty',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: e['batchCtrl'] as TextEditingController,
                                  decoration: const InputDecoration(
                                    labelText: 'Batch #',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: e['expiryCtrl'] as TextEditingController,
                                  decoration: const InputDecoration(
                                    labelText: 'Expiry (YYYY-MM-DD)',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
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
      final receivedItems = <Map<String, dynamic>>[];
      for (final e in entries) {
        final poItem = e['poItem'] as Map<String, dynamic>;
        final qty =
            double.tryParse((e['qtyCtrl'] as TextEditingController).text) ?? 0.0;
        if (qty <= 0) continue;
        final batch = (e['batchCtrl'] as TextEditingController).text.trim();
        final exp = (e['expiryCtrl'] as TextEditingController).text.trim();
        receivedItems.add({
          'purchaseOrderItemId': poItem['id'],
          'receivedQuantity': qty,
          if (batch.isNotEmpty) 'batchNumber': batch,
          if (exp.isNotEmpty) 'expiryDate': exp,
        });
      }
      if (receivedItems.isEmpty) return;

      try {
        await widget.session.apiClient.receivePurchaseOrderStock(
          po['id'].toString(),
          {
            'receivedItems': receivedItems,
            if (recDateCtrl.text.trim().isNotEmpty)
              'receivedDate': recDateCtrl.text.trim(),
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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                label: Text('Purchase Orders (${_purchaseOrders.length})'),
                selected: _activeTab == 'PO',
                onSelected: (_) => setState(() => _activeTab = 'PO'),
              ),
              ChoiceChip(
                label: Text('Suppliers (${_suppliers.length})'),
                selected: _activeTab == 'SUPPLIERS',
                onSelected: (_) => setState(() => _activeTab = 'SUPPLIERS'),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: () => _supplierFormDialog(),
                icon: const Icon(Icons.add_business, size: 16),
                label: const Text('Add Supplier'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandPurple,
                  foregroundColor: Colors.white,
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _poFormDialog(),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('New Purchase Order'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandPurple,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          if (_activeTab == 'PO') _buildPoTab(),
          if (_activeTab == 'SUPPLIERS') _buildSuppliersTab(),
        ],
      ),
    );
  }

  Widget _buildPoTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 210,
              child: TextField(
                controller: _poSearchCtrl,
                decoration: const InputDecoration(
                  hintText: 'Search PO # or supplier...',
                  isDense: true,
                  prefixIcon: Icon(Icons.search, size: 18),
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (val) {
                  setState(() => _poSearch = val.trim());
                  _load();
                },
              ),
            ),
            DropdownButton<String>(
              value: _poSupplierId == 'ALL' ||
                      _suppliers.any((s) => s['id'].toString() == _poSupplierId)
                  ? _poSupplierId
                  : 'ALL',
              items: [
                const DropdownMenuItem(value: 'ALL', child: Text('Supplier: All')),
                ..._suppliers.map<DropdownMenuItem<String>>(
                  (s) => DropdownMenuItem(
                    value: s['id'].toString(),
                    child: Text(s['name'].toString()),
                  ),
                ),
              ],
              onChanged: (val) {
                if (val == null) return;
                setState(() => _poSupplierId = val);
                _load();
              },
            ),
            DropdownButton<String>(
              value: _poDivision,
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('Div: All')),
                DropdownMenuItem(value: 'SALADOVA_FRESH', child: Text('SALADOVA Fresh')),
                DropdownMenuItem(
                    value: 'SPICES_ROOTS_PANTRY', child: Text('Spices Roots Pantry')),
              ],
              onChanged: (val) {
                if (val == null) return;
                setState(() => _poDivision = val);
                _load();
              },
            ),
            DropdownButton<String>(
              value: _poStatus,
              items: _poStatuses
                  .map((s) => DropdownMenuItem(value: s, child: Text('Status: $s')))
                  .toList(),
              onChanged: (val) {
                if (val == null) return;
                setState(() => _poStatus = val);
                _load();
              },
            ),
            SizedBox(
              width: 130,
              child: TextField(
                controller: _poFromCtrl,
                decoration: const InputDecoration(
                  hintText: 'From YYYY-MM-DD',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (v) {
                  setState(() => _poFromDate = v.trim());
                  _load();
                },
              ),
            ),
            SizedBox(
              width: 130,
              child: TextField(
                controller: _poToCtrl,
                decoration: const InputDecoration(
                  hintText: 'To YYYY-MM-DD',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (v) {
                  setState(() => _poToDate = v.trim());
                  _load();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.space3),
        if (_purchaseOrders.isEmpty)
          const AdminEmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'No Purchase Orders',
            subtitle: 'No purchase orders match the current filters.',
          )
        else
          ..._purchaseOrders.map((raw) {
            final po = raw as Map<String, dynamic>;
            final st = (po['status'] ?? '').toString();
            final divLabel = _divisionLabel(po['division']?.toString());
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
                  '${po['poNumber']} — ${po['supplier']?['name']} — ₹${po['totalAmount']}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  'Division: $divLabel | Status: $st | Items: ${(po['items'] as List?)?.length ?? 0} | Date: ${po['createdAt'].toString().split('T').first}',
                ),
                trailing: Wrap(
                  spacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'View PO Details',
                      icon: const Icon(Icons.visibility_outlined, size: 18),
                      onPressed: () => _poDetailsDialog(po),
                    ),
                    if (st == 'DRAFT' || st == 'PENDING_APPROVAL')
                      IconButton(
                        tooltip: 'Edit PO',
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () => _poFormDialog(existing: po),
                      ),
                    SaladovaNutritionBadge(text: st),
                    if (st == 'PENDING_APPROVAL' || st == 'DRAFT')
                      ElevatedButton(
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            await widget.session.apiClient
                                .approvePurchaseOrder(po['id'].toString());
                            await _load();
                          } on AdminApiException catch (e) {
                            if (!mounted) return;
                            messenger.showSnackBar(SnackBar(content: Text(e.message)));
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.electricLime,
                          foregroundColor: AppColors.darkCharcoal,
                        ),
                        child: const Text('Approve PO'),
                      ),
                    if (st == 'APPROVED')
                      OutlinedButton(
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            await widget.session.apiClient
                                .markPoOrdered(po['id'].toString());
                            await _load();
                          } on AdminApiException catch (e) {
                            if (!mounted) return;
                            messenger.showSnackBar(SnackBar(content: Text(e.message)));
                          }
                        },
                        child: const Text('Mark Ordered'),
                      ),
                    if (st == 'APPROVED' ||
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
                    if (st == 'DRAFT' ||
                        st == 'PENDING_APPROVAL' ||
                        st == 'APPROVED' ||
                        st == 'ORDERED')
                      IconButton(
                        tooltip: 'Cancel PO',
                        icon: const Icon(Icons.cancel_outlined,
                            size: 18, color: AppColors.coral),
                        onPressed: () async {
                          try {
                            await widget.session.apiClient
                                .cancelPurchaseOrder(po['id'].toString());
                            await _load();
                          } on AdminApiException catch (e) {
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.message)),
                            );
                          }
                        },
                      ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildSuppliersTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 220,
              child: TextField(
                controller: _supSearchCtrl,
                decoration: const InputDecoration(
                  hintText: 'Search supplier name, code, phone...',
                  isDense: true,
                  prefixIcon: Icon(Icons.search, size: 18),
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (val) {
                  setState(() => _supSearch = val.trim());
                  _load();
                },
              ),
            ),
            DropdownButton<String>(
              value: _supDivision,
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('Divisions: All')),
                DropdownMenuItem(value: 'SALADOVA_FRESH', child: Text('SALADOVA Fresh')),
                DropdownMenuItem(
                    value: 'SPICES_ROOTS_PANTRY', child: Text('Spices Roots Pantry')),
              ],
              onChanged: (val) {
                if (val == null) return;
                setState(() => _supDivision = val);
                _load();
              },
            ),
            DropdownButton<String>(
              value: _supActiveFilter,
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('Status: All')),
                DropdownMenuItem(value: 'true', child: Text('Active Only')),
                DropdownMenuItem(value: 'false', child: Text('Inactive Only')),
              ],
              onChanged: (val) {
                if (val == null) return;
                setState(() => _supActiveFilter = val);
                _load();
              },
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.space3),
        if (_suppliers.isEmpty)
          const AdminEmptyState(
            icon: Icons.storefront_outlined,
            title: 'No Suppliers Found',
            subtitle: 'Register a supplier or adjust your filters.',
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Code')),
                DataColumn(label: Text('Supplier Name')),
                DataColumn(label: Text('Divisions')),
                DataColumn(label: Text('Contact')),
                DataColumn(label: Text('Phone / Email')),
                DataColumn(label: Text('POs')),
                DataColumn(label: Text('Status')),
                DataColumn(label: Text('Actions')),
              ],
              rows: _suppliers.map<DataRow>((raw) {
                final s = raw as Map<String, dynamic>;
                final divs = ((s['divisions'] as List?) ?? [])
                    .map((d) => _divisionLabel(d.toString()))
                    .join(', ');
                final active = s['isActive'] != false;
                final poCount = s['_count']?['purchaseOrders'] ?? 0;
                return DataRow(
                  cells: [
                    DataCell(Text((s['code'] ?? '').toString())),
                    DataCell(
                      Text(
                        (s['name'] ?? '').toString(),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    DataCell(Text(divs.isEmpty ? 'All / Unclassified' : divs)),
                    DataCell(Text((s['contactPerson'] ?? '-').toString())),
                    DataCell(
                      Text(
                        '${s['phone'] ?? '-'} · ${s['email'] ?? '-'}',
                      ),
                    ),
                    DataCell(Text('$poCount')),
                    DataCell(
                      SaladovaNutritionBadge(
                        text: active ? 'ACTIVE' : 'INACTIVE',
                      ),
                    ),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'View Details & History',
                            icon: const Icon(Icons.history, size: 18),
                            onPressed: () => _supplierDetailsDialog(s),
                          ),
                          IconButton(
                            tooltip: 'Edit Supplier',
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () => _supplierFormDialog(existing: s),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
      ],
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
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unexpected error: $e';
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
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unexpected error: $e';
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
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unexpected error: $e';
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
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unexpected error: $e';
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
