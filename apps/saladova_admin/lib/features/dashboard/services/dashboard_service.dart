import '../../../core/api/admin_api_client.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_role.dart';
import '../models/dashboard_snapshot.dart';

class DashboardService {
  static DashboardSnapshot? _cachedSnapshot;
  static AdminRoleType? _cachedRole;
  static DateTime? _cachedAt;
  static const Duration _cacheTtl = Duration(seconds: 30);

  final AdminApiClient apiClient;

  const DashboardService(this.apiClient);

  DashboardSnapshot? getFreshCachedSnapshot(AdminRoleType role) {
    final snap = _cachedSnapshot;
    final at = _cachedAt;
    if (snap == null || at == null || _cachedRole != role) return null;
    if (DateTime.now().difference(at) > _cacheTtl) return null;
    return snap;
  }

  static void invalidateCache() {
    _cachedSnapshot = null;
    _cachedRole = null;
    _cachedAt = null;
  }

  Future<DashboardSnapshot> loadDashboard(AdminRoleType role) async {
    DashboardSnapshot? latest;
    await loadDashboardProgressive(role, (snap) {
      latest = snap;
    });
    return latest!;
  }

  /// Progressive 2-stage loader:
  /// Stage 1 fetches critical KPIs (kitchen + admin metrics) so the dashboard
  /// becomes usable immediately.
  /// Stage 2 fetches secondary panels (inventory, delivery, subscriptions, sales)
  /// concurrently in the background without blocking initial render.
  Future<void> loadDashboardProgressive(
    AdminRoleType role,
    void Function(DashboardSnapshot snapshot) onUpdate, {
    bool forceRefresh = false,
  }) async {
    if (forceRefresh) {
      apiClient.invalidateCache();
    } else {
      final cached = getFreshCachedSnapshot(role);
      if (cached != null) {
        onUpdate(cached);
        return;
      }
    }

    // Primary fast path: single aggregated endpoint (1 Vercel lambda, 1 guard check)
    try {
      final summary = await apiClient.getAdminDashboardSummary();
      final kitchenData = summary['kitchenDashboard'] as Map<String, dynamic>?;
      final kitchenJson = kitchenData?['kitchen'] as Map<String, dynamic>?;
      final parsedKitchen = kitchenJson != null
          ? DashboardKitchenInfo.fromJson(kitchenJson)
          : null;
      final parsedKitchenMetrics =
          kitchenData?['metrics'] as Map<String, dynamic>?;
      final panelErrorsRaw = summary['errors'] as List<dynamic>? ?? const [];
      final panelErrors = panelErrorsRaw
          .map((e) => e is Map
              ? '${e['panel'] ?? 'Panel'}: ${e['message'] ?? 'Unavailable'}'
              : e.toString())
          .toList();

      final fullSnapshot = DashboardSnapshot(
        kitchen: parsedKitchen,
        kitchenMetrics: parsedKitchenMetrics,
        adminMetrics: summary['adminMetrics'] as Map<String, dynamic>?,
        inventoryValuation:
            summary['inventoryValuation'] as Map<String, dynamic>?,
        lowStockAlerts: summary['lowStockAlerts'] as List<dynamic>?,
        deliveryDashboard: summary['deliveryDashboard'] as Map<String, dynamic>?,
        subscriptionDashboard:
            summary['subscriptionDashboard'] as Map<String, dynamic>?,
        salesReport: summary['salesReport'] as Map<String, dynamic>?,
        errors: panelErrors,
        loadedAt: DateTime.now(),
      );

      _cachedSnapshot = fullSnapshot;
      _cachedRole = role;
      _cachedAt = DateTime.now();
      onUpdate(fullSnapshot);
      return;
    } on AdminApiException catch (e) {
      if (e.statusCode != 404) {
        rethrow;
      }
      // Fall back to legacy multi-endpoint fetch only if /dashboard/summary is 404
    }

    final errors = <String>[];

    Future<T?> safeFetch<T>(String label, Future<T> Function() fn) async {
      try {
        return await fn();
      } on AdminApiException catch (e) {
        if (!e.isForbidden) {
          errors.add('$label: ${e.message}');
        }
        return null;
      } catch (e) {
        errors.add('$label: $e');
        return null;
      }
    }

    // Fire Stage 1 and Stage 2 simultaneously so total wall-clock time is max(...) instead of Stage1 + Stage2
    final stage1Future = Future.wait<dynamic>([
      safeFetch('Kitchen Dashboard', apiClient.getKitchenDashboard),
      safeFetch('Operations Metrics', apiClient.getAdminDashboardMetrics),
    ]);

    final stage2Future = Future.wait<dynamic>([
      safeFetch('Inventory Valuation', apiClient.getInventoryValuation),
      safeFetch('Low Stock Alerts', apiClient.getLowStockAlerts),
      safeFetch('Delivery Dashboard', apiClient.getDeliveryDashboard),
      role.isOwnerAdmin
          ? safeFetch('Subscription Dashboard', apiClient.getSubscriptionDashboard)
          : Future<Map<String, dynamic>?>.value(null),
      role.isOwnerAdmin
          ? safeFetch(
              'Today Sales Report',
              () => apiClient.getSalesReports(range: 'today'),
            )
          : Future<Map<String, dynamic>?>.value(null),
    ]);

    final stage1 = await stage1Future;

    final kitchenData = stage1[0] as Map<String, dynamic>?;
    final kitchenJson = kitchenData?['kitchen'] as Map<String, dynamic>?;
    final parsedKitchen =
        kitchenJson != null ? DashboardKitchenInfo.fromJson(kitchenJson) : null;
    final parsedKitchenMetrics = kitchenData?['metrics'] as Map<String, dynamic>?;
    final parsedAdminMetrics = stage1[1] as Map<String, dynamic>?;

    final stage1Snapshot = DashboardSnapshot(
      kitchen: parsedKitchen,
      kitchenMetrics: parsedKitchenMetrics,
      adminMetrics: parsedAdminMetrics,
      inventoryValuation: null,
      lowStockAlerts: null,
      deliveryDashboard: null,
      subscriptionDashboard: null,
      salesReport: null,
      errors: List<String>.from(errors),
      loadedAt: DateTime.now(),
    );
    onUpdate(stage1Snapshot);

    final stage2 = await stage2Future;

    final fullSnapshot = DashboardSnapshot(
      kitchen: parsedKitchen,
      kitchenMetrics: parsedKitchenMetrics,
      adminMetrics: parsedAdminMetrics,
      inventoryValuation: stage2[0] as Map<String, dynamic>?,
      lowStockAlerts: stage2[1] as List<dynamic>?,
      deliveryDashboard: stage2[2] as Map<String, dynamic>?,
      subscriptionDashboard: stage2[3] as Map<String, dynamic>?,
      salesReport: stage2[4] as Map<String, dynamic>?,
      errors: List<String>.from(errors),
      loadedAt: DateTime.now(),
    );

    _cachedSnapshot = fullSnapshot;
    _cachedRole = role;
    _cachedAt = DateTime.now();
    onUpdate(fullSnapshot);
  }
}
