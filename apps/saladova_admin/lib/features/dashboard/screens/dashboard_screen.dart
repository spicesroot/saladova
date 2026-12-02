import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/auth/admin_role.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../models/dashboard_snapshot.dart';
import '../services/dashboard_service.dart';

class DashboardScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const DashboardScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final DashboardService _service;
  DashboardSnapshot? _snapshot;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _service = DashboardService(widget.session.apiClient);
    _load();
  }

  @override
  void didUpdateWidget(DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _load(forceRefresh: true);
    }
  }

  Future<void> _load({bool forceRefresh = false}) async {
    final role = widget.session.currentRole ?? AdminRoleType.staff;
    if (!forceRefresh) {
      final cached = _service.getFreshCachedSnapshot(role);
      if (cached != null) {
        setState(() {
          _snapshot = cached;
          _isLoading = false;
        });
        return;
      }
    }
    setState(() => _isLoading = true);
    await _service.loadDashboardProgressive(
      role,
      (snap) {
        if (!mounted) return;
        setState(() {
          _snapshot = snap;
          _isLoading = false;
        });
      },
      forceRefresh: forceRefresh,
    );
  }

  String _numDisplay(dynamic val, {String prefix = '', String unavailable = '—'}) {
    if (val == null) return unavailable;
    if (val is num) {
      if (val == val.roundToDouble()) return '$prefix${val.toInt()}';
      return '$prefix${val.toStringAsFixed(2)}';
    }
    final parsed = num.tryParse(val.toString());
    if (parsed == null) return unavailable;
    return parsed == parsed.roundToDouble()
        ? '$prefix${parsed.toInt()}'
        : '$prefix${parsed.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _snapshot == null) {
      return const AdminLoadingView(label: 'Loading real-time operations data...');
    }

    final snap = _snapshot!;
    final role = widget.session.currentRole ?? AdminRoleType.staff;
    if (!snap.hasAnyData && snap.hasErrors) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: AdminErrorBanner(
            message: snap.errors.join('\n'),
            onRetry: _load,
          ),
        ),
      );
    }

    final km = snap.kitchenMetrics;
    final am = snap.adminMetrics;
    final val = snap.inventoryValuation;
    final sub = snap.subscriptionDashboard;
    final salesSummary = snap.salesReport?['summary'] as Map<String, dynamic>?;
    final deliveryMetrics =
        snap.deliveryDashboard?['metrics'] as Map<String, dynamic>?;

    final todayOrders = km?['totalTodayOrders'] ?? am?['totalOrdersToday'];
    final pendingOrders = km == null
        ? null
        : ((km['receivedCount'] as num?) ?? 0) +
            ((km['confirmedCount'] as num?) ?? 0) +
            ((km['preparingCount'] as num?) ?? 0);
    final lowStockCount = val?['lowStockCount'] ?? am?['lowStockCount'];
    final activeSubsValue = role.isOwnerAdmin
        ? (sub?['active'] ?? am?['activeSubscriptions'])
        : km?['scheduledSubsCount'];

    final capacity = snap.kitchen?.dailyCapacityOrders;
    final mealsToPrepare = km?['totalMealsToPrepare'];
    final capacityDisplay = capacity == null
        ? '—'
        : (mealsToPrepare != null ? '$mealsToPrepare / $capacity' : '$capacity');

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.only(bottom: AppSpacing.space3),
                child: LinearProgressIndicator(
                  color: AppColors.brandPurple,
                  backgroundColor: AppColors.lavenderLight,
                ),
              ),
            if (snap.hasErrors) ...[
              AdminErrorBanner(
                message: 'Some dashboard feeds failed to load:\n${snap.errors.join('\n')}',
                onRetry: _load,
              ),
              const SizedBox(height: AppSpacing.space4),
            ],

            // 1. OPERATIONS OVERVIEW KPIs
            const Text('Operations Overview', style: AppTypography.heading3),
            const SizedBox(height: AppSpacing.space3),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 1060
                    ? 3
                    : (constraints.maxWidth >= 680 ? 2 : 1);
                final cards = <Widget>[
                  _MetricTile(
                    title: "Today's Orders",
                    value: _numDisplay(todayOrders),
                    subtitle: km != null
                        ? '${_numDisplay(km['deliveredCount'], unavailable: '0')} delivered today'
                        : 'Feed unavailable',
                    icon: Icons.receipt_long_outlined,
                    accent: AppColors.brandPurple,
                  ),
                  if (role.isOwnerAdmin)
                    _MetricTile(
                      title: "Today's Collected Sales",
                      value: _numDisplay(
                        salesSummary?['totalRevenue'] ?? am?['dailyRevenue'],
                        prefix: '₹',
                      ),
                      subtitle: salesSummary != null
                          ? 'Booked: ${_numDisplay(salesSummary['bookedRevenue'], prefix: '₹')} • Pending: ${_numDisplay(salesSummary['pendingRevenue'], prefix: '₹')}'
                          : 'Sales summary unavailable',
                      icon: Icons.currency_rupee_rounded,
                      accent: const Color(0xFF398B36),
                    ),
                  _MetricTile(
                    title: role.isOwnerAdmin
                        ? 'Active Subscriptions'
                        : 'Scheduled Sub Meals',
                    value: _numDisplay(activeSubsValue),
                    subtitle: role.isOwnerAdmin && sub != null
                        ? '${_numDisplay(sub['scheduledToday'], unavailable: '0')} scheduled today • ${_numDisplay(sub['pendingPayment'], unavailable: '0')} pending payment'
                        : 'Today prepaid subscription deliveries',
                    icon: Icons.calendar_month_outlined,
                    accent: AppColors.brandPurple,
                  ),
                  _MetricTile(
                    title: 'Kitchen Capacity',
                    value: capacityDisplay,
                    subtitle: snap.kitchen != null
                        ? '${snap.kitchen!.name} (${snap.kitchen!.openingTime}–${snap.kitchen!.closingTime})'
                        : 'No active kitchen configured',
                    icon: Icons.soup_kitchen_outlined,
                    accent: AppColors.darkCharcoal,
                  ),
                  _MetricTile(
                    title: 'Pending Orders',
                    value: _numDisplay(pendingOrders),
                    subtitle: km != null
                        ? '${_numDisplay(km['readyDispatchCount'], unavailable: '0')} ready for dispatch'
                        : 'Queue unavailable',
                    icon: Icons.pending_actions_outlined,
                    accent: AppColors.coral,
                  ),
                  _MetricTile(
                    title: 'Low Stock Alerts',
                    value: _numDisplay(lowStockCount),
                    subtitle: val != null
                        ? 'Stock value: ${_numDisplay(val['totalStockValuation'], prefix: '₹')}'
                        : 'Inventory feed unavailable',
                    icon: Icons.warning_amber_rounded,
                    accent: AppColors.coral,
                  ),
                ];

                const gap = AppSpacing.space4;
                final cardWidth =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: cards
                      .map((c) => SizedBox(width: cardWidth, child: c))
                      .toList(),
                );
              },
            ),

            const SizedBox(height: AppSpacing.space6),

            // 2. QUICK ACTIONS
            const Text('Quick Actions', style: AppTypography.heading3),
            const SizedBox(height: AppSpacing.space3),
            Wrap(
              spacing: AppSpacing.space3,
              runSpacing: AppSpacing.space3,
              children: [
                ElevatedButton.icon(
                  onPressed: () => context.go(AdminNavSection.orders.routePath),
                  icon: const Icon(Icons.shopping_bag_outlined, size: 17),
                  label: const Text('View Orders'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brandPurple,
                    foregroundColor: AppColors.pureWhite,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go(AdminNavSection.customers.routePath),
                  icon: const Icon(Icons.people_outline, size: 17),
                  label: const Text('Customers'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go(AdminNavSection.kitchen.routePath),
                  icon: const Icon(Icons.soup_kitchen_outlined, size: 17),
                  label: const Text('Kitchen'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go(AdminNavSection.inventory.routePath),
                  icon: const Icon(Icons.inventory_2_outlined, size: 17),
                  label: Text(
                    lowStockCount != null
                        ? 'Inventory ($lowStockCount Low)'
                        : 'Inventory',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go(AdminNavSection.delivery.routePath),
                  icon: const Icon(Icons.local_shipping_outlined, size: 17),
                  label: const Text('Delivery'),
                ),
              ],
            ),

            const SizedBox(height: AppSpacing.space6),

            // 3. OPERATIONAL SUMMARY (Kitchen, Order Status, Inventory Alerts, Delivery)
            const Text('Operational Summary', style: AppTypography.heading3),
            const SizedBox(height: AppSpacing.space3),
            LayoutBuilder(
              builder: (context, constraints) {
                final twoCols = constraints.maxWidth >= 900;
                final panelWidth = twoCols
                    ? (constraints.maxWidth - AppSpacing.space4) / 2
                    : constraints.maxWidth;

                return Wrap(
                  spacing: AppSpacing.space4,
                  runSpacing: AppSpacing.space4,
                  children: [
                    SizedBox(
                      width: panelWidth,
                      child: _buildKitchenActivityPanel(snap),
                    ),
                    SizedBox(
                      width: panelWidth,
                      child: _buildOrderStatusPanel(km),
                    ),
                    SizedBox(
                      width: panelWidth,
                      child: _buildInventoryAlertsPanel(snap.lowStockAlerts),
                    ),
                    SizedBox(
                      width: panelWidth,
                      child: _buildDeliveryOverviewPanel(deliveryMetrics),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKitchenActivityPanel(DashboardSnapshot snap) {
    final k = snap.kitchen;
    final km = snap.kitchenMetrics;
    return _SummaryPanel(
      title: "Today's Kitchen Activity",
      badge: k != null ? 'RADIUS ${k.serviceRadiusKm.toStringAsFixed(1)} KM' : null,
      child: (k == null && km == null)
          ? const AdminEmptyState(
              icon: Icons.soup_kitchen_outlined,
              title: 'No Kitchen Activity Data',
              subtitle: 'No active launch kitchen or today metrics returned.',
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (k != null)
                  Text(
                    '${k.name} (${k.code})',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                if (k != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Operating Window: ${k.openingTime} – ${k.closingTime} • Daily Limit: ${k.dailyCapacityOrders} orders',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 12),
                ],
                _kvRow('Total Meals To Prepare', _numDisplay(km?['totalMealsToPrepare'])),
                _kvRow('Active Preparation Batches', _numDisplay(km?['activeBatches'])),
                _kvRow('Scheduled Subscription Meals', _numDisplay(km?['scheduledSubsCount'])),
              ],
            ),
    );
  }

  Widget _buildOrderStatusPanel(Map<String, dynamic>? km) {
    if (km == null) {
      return const _SummaryPanel(
        title: 'Order Status Summary',
        child: AdminEmptyState(
          icon: Icons.receipt_long_outlined,
          title: 'Order Breakdown Unavailable',
          subtitle: 'Could not load order status counts from kitchen dashboard.',
        ),
      );
    }
    return _SummaryPanel(
      title: 'Order Status Summary (Today)',
      child: Column(
        children: [
          _kvRow('Received', _numDisplay(km['receivedCount'])),
          _kvRow('Confirmed', _numDisplay(km['confirmedCount'])),
          _kvRow('Preparing', _numDisplay(km['preparingCount'])),
          _kvRow('Ready for Dispatch', _numDisplay(km['readyDispatchCount'])),
          _kvRow('Dispatched', _numDisplay(km['dispatchedCount'])),
          _kvRow('Delivered', _numDisplay(km['deliveredCount'])),
        ],
      ),
    );
  }

  Widget _buildInventoryAlertsPanel(List<dynamic>? alerts) {
    return _SummaryPanel(
      title: 'Inventory Alerts',
      badge: alerts != null ? '${alerts.length} ALERTS' : null,
      child: alerts == null
          ? const AdminEmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'Alerts Unavailable',
              subtitle: 'Inventory alert feed did not return data.',
            )
          : alerts.isEmpty
              ? const AdminEmptyState(
                  icon: Icons.check_circle_outline,
                  title: 'No Low-Stock Alerts',
                  subtitle: 'All tracked ingredients are above reorder thresholds.',
                )
              : Column(
                  children: alerts.take(5).map((item) {
                    final map = item as Map<String, dynamic>;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${map['name'] ?? ''} (${map['sku'] ?? ''})',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${map['availableStock'] ?? 0} / ${map['reorderLevel'] ?? 0} ${map['unitOfMeasure'] ?? ''}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.coral,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
    );
  }

  Widget _buildDeliveryOverviewPanel(Map<String, dynamic>? deliveryMetrics) {
    return _SummaryPanel(
      title: 'Delivery Overview',
      child: deliveryMetrics == null
          ? const AdminEmptyState(
              icon: Icons.local_shipping_outlined,
              title: 'Delivery Metrics Unavailable',
              subtitle: 'Unable to retrieve dispatch queue metrics.',
            )
          : Column(
              children: [
                _kvRow('Ready Orders at Kitchen', _numDisplay(deliveryMetrics['readyOrders'])),
                _kvRow('Out For Delivery', _numDisplay(deliveryMetrics['outForDelivery'])),
                _kvRow(
                  'Completed Today',
                  _numDisplay(deliveryMetrics['deliveredToday']),
                ),
              ],
            ),
    );
  }

  Widget _kvRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
          Text(value, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accent;

  const _MetricTile({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.space4),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              Icon(icon, size: 18, color: accent),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: AppTypography.heading1.copyWith(
              fontSize: 22,
              color: AppColors.darkCharcoal,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _SummaryPanel extends StatelessWidget {
  final String title;
  final String? badge;
  final Widget child;

  const _SummaryPanel({
    required this.title,
    required this.child,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return SaladovaCard(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.space5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(title, style: AppTypography.heading3),
                ),
                if (badge != null) SaladovaLavenderBadge(text: badge!),
              ],
            ),
            const SizedBox(height: AppSpacing.space3),
            child,
          ],
        ),
      ),
    );
  }
}
