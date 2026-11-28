import 'package:flutter/foundation.dart';
import 'package:saladova_core/saladova_core.dart';
import '../models/cart_item.dart';
import '../models/catalog_item.dart';

enum SubscriptionPreference {
  highProtein,
  lowCalorie,
  highFibre,
  customMenu,
}

extension SubscriptionPreferenceMeta on SubscriptionPreference {
  String get title {
    switch (this) {
      case SubscriptionPreference.highProtein:
        return 'High Protein';
      case SubscriptionPreference.lowCalorie:
        return 'Low Calorie';
      case SubscriptionPreference.highFibre:
        return 'High Fibre';
      case SubscriptionPreference.customMenu:
        return 'Custom Menu';
    }
  }

  String get subtitle {
    switch (this) {
      case SubscriptionPreference.highProtein:
        return '25g+ clean protein per bowl with lean grills, tofu, cottage cheese, quinoa, and seeds for sustained energy.';
      case SubscriptionPreference.lowCalorie:
        return 'Light hydration greens, crisp crunch bowls, and bright citrus dressings curated under 400 kcal per meal.';
      case SubscriptionPreference.highFibre:
        return 'Gut-friendly cruciferous greens, sprouted legumes, heirloom roots, and fermented dressings for daily balance.';
      case SubscriptionPreference.customMenu:
        return 'Full freedom across chef salads, artisanal sandwiches, BYOS creations, and cold-pressed beverages every week.';
    }
  }

  String get badge {
    switch (this) {
      case SubscriptionPreference.highProtein:
        return '25G+ PROTEIN';
      case SubscriptionPreference.lowCalorie:
        return '< 400 KCAL';
      case SubscriptionPreference.highFibre:
        return '8G+ FIBRE';
      case SubscriptionPreference.customMenu:
        return 'FLEXIBLE PICK';
    }
  }
}

enum MealPeriod {
  breakfast,
  lunch,
  dinner,
}

extension MealPeriodMeta on MealPeriod {
  String get title {
    switch (this) {
      case MealPeriod.breakfast:
        return 'Breakfast';
      case MealPeriod.lunch:
        return 'Lunch';
      case MealPeriod.dinner:
        return 'Dinner';
    }
  }

  String get shortLabel {
    switch (this) {
      case MealPeriod.breakfast:
        return 'BF';
      case MealPeriod.lunch:
        return 'LN';
      case MealPeriod.dinner:
        return 'DN';
    }
  }

  String get subtitle {
    switch (this) {
      case MealPeriod.breakfast:
        return 'Morning fresh bowls & light protein starts';
      case MealPeriod.lunch:
        return 'Signature midday bowls & power fuel';
      case MealPeriod.dinner:
        return 'Clean, easy-to-digest evening plates';
    }
  }
}

enum DeliveryFrequency {
  allDays,
  excludeSunday,
  excludeSatSun,
}

extension DeliveryFrequencyMeta on DeliveryFrequency {
  String get title {
    switch (this) {
      case DeliveryFrequency.allDays:
        return 'All Days';
      case DeliveryFrequency.excludeSunday:
        return 'Exclude Sunday';
      case DeliveryFrequency.excludeSatSun:
        return 'Exclude Sat & Sun';
    }
  }

  String get shortSubtitle {
    switch (this) {
      case DeliveryFrequency.allDays:
        return 'Mon – Sun';
      case DeliveryFrequency.excludeSunday:
        return 'Mon – Sat';
      case DeliveryFrequency.excludeSatSun:
        return 'Mon – Fri';
    }
  }
}

class SubscriptionDeliverySlot {
  final String id;
  final MealPeriod period;
  final String label;
  final String window;

  const SubscriptionDeliverySlot({
    required this.id,
    required this.period,
    required this.label,
    required this.window,
  });

  static const Map<MealPeriod, List<SubscriptionDeliverySlot>> defaultSlotsByPeriod = {
    MealPeriod.breakfast: [
      SubscriptionDeliverySlot(
        id: 'bf-early',
        period: MealPeriod.breakfast,
        label: 'Early Riser',
        window: '06:30 AM – 08:00 AM',
      ),
      SubscriptionDeliverySlot(
        id: 'bf-refresh',
        period: MealPeriod.breakfast,
        label: 'Morning Refresh',
        window: '07:30 AM – 09:30 AM',
      ),
      SubscriptionDeliverySlot(
        id: 'bf-brunch',
        period: MealPeriod.breakfast,
        label: 'Mid-Morning',
        window: '09:30 AM – 11:00 AM',
      ),
    ],
    MealPeriod.lunch: [
      SubscriptionDeliverySlot(
        id: 'ln-early',
        period: MealPeriod.lunch,
        label: 'Early Lunch',
        window: '11:30 AM – 01:00 PM',
      ),
      SubscriptionDeliverySlot(
        id: 'ln-power',
        period: MealPeriod.lunch,
        label: 'Power Lunch',
        window: '12:00 PM – 02:00 PM',
      ),
      SubscriptionDeliverySlot(
        id: 'ln-late',
        period: MealPeriod.lunch,
        label: 'Late Lunch',
        window: '02:00 PM – 03:30 PM',
      ),
    ],
    MealPeriod.dinner: [
      SubscriptionDeliverySlot(
        id: 'dn-sunset',
        period: MealPeriod.dinner,
        label: 'Sunset Light',
        window: '06:30 PM – 08:00 PM',
      ),
      SubscriptionDeliverySlot(
        id: 'dn-clean',
        period: MealPeriod.dinner,
        label: 'Clean Dinner',
        window: '07:00 PM – 09:00 PM',
      ),
      SubscriptionDeliverySlot(
        id: 'dn-late',
        period: MealPeriod.dinner,
        label: 'Night Kitchen',
        window: '09:00 PM – 10:30 PM',
      ),
    ],
  };
}

class SubscriptionMealItem {
  final String itemId;
  final String? productId;
  final String name;
  final String category;
  final String imagePath;
  final double unitPrice;
  final int quantity;
  final int calories;
  final double protein;
  final double fibre;
  final bool isVeg;
  final bool isByos;
  final String subtitle;
  final Map<String, dynamic>? byosSummary;

  const SubscriptionMealItem({
    required this.itemId,
    this.productId,
    required this.name,
    required this.category,
    required this.imagePath,
    required this.unitPrice,
    this.quantity = 1,
    this.calories = 350,
    this.protein = 18.0,
    this.fibre = 6.0,
    this.isVeg = true,
    this.isByos = false,
    this.subtitle = '',
    this.byosSummary,
  });

  double get lineTotal => unitPrice * quantity;

  factory SubscriptionMealItem.fromProduct(CatalogProduct p, {int quantity = 1}) {
    return SubscriptionMealItem(
      itemId: 'prod_${p.id}',
      productId: p.id,
      name: p.name,
      category: p.category,
      imagePath: p.imagePath,
      unitPrice: p.price,
      quantity: quantity,
      calories: p.calories,
      protein: p.protein,
      fibre: p.fibre,
      isVeg: p.isVeg,
      isByos: false,
      subtitle: '${p.calories} kcal • ${p.protein.toStringAsFixed(0)}g protein',
    );
  }

  factory SubscriptionMealItem.fromByosCartItem(CartItem item) {
    final summary = item.byosSummary ?? {};
    final cal = (summary['calories'] as num?)?.toInt() ?? 420;
    final prot = (summary['protein'] as num?)?.toDouble() ?? 20.0;
    final fib = (summary['fibre'] as num?)?.toDouble() ?? 7.0;
    return SubscriptionMealItem(
      itemId: item.id,
      productId: null,
      name: item.name,
      category: 'BYOS',
      imagePath: item.image,
      unitPrice: item.price,
      quantity: item.quantity,
      calories: cal,
      protein: prot,
      fibre: fib,
      isVeg: true,
      isByos: true,
      subtitle: (item.subtitle ?? '').isNotEmpty
          ? item.subtitle!
          : '$cal kcal • ${prot.toStringAsFixed(0)}g protein',
      byosSummary: Map<String, dynamic>.from(summary),
    );
  }

  SubscriptionMealItem copyWith({int? quantity}) {
    return SubscriptionMealItem(
      itemId: itemId,
      productId: productId,
      name: name,
      category: category,
      imagePath: imagePath,
      unitPrice: unitPrice,
      quantity: quantity ?? this.quantity,
      calories: calories,
      protein: protein,
      fibre: fibre,
      isVeg: isVeg,
      isByos: isByos,
      subtitle: subtitle,
      byosSummary: byosSummary,
    );
  }
}

class SubscriptionDraftController extends ChangeNotifier {
  SubscriptionDraftController({
    Map<String, dynamic>? initialAddress,
    DeliveryConfig deliveryConfig = const DeliveryConfig(),
  }) : _deliveryConfig = deliveryConfig {
    final now = DateTime.now();
    _startDate = _dateOnly(now.add(const Duration(days: 1)));
    _endDate = _startDate.add(Duration(days: (_durationWeeks * 7) - 1));
    _selectedPeriodSlots[MealPeriod.lunch] =
        SubscriptionDeliverySlot.defaultSlotsByPeriod[MealPeriod.lunch]![1];
    _selectedAddress = initialAddress;
    if (initialAddress != null) {
      receiverName = initialAddress['receiverName']?.toString() ?? 'Aarav Sharma';
      contactPhone = initialAddress['contactPhone']?.toString() ?? '+91 98765 43210';
    }
    _syncActiveSelectionCursor();
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String toDateKey(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  static DateTime parseDateKey(String key) {
    final parts = key.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  static const List<String> _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<String> _fullMonthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> _weekdayShort = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static String formatShortDate(DateTime d) =>
      '${d.day} ${_monthNames[d.month - 1]}';

  static String formatFullDate(DateTime d) =>
      '${_weekdayShort[d.weekday - 1]}, ${d.day} ${_monthNames[d.month - 1]} ${d.year}';

  static String formatMonthYear(DateTime d) =>
      '${_fullMonthNames[d.month - 1]} ${d.year}';

  // Stage navigation (0..5 matching Stages 1..6)
  int _currentStage = 0;
  int get currentStage => _currentStage;

  void goToStage(int stage) {
    final clamped = stage.clamp(0, 5);
    if (_currentStage != clamped) {
      _currentStage = clamped;
      _syncActiveSelectionCursor();
      notifyListeners();
    }
  }

  // Stage 1 — Preferences
  SubscriptionPreference _preference = SubscriptionPreference.highProtein;
  SubscriptionPreference get preference => _preference;

  bool _vegOnly = false;
  bool get vegOnly => _vegOnly;

  void setPreference(SubscriptionPreference pref) {
    _preference = pref;
    notifyListeners();
  }

  void setVegOnly(bool value) {
    if (_vegOnly == value) return;
    _vegOnly = value;
    if (_vegOnly) {
      // Drop any already-assigned non-veg items when Veg Only is turned on
      for (final dateEntry in _assignments.values) {
        for (final list in dateEntry.values) {
          list.removeWhere((item) => !item.isVeg);
        }
      }
    }
    notifyListeners();
  }

  // Stage 2 — Timings (Multi-select Meal Periods + Slots)
  final Map<MealPeriod, SubscriptionDeliverySlot> _selectedPeriodSlots = {};

  List<MealPeriod> get selectedPeriods =>
      MealPeriod.values.where(_selectedPeriodSlots.containsKey).toList();

  SubscriptionDeliverySlot? slotForPeriod(MealPeriod period) =>
      _selectedPeriodSlots[period];

  bool isPeriodSelected(MealPeriod period) =>
      _selectedPeriodSlots.containsKey(period);

  void toggleMealPeriod(MealPeriod period) {
    if (_selectedPeriodSlots.containsKey(period)) {
      if (_selectedPeriodSlots.length == 1) {
        // Keep at least 1 selected or allow deselect? Allow toggling freely
        _selectedPeriodSlots.remove(period);
      } else {
        _selectedPeriodSlots.remove(period);
      }
      _pruneInvalidAssignments();
    } else {
      _selectedPeriodSlots[period] =
          SubscriptionDeliverySlot.defaultSlotsByPeriod[period]!.first;
    }
    _syncActiveSelectionCursor();
    notifyListeners();
  }

  void selectSlotForPeriod(MealPeriod period, SubscriptionDeliverySlot slot) {
    _selectedPeriodSlots[period] = slot;
    _syncActiveSelectionCursor();
    notifyListeners();
  }

  bool get canProceedStage2 => _selectedPeriodSlots.isNotEmpty;

  // Stage 3 — Dates & Duration
  late DateTime _startDate;
  late DateTime _endDate;
  int _durationWeeks = 1;
  DeliveryFrequency _frequency = DeliveryFrequency.excludeSunday;

  DateTime get startDate => _startDate;
  DateTime get endDate => _endDate;
  int get durationWeeks => _durationWeeks;
  DeliveryFrequency get frequency => _frequency;

  void setDurationWeeks(int weeks) {
    _durationWeeks = weeks.clamp(1, 4);
    _endDate = _startDate.add(Duration(days: (_durationWeeks * 7) - 1));
    _pruneInvalidAssignments();
    _syncActiveSelectionCursor();
    notifyListeners();
  }

  void setDateRange(DateTime start, DateTime end) {
    final normStart = _dateOnly(start);
    var normEnd = _dateOnly(end);
    if (normEnd.isBefore(normStart)) {
      normEnd = normStart;
    }
    // Cap custom calendar range to 28 days (4 weeks) cleanly
    final totalDays = normEnd.difference(normStart).inDays + 1;
    if (totalDays > 28) {
      normEnd = normStart.add(const Duration(days: 27));
    }
    _startDate = normStart;
    _endDate = normEnd;
    _durationWeeks = ((_endDate.difference(_startDate).inDays + 1) / 7)
        .ceil()
        .clamp(1, 4);
    _pruneInvalidAssignments();
    _syncActiveSelectionCursor();
    notifyListeners();
  }

  void selectCalendarStartDate(DateTime start) {
    final normStart = _dateOnly(start);
    _startDate = normStart;
    _endDate = _startDate.add(Duration(days: (_durationWeeks * 7) - 1));
    _pruneInvalidAssignments();
    _syncActiveSelectionCursor();
    notifyListeners();
  }

  void setFrequency(DeliveryFrequency freq) {
    _frequency = freq;
    _pruneInvalidAssignments();
    _syncActiveSelectionCursor();
    notifyListeners();
  }

  bool isDateEligibleForFrequency(DateTime d) {
    switch (_frequency) {
      case DeliveryFrequency.allDays:
        return true;
      case DeliveryFrequency.excludeSunday:
        return d.weekday != DateTime.sunday;
      case DeliveryFrequency.excludeSatSun:
        return d.weekday != DateTime.saturday && d.weekday != DateTime.sunday;
    }
  }

  List<DateTime> get deliveryDates {
    final dates = <DateTime>[];
    var cursor = _startDate;
    while (!cursor.isAfter(_endDate)) {
      if (isDateEligibleForFrequency(cursor)) {
        dates.add(cursor);
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    return dates;
  }

  int get totalWeeks =>
      ((_endDate.difference(_startDate).inDays + 1) / 7).ceil().clamp(1, 4);

  List<DateTime> datesForWeek(int weekIndex) {
    return deliveryDates.where((d) {
      final offset = d.difference(_startDate).inDays;
      return (offset ~/ 7) == weekIndex;
    }).toList();
  }

  bool get canProceedStage3 => deliveryDates.isNotEmpty;

  // Stage 4 — Weekly Meal Assignments (isolated from cart)
  final Map<String, Map<MealPeriod, List<SubscriptionMealItem>>> _assignments = {};
  final Set<String> _skippedDates = {};

  int _activeWeekIndex = 0;
  String _activeDateKey = '';
  MealPeriod _activeMealPeriod = MealPeriod.lunch;

  int get activeWeekIndex => _activeWeekIndex;
  String get activeDateKey => _activeDateKey;
  MealPeriod get activeMealPeriod => _activeMealPeriod;

  void setActiveCursor({
    int? weekIndex,
    String? dateKey,
    MealPeriod? period,
  }) {
    if (weekIndex != null) {
      _activeWeekIndex = weekIndex.clamp(0, totalWeeks - 1);
      final weekDays = datesForWeek(_activeWeekIndex);
      if (weekDays.isNotEmpty &&
          (dateKey == null ||
              !weekDays.any((d) => toDateKey(d) == dateKey))) {
        _activeDateKey = toDateKey(weekDays.first);
      }
    }
    if (dateKey != null) {
      _activeDateKey = dateKey;
    }
    if (period != null && _selectedPeriodSlots.containsKey(period)) {
      _activeMealPeriod = period;
    }
    _syncActiveSelectionCursor();
    notifyListeners();
  }

  void _syncActiveSelectionCursor() {
    if (totalWeeks <= 0) {
      _activeWeekIndex = 0;
    } else if (_activeWeekIndex >= totalWeeks) {
      _activeWeekIndex = totalWeeks - 1;
    }
    final weekDays = datesForWeek(_activeWeekIndex);
    if (weekDays.isNotEmpty) {
      if (!weekDays.any((d) => toDateKey(d) == _activeDateKey)) {
        _activeDateKey = toDateKey(weekDays.first);
      }
    } else if (deliveryDates.isNotEmpty) {
      _activeDateKey = toDateKey(deliveryDates.first);
    } else {
      _activeDateKey = toDateKey(_startDate);
    }

    final periods = selectedPeriods;
    if (periods.isNotEmpty && !periods.contains(_activeMealPeriod)) {
      _activeMealPeriod = periods.first;
    }
  }

  void _pruneInvalidAssignments() {
    final validDateKeys = deliveryDates.map(toDateKey).toSet();
    final validPeriods = _selectedPeriodSlots.keys.toSet();
    _skippedDates.removeWhere((k) => !validDateKeys.contains(k));
    _assignments.removeWhere((k, _) => !validDateKeys.contains(k));
    for (final perDate in _assignments.values) {
      perDate.removeWhere((p, _) => !validPeriods.contains(p));
    }
  }

  bool isDateSkipped(String dateKey) => _skippedDates.contains(dateKey);

  void toggleSkipDate(String dateKey) {
    if (_skippedDates.contains(dateKey)) {
      _skippedDates.remove(dateKey);
    } else {
      _skippedDates.add(dateKey);
    }
    notifyListeners();
  }

  List<SubscriptionMealItem> itemsForSlot(String dateKey, MealPeriod period) {
    if (isDateSkipped(dateKey)) return const [];
    return List.unmodifiable(_assignments[dateKey]?[period] ?? const []);
  }

  void addProductToSlot(
    String dateKey,
    MealPeriod period,
    CatalogProduct product,
  ) {
    if (_vegOnly && !product.isVeg) return;
    _skippedDates.remove(dateKey);
    final byPeriod = _assignments.putIfAbsent(dateKey, () => {});
    final list = byPeriod.putIfAbsent(period, () => []);
    final idx = list.indexWhere((i) => !i.isByos && i.productId == product.id);
    if (idx >= 0) {
      list[idx] = list[idx].copyWith(quantity: list[idx].quantity + 1);
    } else {
      list.add(SubscriptionMealItem.fromProduct(product));
    }
    notifyListeners();
  }

  void addCustomByosToSlot(
    String dateKey,
    MealPeriod period,
    CartItem customItem,
  ) {
    _skippedDates.remove(dateKey);
    final byPeriod = _assignments.putIfAbsent(dateKey, () => {});
    final list = byPeriod.putIfAbsent(period, () => []);
    list.add(SubscriptionMealItem.fromByosCartItem(customItem));
    notifyListeners();
  }

  void decrementOrRemoveSlotItem(
    String dateKey,
    MealPeriod period,
    String itemId,
  ) {
    final list = _assignments[dateKey]?[period];
    if (list == null) return;
    final idx = list.indexWhere((i) => i.itemId == itemId);
    if (idx < 0) return;
    if (list[idx].quantity > 1) {
      list[idx] = list[idx].copyWith(quantity: list[idx].quantity - 1);
    } else {
      list.removeAt(idx);
    }
    notifyListeners();
  }

  void removeSlotItemCompletely(
    String dateKey,
    MealPeriod period,
    String itemId,
  ) {
    final list = _assignments[dateKey]?[period];
    if (list == null) return;
    list.removeWhere((i) => i.itemId == itemId);
    notifyListeners();
  }

  int productQuantityInActiveSlot(String productId) {
    final list = itemsForSlot(_activeDateKey, _activeMealPeriod);
    for (final item in list) {
      if (!item.isByos && item.productId == productId) {
        return item.quantity;
      }
    }
    return 0;
  }

  int assignedPeriodCountForDate(String dateKey) {
    if (isDateSkipped(dateKey)) return 0;
    int count = 0;
    for (final period in selectedPeriods) {
      if ((_assignments[dateKey]?[period] ?? const []).isNotEmpty) {
        count++;
      }
    }
    return count;
  }

  void clearDateAssignments(String dateKey) {
    _assignments.remove(dateKey);
    _skippedDates.remove(dateKey);
    notifyListeners();
  }

  void clearAllAssignments() {
    _assignments.clear();
    _skippedDates.clear();
    notifyListeners();
  }

  int autoFillSlots({
    required List<CatalogProduct> catalog,
    bool currentWeekOnly = false,
  }) {
    final eligiblePool = catalog.where((p) {
      if (p.isNaturalProduct) return false;
      if (_vegOnly && !p.isVeg) return false;
      final cat = p.category.trim().toUpperCase();
      return cat == 'SALADS' ||
          cat == 'SANDWICHES' ||
          cat == 'READY_SALADS' ||
          cat == 'BEVERAGES';
    }).toList();

    if (eligiblePool.isEmpty) return 0;

    // Prioritize items aligned with Stage 1 preference
    final mealItems = eligiblePool
        .where((p) => p.category.trim().toUpperCase() != 'BEVERAGES')
        .toList();
    final sourcePool = mealItems.isNotEmpty ? mealItems : eligiblePool;

    final preferred = sourcePool.where((p) {
      switch (_preference) {
        case SubscriptionPreference.highProtein:
          return p.isHighProtein || p.protein >= 18;
        case SubscriptionPreference.lowCalorie:
          return p.calories <= 420;
        case SubscriptionPreference.highFibre:
          return p.fibre >= 6.0;
        case SubscriptionPreference.customMenu:
          return true;
      }
    }).toList();

    final rotation = preferred.isNotEmpty ? preferred : sourcePool;
    final targetDates = currentWeekOnly
        ? datesForWeek(_activeWeekIndex)
        : deliveryDates;

    int filledCount = 0;
    int cursor = 0;
    for (final date in targetDates) {
      final dateKey = toDateKey(date);
      if (isDateSkipped(dateKey)) continue;
      for (final period in selectedPeriods) {
        final existing = _assignments[dateKey]?[period] ?? const [];
        if (existing.isEmpty) {
          final picked = rotation[cursor % rotation.length];
          cursor++;
          final byPeriod = _assignments.putIfAbsent(dateKey, () => {});
          byPeriod[period] = [SubscriptionMealItem.fromProduct(picked)];
          filledCount++;
        }
      }
    }
    if (filledCount > 0) {
      notifyListeners();
    }
    return filledCount;
  }

  void editSlotInPlanner(DateTime date, MealPeriod period) {
    final dayOffset = date.difference(_startDate).inDays;
    final weekIdx = (dayOffset ~/ 7).clamp(0, totalWeeks - 1);
    _activeWeekIndex = weekIdx;
    _activeDateKey = toDateKey(date);
    if (_selectedPeriodSlots.containsKey(period)) {
      _activeMealPeriod = period;
    }
    _currentStage = 3; // Stage 4 (0-indexed 3)
    notifyListeners();
  }

  // Computed Summary & Totals (strictly independent of shopping cart)
  List<DateTime> get activeNonSkippedDates =>
      deliveryDates.where((d) => !isDateSkipped(toDateKey(d))).toList();

  List<DateTime> get skippedDeliveryDates =>
      deliveryDates.where((d) => isDateSkipped(toDateKey(d))).toList();

  int get totalPossibleSlots =>
      activeNonSkippedDates.length * selectedPeriods.length;

  int get assignedSlotCount {
    int count = 0;
    for (final date in activeNonSkippedDates) {
      final key = toDateKey(date);
      for (final period in selectedPeriods) {
        if ((_assignments[key]?[period] ?? const []).isNotEmpty) {
          count++;
        }
      }
    }
    return count;
  }

  int get totalMealItemUnits {
    int total = 0;
    for (final date in activeNonSkippedDates) {
      final key = toDateKey(date);
      for (final period in selectedPeriods) {
        for (final item in (_assignments[key]?[period] ?? const <SubscriptionMealItem>[])) {
          total += item.quantity;
        }
      }
    }
    return total;
  }

  double get itemTotal {
    double sum = 0.0;
    for (final date in activeNonSkippedDates) {
      final key = toDateKey(date);
      for (final period in selectedPeriods) {
        for (final item in (_assignments[key]?[period] ?? const <SubscriptionMealItem>[])) {
          sum += item.lineTotal;
        }
      }
    }
    return sum;
  }

  int get scheduledDeliveryDaysWithMeals {
    int days = 0;
    for (final date in activeNonSkippedDates) {
      if (assignedPeriodCountForDate(toDateKey(date)) > 0) {
        days++;
      }
    }
    return days;
  }

  // Stage 6 — Checkout state
  Map<String, dynamic>? _selectedAddress;
  Map<String, dynamic>? get selectedAddress => _selectedAddress;

  String receiverName = 'Aarav Sharma';
  String contactPhone = '+91 98765 43210';
  String deliveryInstructions = '';

  String? _appliedCouponCode;
  String? get appliedCouponCode => _appliedCouponCode;

  double _couponDiscount = 0.0;
  double get couponDiscount =>
      _couponDiscount > itemTotal ? itemTotal : _couponDiscount;

  void selectAddress(Map<String, dynamic> address) {
    _selectedAddress = address;
    final rec = address['receiverName']?.toString().trim() ?? '';
    final ph = address['contactPhone']?.toString().trim() ?? '';
    if (rec.isNotEmpty) receiverName = rec;
    if (ph.isNotEmpty) contactPhone = ph;
    notifyListeners();
  }

  void updateReceiverDetails({
    String? name,
    String? phone,
    String? instructions,
  }) {
    if (name != null) receiverName = name;
    if (phone != null) contactPhone = phone;
    if (instructions != null) deliveryInstructions = instructions;
    notifyListeners();
  }

  void applyCoupon(String code, double discount) {
    _appliedCouponCode = code.trim().toUpperCase();
    _couponDiscount = discount;
    notifyListeners();
  }

  void clearCoupon() {
    _appliedCouponCode = null;
    _couponDiscount = 0.0;
    notifyListeners();
  }

  DeliveryConfig _deliveryConfig;
  DeliveryConfig get deliveryConfig => _deliveryConfig;

  void updateDeliveryConfig(DeliveryConfig config) {
    _deliveryConfig = config;
    notifyListeners();
  }

  double get packagingCharges => scheduledDeliveryDaysWithMeals * 15.0;

  /// Reads centrally configured delivery charge cleanly without hardcoded amounts.
  double get deliveryCharges =>
      scheduledDeliveryDaysWithMeals > 0 ? _deliveryConfig.deliveryChargeAmount : 0.0;

  double get taxableAmount =>
      (itemTotal + packagingCharges + deliveryCharges - couponDiscount)
          .clamp(0.0, double.infinity);

  double get taxAmount => taxableAmount * 0.05; // 5% GST

  double get grandTotal => taxableAmount + taxAmount;
}
