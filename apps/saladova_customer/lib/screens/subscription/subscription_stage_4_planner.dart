import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/catalog_item.dart';
import '../../models/subscription_draft.dart';

/// Stage 4: Weekly Meal Customization
/// - Dynamic week tabs (W1, W2, W3, W4)
/// - Independent assignment per (Delivery Date, Meal Period)
/// - Meals & Beverages tabs, Veg/Non-Veg filter, Dietary filters, Sorting & Search
/// - Skip Day, Auto Fill, Clear All, live slot counts & subtotal
/// - Desktop persistent side summary panel / Mobile collapsible bottom summary
class SubscriptionStage4Planner extends StatefulWidget {
  final SubscriptionDraftController controller;
  final List<CatalogProduct> catalogProducts;
  final VoidCallback onDoneToSummary;

  const SubscriptionStage4Planner({
    super.key,
    required this.controller,
    required this.catalogProducts,
    required this.onDoneToSummary,
  });

  @override
  State<SubscriptionStage4Planner> createState() =>
      _SubscriptionStage4PlannerState();
}

class _SubscriptionStage4PlannerState extends State<SubscriptionStage4Planner> {
  String _catalogTab = 'MEALS'; // 'MEALS' | 'BEVERAGES'
  String _vegFilter = 'ALL'; // 'ALL' | 'VEG' | 'NON_VEG'
  String _dietaryFilter = 'ALL'; // 'ALL' | 'HIGH_PROTEIN' | 'LOW_CALORIE' | 'HIGH_FIBRE' | 'LOW_CARB'
  String _sortBy = 'RELEVANCE'; // 'RELEVANCE' | 'PROTEIN_HIGH' | 'CALORIES_LOW' | 'FIBRE_HIGH' | 'PRICE_LOW' | 'PRICE_HIGH'
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _mobileSummaryExpanded = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CatalogProduct> get _filteredProducts {
    final vegLocked = widget.controller.vegOnly;

    var list = widget.catalogProducts.where((p) {
      if (p.isNaturalProduct) return false;
      final cat = p.category.trim().toUpperCase();
      if (_catalogTab == 'BEVERAGES') {
        if (cat != 'BEVERAGES') return false;
      } else {
        if (cat != 'SALADS' && cat != 'SANDWICHES' && cat != 'READY_SALADS') {
          return false;
        }
      }

      if (vegLocked && !p.isVeg) return false;
      if (!vegLocked) {
        if (_vegFilter == 'VEG' && !p.isVeg) return false;
        if (_vegFilter == 'NON_VEG' && p.isVeg) return false;
      }

      switch (_dietaryFilter) {
        case 'HIGH_PROTEIN':
          if (!p.isHighProtein && p.protein < 18) return false;
          break;
        case 'LOW_CALORIE':
          if (p.calories > 420) return false;
          break;
        case 'HIGH_FIBRE':
          if (p.fibre < 6.0) return false;
          break;
        case 'LOW_CARB':
          if (p.carbs > 25.0) return false;
          break;
        default:
          break;
      }

      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        final matches = p.name.toLowerCase().contains(q) ||
            p.tag.toLowerCase().contains(q) ||
            p.description.toLowerCase().contains(q);
        if (!matches) return false;
      }

      return true;
    }).toList();

    switch (_sortBy) {
      case 'PROTEIN_HIGH':
        list.sort((a, b) => b.protein.compareTo(a.protein));
        break;
      case 'CALORIES_LOW':
        list.sort((a, b) => a.calories.compareTo(b.calories));
        break;
      case 'FIBRE_HIGH':
        list.sort((a, b) => b.fibre.compareTo(a.fibre));
        break;
      case 'PRICE_LOW':
        list.sort((a, b) => a.price.compareTo(b.price));
        break;
      case 'PRICE_HIGH':
        list.sort((a, b) => b.price.compareTo(a.price));
        break;
      case 'RELEVANCE':
      default:
        break;
    }

    return list;
  }

  void _triggerAutoFill(bool currentWeekOnly) {
    final filled = widget.controller.autoFillSlots(
      catalog: widget.catalogProducts,
      currentWeekOnly: currentWeekOnly,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          filled > 0
              ? 'Auto-filled $filled unassigned meal slot${filled > 1 ? 's' : ''} using ${widget.controller.preference.title}.'
              : 'All eligible meal slots are already filled.',
          style: const TextStyle(fontFamily: 'Poppins', fontSize: 12.5),
        ),
        backgroundColor: AppColors.brandPurple,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 1024;

    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _buildPlannerMain(context, isDesktop: true)),
          const SizedBox(width: 24),
          SizedBox(
            width: 340,
            child: _buildDesktopOrderSummaryPanel(),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildPlannerMain(context, isDesktop: false),
        const SizedBox(height: 16),
        _buildMobileCollapsibleSummary(),
      ],
    );
  }

  Widget _buildPlannerMain(BuildContext context, {required bool isDesktop}) {
    final c = widget.controller;
    final weekCount = c.totalWeeks;
    final weekDates = c.datesForWeek(c.activeWeekIndex);
    final activeDateKey = c.activeDateKey;
    final isSkipped = c.isDateSkipped(activeDateKey);
    final activeDate = activeDateKey.isNotEmpty
        ? SubscriptionDraftController.parseDateKey(activeDateKey)
        : c.startDate;
    final selectedPeriods = c.selectedPeriods;
    final products = _filteredProducts;
    final screenWidth = MediaQuery.of(context).size.width;
    final crossAxisCount = isDesktop ? 3 : (screenWidth >= 640 ? 3 : 2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Stage 4 of 6 • Customize Schedule',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandPurple,
                      letterSpacing: 0.4,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Weekly Meal Customization',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: AppColors.darkCharcoal,
                      letterSpacing: -0.4,
                    ),
                  ),
                ],
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildUtilityButton(
                  icon: Icons.auto_awesome_rounded,
                  label: 'Auto Fill',
                  isPrimary: true,
                  onTap: () => _triggerAutoFill(false),
                ),
                _buildUtilityButton(
                  icon: Icons.delete_sweep_outlined,
                  label: 'Clear All',
                  onTap: () => c.clearAllAssignments(),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Dynamic Week Tabs (W1..Wn)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(weekCount, (index) {
              final active = c.activeWeekIndex == index;
              final days = c.datesForWeek(index);
              final label = days.isEmpty
                  ? 'W${index + 1}'
                  : 'W${index + 1} (${SubscriptionDraftController.formatShortDate(days.first)} – ${SubscriptionDraftController.formatShortDate(days.last)})';
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  selected: active,
                  onSelected: (_) => c.setActiveCursor(weekIndex: index),
                  label: Text(label),
                  labelStyle: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : AppColors.darkCharcoal,
                  ),
                  selectedColor: AppColors.brandPurple,
                  backgroundColor: AppColors.pureWhite,
                  side: BorderSide(
                    color: active ? AppColors.brandPurple : AppColors.borderSubtle,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 12),

        // Delivery Date Strip within active week
        if (weekDates.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: weekDates.map((d) {
                final key = SubscriptionDraftController.toDateKey(d);
                final isSelected = key == activeDateKey;
                final skipped = c.isDateSkipped(key);
                final filledSlots = c.assignedPeriodCountForDate(key);
                final totalSlots = c.selectedPeriods.length;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => c.setActiveCursor(dateKey: key),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 78,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.brandPurple
                            : (skipped ? const Color(0xFFF6F5F8) : AppColors.pureWhite),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.brandPurple
                              : AppColors.borderSubtle,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            _shortWeekday(d.weekday),
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? Colors.white.withValues(alpha: 0.85)
                                  : AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${d.day} ${_shortMonth(d.month)}',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: isSelected ? Colors.white : AppColors.darkCharcoal,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: skipped
                                  ? AppColors.coral.withValues(alpha: 0.18)
                                  : (filledSlots == totalSlots && totalSlots > 0
                                      ? AppColors.electricLime
                                      : (isSelected
                                          ? Colors.white.withValues(alpha: 0.2)
                                          : AppColors.lavenderLight)),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              skipped ? 'SKIPPED' : '$filledSlots/$totalSlots',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: skipped
                                    ? AppColors.coral
                                    : (isSelected && filledSlots != totalSlots
                                        ? Colors.white
                                        : AppColors.brandPurple),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        const SizedBox(height: 12),

        // Multi-Meal-Slot Selector + Skip Day Row for Active Date
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.lavenderLight,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.selectedBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      SubscriptionDraftController.formatFullDate(activeDate),
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkCharcoal,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => c.toggleSkipDate(activeDateKey),
                    icon: Icon(
                      isSkipped ? Icons.restore_rounded : Icons.event_busy_rounded,
                      size: 16,
                      color: isSkipped ? const Color(0xFF0F8A43) : AppColors.coral,
                    ),
                    label: Text(
                      isSkipped ? 'Undo Skip Day' : 'Skip Day',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isSkipped ? const Color(0xFF0F8A43) : AppColors.coral,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: selectedPeriods.map((period) {
                  final active = c.activeMealPeriod == period;
                  final slotItems = c.itemsForSlot(activeDateKey, period);
                  final count = slotItems.fold<int>(0, (s, i) => s + i.quantity);
                  final slotWindow = c.slotForPeriod(period)?.window ?? '';

                  return InkWell(
                    onTap: () => c.setActiveCursor(period: period),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: active ? AppColors.brandPurple : AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: active ? AppColors.brandPurple : AppColors.selectedBorder,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            period.title,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: active ? Colors.white : AppColors.darkCharcoal,
                            ),
                          ),
                          if (slotWindow.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Text(
                              '(${slotWindow.split('–').first.trim()})',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 10.5,
                                color: active
                                    ? Colors.white.withValues(alpha: 0.85)
                                    : AppColors.textMuted,
                              ),
                            ),
                          ],
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: count > 0
                                  ? AppColors.electricLime
                                  : (active
                                      ? Colors.white.withValues(alpha: 0.2)
                                      : const Color(0xFFECE7F4)),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '$count',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: (active && count == 0)
                                    ? Colors.white
                                    : AppColors.brandPurple,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (!isSkipped) ...[
                const SizedBox(height: 10),
                _buildActiveSlotAssignedStrip(c, activeDateKey),
              ] else ...[
                const SizedBox(height: 10),
                const Text(
                  'All meal slots for this date are skipped and excluded from pricing.',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.coral,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Meals / Beverages Category Tabs + Veg/Non-Veg + Search + Sort + Dietary
        Row(
          children: [
            _buildCategoryPill('MEALS', 'Meals'),
            const SizedBox(width: 8),
            _buildCategoryPill('BEVERAGES', 'Beverages'),
            const Spacer(),
            if (!c.vegOnly)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _vegFilter,
                    isDense: true,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.darkCharcoal,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'ALL', child: Text('All Diet')),
                      DropdownMenuItem(value: 'VEG', child: Text('Veg Only')),
                      DropdownMenuItem(value: 'NON_VEG', child: Text('Non-Veg')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _vegFilter = v);
                    },
                  ),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F8A43).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'VEG ONLY ACTIVE',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F8A43),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        // Search & Sort row
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val),
                style: const TextStyle(fontFamily: 'Poppins', fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search salads, sandwiches, drinks...',
                  hintStyle: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12.5,
                    color: AppColors.textMuted,
                  ),
                  prefixIcon: const Icon(Icons.search_rounded, size: 19, color: AppColors.textMuted),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 17),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  filled: true,
                  fillColor: AppColors.pureWhite,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.borderSubtle),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.brandPurple),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.pureWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _sortBy,
                  isDense: true,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkCharcoal,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'RELEVANCE', child: Text('Sort: Featured')),
                    DropdownMenuItem(value: 'PROTEIN_HIGH', child: Text('Protein: High')),
                    DropdownMenuItem(value: 'CALORIES_LOW', child: Text('Calories: Low')),
                    DropdownMenuItem(value: 'FIBRE_HIGH', child: Text('Fibre: High')),
                    DropdownMenuItem(value: 'PRICE_LOW', child: Text('Price: Low')),
                    DropdownMenuItem(value: 'PRICE_HIGH', child: Text('Price: High')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _sortBy = v);
                  },
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Dietary Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildDietaryChip('ALL', 'All Items'),
              _buildDietaryChip('HIGH_PROTEIN', 'High Protein'),
              _buildDietaryChip('LOW_CALORIE', 'Low Calorie'),
              _buildDietaryChip('HIGH_FIBRE', 'High Fibre'),
              _buildDietaryChip('LOW_CARB', 'Low Carb'),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (isSkipped)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFF9F7FC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              children: [
                const Icon(Icons.event_busy_rounded, size: 32, color: AppColors.coral),
                const SizedBox(height: 8),
                const Text(
                  'This delivery day is currently skipped',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkCharcoal,
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => c.toggleSkipDate(activeDateKey),
                  child: const Text(
                    'Restore Date to Assign Meals',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandPurple,
                    ),
                  ),
                ),
              ],
            ),
          )
        else if (products.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFFF9F7FC),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Center(
              child: Text(
                'No matching fresh items for the current filters.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: isDesktop ? 0.72 : 0.67,
            ),
            itemCount: products.length,
            itemBuilder: (context, index) =>
                _buildPlannerProductCard(products[index], activeDateKey),
          ),
      ],
    );
  }

  Widget _buildActiveSlotAssignedStrip(
    SubscriptionDraftController c,
    String activeDateKey,
  ) {
    final items = c.itemsForSlot(activeDateKey, c.activeMealPeriod);
    if (items.isEmpty) {
      return Text(
        'No items assigned to ${c.activeMealPeriod.title} yet — tap + Add below or press Auto Fill.',
        style: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 11.5,
          color: AppColors.textMuted,
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: items.map((item) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.selectedBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${item.name} ×${item.quantity}',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkCharcoal,
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: () => c.removeSlotItemCompletely(
                  activeDateKey,
                  c.activeMealPeriod,
                  item.itemId,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: AppColors.coral,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPlannerProductCard(CatalogProduct product, String dateKey) {
    final c = widget.controller;
    final qty = c.productQuantityInActiveSlot(product.id);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: qty > 0 ? AppColors.selectedBorder : AppColors.borderSubtle,
          width: qty > 0 ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF272139).withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(13)),
                  child: SizedBox(
                    width: double.infinity,
                    height: double.infinity,
                    child: SaladovaImage.asset(
                      product.imagePath,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.circle,
                          size: 8,
                          color: product.isVeg
                              ? const Color(0xFF0F8A43)
                              : const Color(0xFFD32F2F),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${product.calories} kcal',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${product.protein.toStringAsFixed(0)}g Protein • ${product.portion}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '₹${product.price.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                      if (qty == 0)
                        InkWell(
                          onTap: () => c.addProductToSlot(
                            dateKey,
                            c.activeMealPeriod,
                            product,
                          ),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.brandPurple,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              '+ ADD',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        )
                      else
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.brandPurple,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                onTap: () => c.decrementOrRemoveSlotItem(
                                  dateKey,
                                  c.activeMealPeriod,
                                  'prod_${product.id}',
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 5),
                                  child: Icon(Icons.remove,
                                      size: 14, color: Colors.white),
                                ),
                              ),
                              Text(
                                '$qty',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              InkWell(
                                onTap: () => c.addProductToSlot(
                                  dateKey,
                                  c.activeMealPeriod,
                                  product,
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 5),
                                  child: Icon(Icons.add,
                                      size: 14, color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopOrderSummaryPanel() {
    final c = widget.controller;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.selectedBorder, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF272139).withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'SUBSCRIPTION SUMMARY',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppColors.brandPurple,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 10),
          _summaryRow('Preference', c.preference.title),
          _summaryRow('Frequency', '${c.durationWeeks}W • ${c.frequency.title}'),
          _summaryRow(
            'Slots Assigned',
            '${c.assignedSlotCount} / ${c.totalPossibleSlots}',
          ),
          _summaryRow('Meals Selected', '${c.totalMealItemUnits} items'),
          const Divider(height: 22, color: Color(0xFFECE7F4)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Plan Subtotal',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkCharcoal,
                ),
              ),
              Text(
                '₹${c.itemTotal.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandPurple,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (c.activeWeekIndex + 1 < c.totalWeeks)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SaladovaOutlineButton(
                label: 'Next Week (W${c.activeWeekIndex + 2})',
                fullWidth: true,
                onPressed: () =>
                    c.setActiveCursor(weekIndex: c.activeWeekIndex + 1),
              ),
            ),
          SaladovaPrimaryButton(
            label: 'Review Meal Plan',
            fullWidth: true,
            onPressed: c.assignedSlotCount > 0 ? widget.onDoneToSummary : null,
          ),
        ],
      ),
    );
  }

  Widget _buildMobileCollapsibleSummary() {
    final c = widget.controller;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.lavenderLight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.selectedBorder),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(
              () => _mobileSummaryExpanded = !_mobileSummaryExpanded,
            ),
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${c.assignedSlotCount}/${c.totalPossibleSlots} slots • ${c.totalMealItemUnits} items',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                        Text(
                          'Subtotal ₹${c.itemTotal.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.brandPurple,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _mobileSummaryExpanded
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.keyboard_arrow_up_rounded,
                    color: AppColors.brandPurple,
                  ),
                ],
              ),
            ),
          ),
          if (_mobileSummaryExpanded) ...[
            const Divider(height: 1, color: AppColors.selectedBorder),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  _summaryRow('Preference', c.preference.title),
                  _summaryRow('Active Days', '${c.activeNonSkippedDates.length}'),
                  _summaryRow('Skipped Days', '${c.skippedDeliveryDates.length}'),
                  _summaryRow(
                    'Selected Periods',
                    c.selectedPeriods.map((e) => e.title).join(', '),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              color: AppColors.textMuted,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.darkCharcoal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUtilityButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isPrimary = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: isPrimary ? AppColors.electricLime : AppColors.pureWhite,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isPrimary ? AppColors.electricLime : AppColors.borderSubtle,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: isPrimary ? AppColors.brandPurple : AppColors.darkCharcoal,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: isPrimary ? AppColors.brandPurple : AppColors.darkCharcoal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryPill(String key, String label) {
    final active = _catalogTab == key;
    return InkWell(
      onTap: () => setState(() => _catalogTab = key),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.brandPurple : AppColors.pureWhite,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? AppColors.brandPurple : AppColors.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : AppColors.darkCharcoal,
          ),
        ),
      ),
    );
  }

  Widget _buildDietaryChip(String key, String label) {
    final active = _dietaryFilter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: () => setState(() => _dietaryFilter = key),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: active
                ? AppColors.brandPurple.withValues(alpha: 0.1)
                : AppColors.pureWhite,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: active ? AppColors.brandPurple : AppColors.borderSubtle,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? AppColors.brandPurple : AppColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  String _shortWeekday(int weekday) {
    const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    return days[weekday - 1];
  }

  String _shortMonth(int month) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return months[month - 1];
  }
}
