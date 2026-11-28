class SubscriptionPlanModel {
  final String id;
  final String code;
  final String name;
  final String? description;
  final String durationModel; // CALENDAR_DAYS or DELIVERY_COUNT
  final int totalEntitlement;
  final int validityDays;
  final double basePrice;
  final double discountPercentage;
  final bool isFeatured;
  final double deliveryFee;

  const SubscriptionPlanModel({
    required this.id,
    required this.code,
    required this.name,
    this.description,
    required this.durationModel,
    required this.totalEntitlement,
    required this.validityDays,
    required this.basePrice,
    this.discountPercentage = 0.0,
    this.isFeatured = false,
    this.deliveryFee = 0.0,
  });

  bool get isCalendarDays => durationModel == 'CALENDAR_DAYS';
  bool get isDeliveryCount => durationModel == 'DELIVERY_COUNT';
  int get totalDeliveries => totalEntitlement;
  int get durationDays => validityDays;
  double get pricePerMeal => totalEntitlement > 0 ? basePrice / totalEntitlement : 0.0;

  double get discountedPrice =>
      discountPercentage > 0 ? basePrice * (1.0 - (discountPercentage / 100.0)) : basePrice;

  factory SubscriptionPlanModel.fromJson(Map<String, dynamic> json) {
    return SubscriptionPlanModel(
      id: json['id'] as String,
      code: json['code'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      durationModel: json['durationModel'] as String,
      totalEntitlement: json['totalEntitlement'] as int,
      validityDays: json['validityDays'] as int,
      basePrice: double.parse(json['basePrice'].toString()),
      discountPercentage: double.tryParse(json['discountPercentage']?.toString() ?? '0.0') ?? 0.0,
      isFeatured: json['isFeatured'] == true,
      deliveryFee: double.tryParse(json['deliveryFee']?.toString() ?? '0.0') ?? 0.0,
    );
  }
}

class WellnessGoalModel {
  final String id;
  final String code;
  final String name;
  final String tagline;
  final String description;
  final int? targetCalories;
  final double? targetProtein;

  const WellnessGoalModel({
    required this.id,
    required this.code,
    required this.name,
    required this.tagline,
    required this.description,
    this.targetCalories,
    this.targetProtein,
  });

  String get icon {
    switch (code) {
      case 'EVERYDAY_WELLNESS': return '🌱';
      case 'PROTEIN_FOCUS': return '💪';
      case 'LIGHTER_MEALS': return '🥗';
      case 'FIBRE_FOCUS': return '🌾';
      case 'PLANT_POWERED': return '🥦';
      case 'BALANCED_EATING': return '🥑';
      case 'MY_OWN_CHOICE': return '✨';
      default: return '🥗';
    }
  }

  factory WellnessGoalModel.fromJson(Map<String, dynamic> json) {
    return WellnessGoalModel(
      id: json['id']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      tagline: json['tagline']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      targetCalories: json['targetCalories'] as int?,
      targetProtein: double.tryParse(json['targetProtein']?.toString() ?? ''),
    );
  }
}

class SubscriptionDeliveryModel {
  final String id;
  final String subscriptionId;
  final String deliveryDate;
  final String status; // SCHEDULED, PREPARING, DISPATCHED, DELIVERED, PAUSED, SKIPPED
  final Map<String, dynamic> mealSnapshot;
  final bool isCutoffPassed;

  const SubscriptionDeliveryModel({
    required this.id,
    required this.subscriptionId,
    required this.deliveryDate,
    required this.status,
    required this.mealSnapshot,
    required this.isCutoffPassed,
  });

  bool get isPaused => status == 'PAUSED';
  bool get isSkipped => status == 'SKIPPED';
  bool get isScheduled => status == 'SCHEDULED';
  bool get isDelivered => status == 'DELIVERED';

  String get mealName => mealSnapshot['name']?.toString() ?? mealSnapshot['title']?.toString() ?? 'Gourmet Salad';
  int get mealCalories => int.tryParse(mealSnapshot['calories']?.toString() ?? '380') ?? 380;
  double get mealProtein => double.tryParse(mealSnapshot['protein']?.toString() ?? '24.0') ?? 24.0;
  String get mealDressing => mealSnapshot['dressing']?.toString() ?? 'Spices Roots Prebiotic Vinaigrette';

  factory SubscriptionDeliveryModel.fromJson(Map<String, dynamic> json) {
    return SubscriptionDeliveryModel(
      id: json['id'] as String,
      subscriptionId: json['subscriptionId'] as String,
      deliveryDate: (json['deliveryDate'] as String).split('T')[0],
      status: json['status'] as String,
      mealSnapshot: (json['mealSnapshot'] as Map<String, dynamic>?) ?? {},
      isCutoffPassed: (json['isCutoffPassed'] as bool?) ?? false,
    );
  }
}

class SubscriptionModel {
  final String id;
  final String subscriptionNumber;
  final String planId;
  final String planName;
  final String wellnessGoal;
  final String durationModel;
  final int totalEntitlement;
  final int consumedDeliveries;
  final String startDate;
  final String expiryDate;
  final String status;
  final String paymentStatus;
  final double prepaidAmount;
  final List<SubscriptionDeliveryModel> deliveries;

  const SubscriptionModel({
    required this.id,
    required this.subscriptionNumber,
    required this.planId,
    required this.planName,
    required this.wellnessGoal,
    required this.durationModel,
    required this.totalEntitlement,
    required this.consumedDeliveries,
    required this.startDate,
    required this.expiryDate,
    required this.status,
    required this.paymentStatus,
    required this.prepaidAmount,
    required this.deliveries,
  });

  bool get isActive => status == 'ACTIVE';
  bool get isPendingPayment => status == 'PENDING_PAYMENT';
  bool get isPaused => status == 'PAUSED';

  factory SubscriptionModel.fromJson(Map<String, dynamic> json) {
    final deliveriesJson = (json['deliveries'] as List<dynamic>?) ?? [];
    return SubscriptionModel(
      id: json['id'] as String,
      subscriptionNumber: json['subscriptionNumber'] as String,
      planId: json['planId'] as String,
      planName: json['plan'] != null ? json['plan']['name'] as String : 'Meal Subscription',
      wellnessGoal: json['wellnessGoal']?.toString() ?? 'EVERYDAY_WELLNESS',
      durationModel: json['durationModel'] as String,
      totalEntitlement: json['totalEntitlement'] as int,
      consumedDeliveries: json['consumedDeliveries'] as int? ?? 0,
      startDate: (json['startDate'] as String).split('T')[0],
      expiryDate: (json['expiryDate'] as String).split('T')[0],
      status: json['status'] as String,
      paymentStatus: json['paymentStatus']?.toString() ?? 'PENDING',
      prepaidAmount: double.parse(json['prepaidAmount'].toString()),
      deliveries: deliveriesJson.map((d) => SubscriptionDeliveryModel.fromJson(d as Map<String, dynamic>)).toList(),
    );
  }
}
