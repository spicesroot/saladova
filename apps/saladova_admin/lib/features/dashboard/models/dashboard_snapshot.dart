class DashboardKitchenInfo {
  final String name;
  final String code;
  final double serviceRadiusKm;
  final int dailyCapacityOrders;
  final String openingTime;
  final String closingTime;

  const DashboardKitchenInfo({
    required this.name,
    required this.code,
    required this.serviceRadiusKm,
    required this.dailyCapacityOrders,
    required this.openingTime,
    required this.closingTime,
  });

  factory DashboardKitchenInfo.fromJson(Map<String, dynamic> json) {
    return DashboardKitchenInfo(
      name: (json['name'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      serviceRadiusKm: (json['serviceRadiusKm'] as num?)?.toDouble() ?? 0.0,
      dailyCapacityOrders: (json['dailyCapacityOrders'] as num?)?.toInt() ?? 0,
      openingTime: (json['openingTime'] ?? '').toString(),
      closingTime: (json['closingTime'] ?? '').toString(),
    );
  }
}

class DashboardSnapshot {
  final DashboardKitchenInfo? kitchen;
  final Map<String, dynamic>? kitchenMetrics;
  final Map<String, dynamic>? adminMetrics;
  final Map<String, dynamic>? inventoryValuation;
  final List<dynamic>? lowStockAlerts;
  final Map<String, dynamic>? deliveryDashboard;
  final Map<String, dynamic>? subscriptionDashboard;
  final Map<String, dynamic>? salesReport;
  final List<String> errors;
  final DateTime loadedAt;

  const DashboardSnapshot({
    required this.kitchen,
    required this.kitchenMetrics,
    required this.adminMetrics,
    required this.inventoryValuation,
    required this.lowStockAlerts,
    required this.deliveryDashboard,
    required this.subscriptionDashboard,
    required this.salesReport,
    required this.errors,
    required this.loadedAt,
  });

  bool get hasAnyData =>
      kitchen != null ||
      kitchenMetrics != null ||
      adminMetrics != null ||
      inventoryValuation != null ||
      deliveryDashboard != null ||
      subscriptionDashboard != null ||
      salesReport != null;

  bool get hasErrors => errors.isNotEmpty;
}
