import '../../../core/api/admin_api_client.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_role.dart';
import '../models/dashboard_snapshot.dart';

class DashboardService {
  final AdminApiClient apiClient;

  const DashboardService(this.apiClient);

  Future<DashboardSnapshot> loadDashboard(AdminRoleType role) async {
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

    final results = await Future.wait<dynamic>([
      safeFetch('Kitchen Dashboard', apiClient.getKitchenDashboard),
      safeFetch('Operations Metrics', apiClient.getAdminDashboardMetrics),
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

    final kitchenData = results[0] as Map<String, dynamic>?;
    final kitchenJson = kitchenData?['kitchen'] as Map<String, dynamic>?;

    return DashboardSnapshot(
      kitchen: kitchenJson != null ? DashboardKitchenInfo.fromJson(kitchenJson) : null,
      kitchenMetrics: kitchenData?['metrics'] as Map<String, dynamic>?,
      adminMetrics: results[1] as Map<String, dynamic>?,
      inventoryValuation: results[2] as Map<String, dynamic>?,
      lowStockAlerts: results[3] as List<dynamic>?,
      deliveryDashboard: results[4] as Map<String, dynamic>?,
      subscriptionDashboard: results[5] as Map<String, dynamic>?,
      salesReport: results[6] as Map<String, dynamic>?,
      errors: errors,
      loadedAt: DateTime.now(),
    );
  }
}
