import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_role.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/design/admin_design_system.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../models/dashboard_snapshot.dart';
import '../services/dashboard_service.dart';

class DashboardScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const DashboardScreen({
    super.key,
    required this.session,
    required this.refreshToken,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final DashboardService _service;
  DashboardSnapshot? _snapshot;
  bool _isLoading = true;
  bool _isHydratingSecondary = false;
  String? _loadError;
  int _loadEpoch = 0;

  @override
  void initState() {
    super.initState();
    _service = DashboardService(widget.session.apiClient);
    final role = widget.session.currentRole ?? AdminRoleType.staff;
    final cached = _service.getFreshCachedSnapshot(role);
    if (cached != null) {
      _snapshot = cached;
      _isLoading = false;
    }
    _load(forceRefresh: false);
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _load(forceRefresh: true);
    }
  }

  Future<void> _load({required bool forceRefresh}) async {
    final role = widget.session.currentRole ?? AdminRoleType.staff;
    final epoch = ++_loadEpoch;

    if (forceRefresh || _snapshot == null) {
      setState(() {
        _isLoading = _snapshot == null;
        _isHydratingSecondary = true;
        _loadError = null;
      });
    }

    try {
      await _service.loadDashboardProgressive(
        role,
        (snap) {
          if (!mounted || epoch != _loadEpoch) return;
          final hasSecondary = snap.inventoryValuation != null ||
              snap.lowStockAlerts != null ||
              snap.deliveryDashboard != null;
          setState(() {
            _snapshot = snap;
            _isLoading = false;
            _isHydratingSecondary = !hasSecondary;
            _loadError = null;
          });
        },
        forceRefresh: forceRefresh,
      );
    } on AdminApiException catch (e) {
      if (mounted && epoch == _loadEpoch) {
        setState(() => _loadError = e.message);
      }
    } catch (e) {
      if (mounted && epoch == _loadEpoch) {
        setState(() => _loadError = 'Unable to load dashboard: $e');
      }
    } finally {
      if (mounted && epoch == _loadEpoch) {
        setState(() {
          _isLoading = false;
          _isHydratingSecondary = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.session.currentRole ?? AdminRoleType.staff;
    final snap = _snapshot;

    if (_isLoading && snap == null) {
      return const SingleChildScrollView(
        child: AdminDashboardSkeleton(),
      );
    }

    if (snap == null) {
      return AdminEmptyState(
        icon: Icons.space_dashboard_outlined,
        title: 'Unable to load Operations Dashboard',
        subtitle:
            _loadError ?? 'Could not retrieve production metrics from the backend.',
        action: ElevatedButton.icon(
          onPressed: () => _load(forceRefresh: true),
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Retry'),
        ),
      );
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isHydratingSecondary) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: const LinearProgressIndicator(
                minHeight: 3,
                backgroundColor: AdminColors.primarySoft,
                color: AdminColors.primary,
              ),
            ),
            const SizedBox(height: 14),
          ],
          _buildCommandHeader(snap),
          const SizedBox(height: 20),
          if (snap.errors.isNotEmpty) ...[
            AdminErrorBanner(
              message:
                  'Some panels returned warnings: ${snap.errors.take(2).join(" • ")}',
              onRetry: () => _load(forceRefresh: true),
            ),
            const SizedBox(height: 18),
          ],
          _buildKpiGrid(context, snap, role),
          const SizedBox(height: 24),
          _buildQuickActions(context, snap, role),
          const SizedBox(height: 24),
          _buildOperationalPanels(context, snap),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildCommandHeader(DashboardSnapshot snap) {
    final syncedTime =
        '${snap.loadedAt.hour.toString().padLeft(2, '0')}:${snap.loadedAt.minute.toString().padLeft(2, '0')}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF281744), Color(0xFF4B146B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: AdminShadows.elevated,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 680;
          final left = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.electricLime.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: AppColors.electricLime.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: AppColors.electricLime,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'E-Commerce Storefront',
                          style: AppTypography.caption.copyWith(
                            color: AppColors.electricLime,
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Operations Command Center',
                style: AppTypography.heading1.copyWith(
                  color: AppColors.pureWhite,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Live order flow, inventory health, shipping zones, and fulfilment status.',
                style: AppTypography.bodyBase.copyWith(
                  color: const Color(0xFFD6CEE8),
                ),
              ),
            ],
          );

          final right = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 15,
                      color: Color(0xFFD6CEE8),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Synced $syncedTime',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.pureWhite,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                onPressed: () => _load(forceRefresh: true),
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('Sync Now'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.electricLime,
                  foregroundColor: AppColors.darkCharcoal,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: AppTypography.bodySmall.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          );

          if (isCompact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [left, const SizedBox(height: 16), right],
            );
          }

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: left),
              const SizedBox(width: 16),
              right,
            ],
          );
        },
      ),
    );
  }

  Widget _buildKpiGrid(
    BuildContext context,
    DashboardSnapshot snap,
    AdminRoleType role,
  ) {
    final km = snap.kitchenMetrics ?? {};
    final am = snap.adminMetrics ?? {};
    final val = snap.inventoryValuation ?? {};
    final salesSummary =
        (snap.salesReport?['summary'] as Map<String, dynamic>?) ?? {};

    final totalOrdersToday =
        (km['totalTodayOrders'] ?? am['totalOrdersToday'] ?? 0) as num;
    final deliveredToday = (km['deliveredCount'] ?? 0) as num;

    final collectedSales =
        (salesSummary['totalRevenue'] ?? am['dailyRevenue'] ?? 0) as num;
    final bookedSales = (salesSummary['grossBookedRevenue'] ?? 0) as num;
    final pendingSales = (salesSummary['pendingCollectionRevenue'] ?? 0) as num;

    final pendingOrders = ((km['receivedCount'] ?? 0) as num) +
        ((km['confirmedCount'] ?? 0) as num) +
        ((km['preparingCount'] ?? 0) as num);
    final readyDispatch = (km['readyDispatchCount'] ?? 0) as num;

    final lowStockCount =
        (val['lowStockCount'] ?? am['lowStockCount'] ?? 0) as num;
    final stockVal = (val['totalStockValuation'] ?? 0) as num;

    final cards = <Widget>[
      AdminKpiCard(
        label: 'Today\'s Orders',
        value: totalOrdersToday.toString(),
        subtitle: '$deliveredToday delivered today',
        icon: Icons.shopping_bag_outlined,
        accentColor: AdminColors.primary,
        badgeText: totalOrdersToday > 0 ? 'Live' : 'No orders',
        badgeTone:
            totalOrdersToday > 0 ? AdminBadgeTone.purple : AdminBadgeTone.neutral,
        onTap: () => context.go(AdminNavSection.orders.routePath),
      ),
      if (role.isOwnerAdmin)
        AdminKpiCard(
          label: 'Collected Sales',
          value: '₹${collectedSales.toStringAsFixed(0)}',
          subtitle:
              'Booked ₹${bookedSales.toStringAsFixed(0)} • Pending ₹${pendingSales.toStringAsFixed(0)}',
          icon: Icons.payments_outlined,
          accentColor: AdminColors.successText,
          badgeText: 'Paid',
          badgeTone: AdminBadgeTone.success,
          onTap: () => context.go(AdminNavSection.reports.routePath),
        ),
      AdminKpiCard(
        label: 'Pending Orders',
        value: pendingOrders.toString(),
        subtitle: '$readyDispatch ready for dispatch',
        icon: Icons.pending_actions_outlined,
        accentColor: AdminColors.warningText,
        badgeText: pendingOrders > 0 ? 'In Queue' : 'Clear',
        badgeTone:
            pendingOrders > 0 ? AdminBadgeTone.warning : AdminBadgeTone.success,
        onTap: () => context.go(AdminNavSection.orders.routePath),
      ),
      AdminKpiCard(
        label: 'Low-Stock Alerts',
        value: lowStockCount.toString(),
        subtitle: 'Stock valuation ₹${stockVal.toStringAsFixed(0)}',
        icon: Icons.inventory_2_outlined,
        accentColor:
            lowStockCount > 0 ? AdminColors.errorText : AdminColors.successText,
        badgeText: lowStockCount > 0 ? 'Action Needed' : 'Healthy',
        badgeTone:
            lowStockCount > 0 ? AdminBadgeTone.error : AdminBadgeTone.success,
        onTap: () => context.go(AdminNavSection.inventory.routePath),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 1040
            ? 3
            : (constraints.maxWidth >= 660 ? 2 : 1);
        final cardWidth = (constraints.maxWidth - (16 * (cols - 1))) / cols;
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: cards
              .map((c) => SizedBox(width: cardWidth, child: c))
              .toList(),
        );
      },
    );
  }

  Widget _buildQuickActions(
    BuildContext context,
    DashboardSnapshot snap,
    AdminRoleType role,
  ) {
    final lowStockCount = (snap.inventoryValuation?['lowStockCount'] ??
        snap.adminMetrics?['lowStockCount'] ??
        0) as num;

    final actions = <({String label, IconData icon, String route, bool alert})>[
      (
        label: 'Orders & Fulfilment',
        icon: Icons.shopping_bag_outlined,
        route: AdminNavSection.orders.routePath,
        alert: false,
      ),
      (
        label: lowStockCount > 0
            ? 'Inventory ($lowStockCount Alerts)'
            : 'Inventory & Stock',
        icon: Icons.inventory_2_outlined,
        route: AdminNavSection.inventory.routePath,
        alert: lowStockCount > 0,
      ),
      if (role.isOwnerAdmin)
        (
          label: 'Shipping Zones',
          icon: Icons.local_shipping_outlined,
          route: AdminNavSection.shipping.routePath,
          alert: false,
        ),
      if (role.isOwnerAdmin)
        (
          label: 'Coupons & Promos',
          icon: Icons.local_offer_outlined,
          route: AdminNavSection.coupons.routePath,
          alert: false,
        ),
      (
        label: 'Customers',
        icon: Icons.people_outline_rounded,
        route: AdminNavSection.customers.routePath,
        alert: false,
      ),
      if (role.isOwnerAdmin)
        (
          label: 'Catalog Products',
          icon: Icons.lunch_dining_outlined,
          route: AdminNavSection.products.routePath,
          alert: false,
        ),
    ];

    return AdminSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AdminSectionHeader(
            title: 'Quick Actions',
            subtitle: 'Jump directly to daily operational workflows',
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: actions.map((a) {
              return OutlinedButton.icon(
                onPressed: () => context.go(a.route),
                icon: Icon(
                  a.icon,
                  size: 17,
                  color: a.alert ? AdminColors.errorText : AdminColors.primary,
                ),
                label: Text(a.label),
                style: OutlinedButton.styleFrom(
                  foregroundColor: a.alert
                      ? AdminColors.errorText
                      : AdminColors.textPrimary,
                  backgroundColor:
                      a.alert ? AdminColors.errorBg : AdminColors.surfaceSubtle,
                  side: BorderSide(
                    color: a.alert
                        ? AdminColors.errorText.withValues(alpha: 0.3)
                        : AdminColors.cardBorder,
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: AppTypography.bodySmall.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildOperationalPanels(BuildContext context, DashboardSnapshot snap) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoCol = constraints.maxWidth >= 900;
        final panelWidth =
            twoCol ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth;

        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            SizedBox(width: panelWidth, child: _buildOrderStatusPanel(context, snap)),
            SizedBox(width: panelWidth, child: _buildInventoryAlertsPanel(context, snap)),
          ],
        );
      },
    );
  }

  Widget _buildOrderStatusPanel(BuildContext context, DashboardSnapshot snap) {
    final km = snap.kitchenMetrics ?? {};
    final total = ((km['totalTodayOrders'] ?? 0) as num).toDouble();
    final statuses = [
      ('Received', (km['receivedCount'] ?? 0) as num, AdminColors.infoText),
      ('Confirmed', (km['confirmedCount'] ?? 0) as num, AdminColors.primary),
      ('Preparing', (km['preparingCount'] ?? 0) as num, AdminColors.warningText),
      ('Ready', (km['readyDispatchCount'] ?? 0) as num, AppColors.digitalLavender),
      ('Dispatched', (km['dispatchedCount'] ?? 0) as num, AppColors.coral),
      ('Delivered', (km['deliveredCount'] ?? 0) as num, AdminColors.successText),
    ];

    return AdminSurfaceCard(
      title: 'Order Status Distribution',
      subtitle: 'Today\'s order pipeline across fulfilment stages',
      trailing: TextButton(
        onPressed: () => context.go(AdminNavSection.orders.routePath),
        child: const Text('View Orders'),
      ),
      child: Column(
        children: statuses.map((item) {
          final frac = total > 0 ? (item.$2 / total).clamp(0.0, 1.0) : 0.0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 88,
                  child: Text(
                    item.$1,
                    style: AppTypography.bodySmall.copyWith(
                      color: AdminColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: frac,
                      minHeight: 7,
                      backgroundColor: AdminColors.surfaceSubtle,
                      color: item.$3,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 30,
                  child: Text(
                    '${item.$2}',
                    textAlign: TextAlign.right,
                    style: AppTypography.bodySmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AdminColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildInventoryAlertsPanel(
      BuildContext context, DashboardSnapshot snap) {
    final alerts = snap.lowStockAlerts;

    return AdminSurfaceCard(
      title: 'Inventory Alerts',
      subtitle: 'Ingredients at or below reorder threshold',
      trailing: TextButton(
        onPressed: () => context.go(AdminNavSection.inventory.routePath),
        child: const Text('Manage Stock'),
      ),
      child: alerts == null
          ? const Column(
              children: [
                AdminSkeletonBox(height: 16),
                SizedBox(height: 10),
                AdminSkeletonBox(height: 16),
                SizedBox(height: 10),
                AdminSkeletonBox(height: 16),
              ],
            )
          : alerts.isEmpty
              ? const Row(
                  children: [
                    AdminStatusBadge(
                      label: 'All inventory levels healthy',
                      tone: AdminBadgeTone.success,
                      icon: Icons.check_circle_outline_rounded,
                    ),
                  ],
                )
              : Column(
                  children: alerts.take(5).map((item) {
                    final m = item as Map<String, dynamic>;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${m['name'] ?? 'Item'}',
                              style: AppTypography.bodyBase.copyWith(
                                fontWeight: FontWeight.w600,
                                color: AdminColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          AdminStatusBadge(
                            label:
                                '${m['availableStock'] ?? 0} / ${m['reorderLevel'] ?? 0} ${m['unit'] ?? ''}',
                            tone: AdminBadgeTone.error,
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
    );
  }

}
