/// Centralized Delivery Configuration for SALADOVA.
/// Synced from backend PlatformSetting (ready for future Admin CMS management)
/// so radius checks and delivery charges stay consistent across customer flows.
class DeliveryConfig {
  /// Default testing configuration: delivery radius restriction disabled.
  static const bool defaultDeliveryRadiusEnabled = false;

  /// Initial configurable delivery radius (100 km) for future activation.
  static const double defaultDeliveryRadiusKm = 100.0;

  /// Isolated temporary delivery charge (₹) used only when no Admin/Kitchen
  /// delivery charge is configured. Easy to replace via Admin CMS later.
  static const double temporaryDefaultDeliveryCharge = 30.0;

  static const List<String> defaultDeliverableDivisions = [
    'FRESH_FOOD',
    'NATURAL_PRODUCTS',
  ];

  final bool deliveryRadiusEnabled;
  final double deliveryRadiusKm;
  final double deliveryChargeAmount;
  final double? freeDeliveryThreshold;
  final List<String> deliverableDivisions;

  const DeliveryConfig({
    this.deliveryRadiusEnabled = defaultDeliveryRadiusEnabled,
    this.deliveryRadiusKm = defaultDeliveryRadiusKm,
    this.deliveryChargeAmount = temporaryDefaultDeliveryCharge,
    this.freeDeliveryThreshold = 499.0,
    this.deliverableDivisions = defaultDeliverableDivisions,
  });

  factory DeliveryConfig.fromJson(Map<String, dynamic> json) {
    final divisionsRaw = json['deliverableDivisions'];
    final divisions = divisionsRaw is List && divisionsRaw.isNotEmpty
        ? divisionsRaw.map((e) => e.toString()).toList()
        : defaultDeliverableDivisions;

    return DeliveryConfig(
      deliveryRadiusEnabled: json['deliveryRadiusEnabled'] is bool
          ? json['deliveryRadiusEnabled'] as bool
          : defaultDeliveryRadiusEnabled,
      deliveryRadiusKm:
          double.tryParse(json['deliveryRadiusKm']?.toString() ?? '') ??
              defaultDeliveryRadiusKm,
      deliveryChargeAmount:
          double.tryParse(json['deliveryChargeAmount']?.toString() ?? '') ??
              temporaryDefaultDeliveryCharge,
      freeDeliveryThreshold:
          double.tryParse(json['freeDeliveryThreshold']?.toString() ?? ''),
      deliverableDivisions: divisions,
    );
  }

  /// Evaluates address eligibility without blocking when radius validation is disabled.
  bool isDistanceEligible(double? distanceKm) {
    if (!deliveryRadiusEnabled) return true;
    if (distanceKm == null) return true;
    return distanceKm <= deliveryRadiusKm;
  }

  bool isDivisionDeliverable(String division) {
    return deliverableDivisions.contains(division);
  }
}
