import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/subscription_draft.dart';

/// Stage 1: Choose Your Preferences (Goal + Veg Only toggle)
class SubscriptionStage1Preferences extends StatelessWidget {
  final SubscriptionDraftController controller;

  const SubscriptionStage1Preferences({
    super.key,
    required this.controller,
  });

  IconData _iconForPreference(SubscriptionPreference pref) {
    switch (pref) {
      case SubscriptionPreference.highProtein:
        return Icons.fitness_center_rounded;
      case SubscriptionPreference.lowCalorie:
        return Icons.local_fire_department_rounded;
      case SubscriptionPreference.highFibre:
        return Icons.eco_rounded;
      case SubscriptionPreference.customMenu:
        return Icons.tune_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isWide = screenWidth >= 820;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Stage 1 of 6 • Personalize Goal',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.brandPurple,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Choose Your Preferences',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.darkCharcoal,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Select your primary nutrition direction. This guides Auto Fill and daily meal recommendations across your plan.',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
            color: AppColors.textMuted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),

        // Veg Only Toggle Card
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: controller.vegOnly
                ? const Color(0xFF0F8A43).withValues(alpha: 0.05)
                : AppColors.pureWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: controller.vegOnly
                  ? const Color(0xFF0F8A43)
                  : AppColors.borderSubtle,
              width: controller.vegOnly ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFF0F8A43).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.spa_rounded,
                  color: Color(0xFF0F8A43),
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Veg Only',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkCharcoal,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Strictly show plant-based & vegetarian meals across all weeks',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: controller.vegOnly,
                activeTrackColor: const Color(0xFF0F8A43),
                onChanged: controller.setVegOnly,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Preference Cards Grid / Column
        if (isWide)
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 2.25,
            children: SubscriptionPreference.values
                .map((pref) => _buildPreferenceCard(pref))
                .toList(),
          )
        else
          Column(
            children: SubscriptionPreference.values
                .map(
                  (pref) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _buildPreferenceCard(pref),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }

  Widget _buildPreferenceCard(SubscriptionPreference pref) {
    final isSelected = controller.preference == pref;

    return InkWell(
      onTap: () => controller.setPreference(pref),
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.brandPurple.withValues(alpha: 0.04)
              : AppColors.pureWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.selectedBorder : AppColors.borderSubtle,
            width: isSelected ? 1.8 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF272139).withValues(alpha: isSelected ? 0.06 : 0.02),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.brandPurple
                    : AppColors.lavenderLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _iconForPreference(pref),
                color: isSelected ? Colors.white : AppColors.brandPurple,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          pref.title,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.electricLime.withValues(alpha: 0.28)
                              : AppColors.lavenderLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          pref.badge,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.brandPurple,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    pref.subtitle,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12.5,
                      color: AppColors.textMuted,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(
              isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
              color: isSelected ? AppColors.brandPurple : AppColors.borderSubtle,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

/// Stage 2: Choose Your Timings (Multi-select Meal Periods & Slot Windows)
class SubscriptionStage2Timings extends StatelessWidget {
  final SubscriptionDraftController controller;
  final List<SubscriptionDeliverySlot>? dynamicSlots;

  const SubscriptionStage2Timings({
    super.key,
    required this.controller,
    this.dynamicSlots,
  });

  List<SubscriptionDeliverySlot> _slotsFor(MealPeriod period) {
    if (dynamicSlots != null && dynamicSlots!.isNotEmpty) {
      final matching = dynamicSlots!.where((s) => s.period == period).toList();
      if (matching.isNotEmpty) return matching;
    }
    return SubscriptionDeliverySlot.defaultSlotsByPeriod[period] ?? const [];
  }

  IconData _iconForPeriod(MealPeriod period) {
    switch (period) {
      case MealPeriod.breakfast:
        return Icons.wb_sunny_outlined;
      case MealPeriod.lunch:
        return Icons.light_mode_rounded;
      case MealPeriod.dinner:
        return Icons.nights_stay_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedPeriods = controller.selectedPeriods;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Stage 2 of 6 • Daily Delivery Windows',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.brandPurple,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Choose Your Timings',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.darkCharcoal,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Select one or more meal periods per day and pick your preferred kitchen delivery window for each selected period.',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13.5,
            color: AppColors.textMuted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 18),

        // Selected Timings Summary Pill Banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.lavenderLight,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.selectedBorder),
          ),
          child: selectedPeriods.isEmpty
              ? const Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: AppColors.coral, size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Select at least one meal period (Breakfast, Lunch, or Dinner) to continue.',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ACTIVE DAILY SCHEDULE (${selectedPeriods.length} MEAL${selectedPeriods.length > 1 ? 'S' : ''}/DAY)',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brandPurple,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: selectedPeriods.map((period) {
                        final slot = controller.slotForPeriod(period);
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.selectedBorder),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _iconForPeriod(period),
                                size: 14,
                                color: AppColors.brandPurple,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${period.title}: ${slot?.window ?? 'Pick slot'}',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.darkCharcoal,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 18),

        // Breakfast, Lunch, Dinner Multi-Select Cards
        ...MealPeriod.values.map((period) {
          final isSelected = controller.isPeriodSelected(period);
          final selectedSlot = controller.slotForPeriod(period);
          final availableSlots = _slotsFor(period);

          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.brandPurple.withValues(alpha: 0.03)
                    : AppColors.pureWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected ? AppColors.selectedBorder : AppColors.borderSubtle,
                  width: isSelected ? 1.8 : 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => controller.toggleMealPeriod(period),
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.brandPurple
                                  : AppColors.lavenderLight,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              _iconForPeriod(period),
                              color: isSelected ? Colors.white : AppColors.brandPurple,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  period.title,
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.darkCharcoal,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  period.subtitle,
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: isSelected ? AppColors.brandPurple : Colors.transparent,
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: isSelected ? AppColors.brandPurple : AppColors.borderSubtle,
                                width: 1.6,
                              ),
                            ),
                            child: isSelected
                                ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (isSelected) ...[
                    const Divider(height: 1, color: Color(0xFFECE7F4)),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'SELECT DELIVERY SLOT',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMuted,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: availableSlots.map((slot) {
                              final slotActive = selectedSlot?.id == slot.id;
                              return InkWell(
                                onTap: () => controller.selectSlotForPeriod(period, slot),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: slotActive
                                        ? AppColors.brandPurple
                                        : AppColors.pureWhite,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: slotActive
                                          ? AppColors.brandPurple
                                          : AppColors.borderSubtle,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        slot.label,
                                        style: TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: slotActive
                                              ? Colors.white
                                              : AppColors.darkCharcoal,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        slot.window,
                                        style: TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: slotActive
                                              ? Colors.white.withValues(alpha: 0.9)
                                              : AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

/// Stage 3: Choose Your Dates (Two-month Calendar + Frequency + 1..4 Week Duration)
class SubscriptionStage3Dates extends StatefulWidget {
  final SubscriptionDraftController controller;

  const SubscriptionStage3Dates({
    super.key,
    required this.controller,
  });

  @override
  State<SubscriptionStage3Dates> createState() => _SubscriptionStage3DatesState();
}

class _SubscriptionStage3DatesState extends State<SubscriptionStage3Dates> {
  late DateTime _baseMonth;
  bool _pickingEndDate = false;

  @override
  void initState() {
    super.initState();
    final start = widget.controller.startDate;
    _baseMonth = DateTime(start.year, start.month, 1);
  }

  void _shiftMonths(int delta) {
    setState(() {
      _baseMonth = DateTime(_baseMonth.year, _baseMonth.month + delta, 1);
    });
  }

  void _onTapCalendarDate(DateTime tapped) {
    final now = DateTime.now();
    final minAllowed = DateTime(now.year, now.month, now.day);
    if (tapped.isBefore(minAllowed)) return;

    if (_pickingEndDate) {
      if (tapped.isBefore(widget.controller.startDate)) {
        widget.controller.selectCalendarStartDate(tapped);
      } else {
        widget.controller.setDateRange(widget.controller.startDate, tapped);
        setState(() => _pickingEndDate = false);
      }
    } else {
      widget.controller.selectCalendarStartDate(tapped);
      setState(() => _pickingEndDate = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final deliveryDates = c.deliveryDates;
    final deliveryKeys =
        deliveryDates.map(SubscriptionDraftController.toDateKey).toSet();
    final isWide = MediaQuery.of(context).size.width >= 820;

    final nextMonth = DateTime(_baseMonth.year, _baseMonth.month + 1, 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Stage 3 of 6 • Plan Calendar',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.brandPurple,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Choose Your Dates',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.darkCharcoal,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Set your subscription duration, delivery frequency, and exact calendar start and end dates.',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13.5,
            color: AppColors.textMuted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),

        // Duration Options: 1, 2, 3, 4 Weeks
        const Text(
          'DURATION',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.textMuted,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [1, 2, 3, 4].map((weeks) {
            final isSelected = c.durationWeeks == weeks;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: weeks == 4 ? 0 : 8),
                child: InkWell(
                  onTap: () {
                    setState(() => _pickingEndDate = false);
                    c.setDurationWeeks(weeks);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.brandPurple : AppColors.pureWhite,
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
                          '$weeks Week${weeks > 1 ? 's' : ''}',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isSelected ? Colors.white : AppColors.darkCharcoal,
                          ),
                        ),
                        Text(
                          '${weeks * 7}d',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 10.5,
                            color: isSelected
                                ? Colors.white.withValues(alpha: 0.85)
                                : AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),

        // Frequency Pills
        const Text(
          'DELIVERY DAYS',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.textMuted,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: DeliveryFrequency.values.map((freq) {
            final isSelected = c.frequency == freq;
            return InkWell(
              onTap: () => c.setFrequency(freq),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.brandPurple.withValues(alpha: 0.08)
                      : AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? AppColors.brandPurple : AppColors.borderSubtle,
                    width: isSelected ? 1.5 : 1.0,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      freq.title,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? AppColors.brandPurple
                            : AppColors.darkCharcoal,
                      ),
                    ),
                    Text(
                      freq.shortSubtitle,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),

        // Start / End interactive selector pills
        Row(
          children: [
            Expanded(
              child: _buildDateRoleChip(
                label: 'START DATE',
                value: SubscriptionDraftController.formatFullDate(c.startDate),
                active: !_pickingEndDate,
                onTap: () => setState(() => _pickingEndDate = false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildDateRoleChip(
                label: 'END DATE',
                value: SubscriptionDraftController.formatFullDate(c.endDate),
                active: _pickingEndDate,
                onTap: () => setState(() => _pickingEndDate = true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Dual-Month Calendar Interface
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded, color: AppColors.darkCharcoal),
                    onPressed: () => _shiftMonths(-1),
                    visualDensity: VisualDensity.compact,
                  ),
                  Text(
                    _pickingEndDate
                        ? 'Tap an End Date on the calendar (up to 4 weeks)'
                        : 'Tap a Start Date on the calendar',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.brandPurple,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded, color: AppColors.darkCharcoal),
                    onPressed: () => _shiftMonths(1),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _buildMonthGrid(_baseMonth, deliveryKeys)),
                    const SizedBox(width: 24),
                    Expanded(child: _buildMonthGrid(nextMonth, deliveryKeys)),
                  ],
                )
              else
                Column(
                  children: [
                    _buildMonthGrid(_baseMonth, deliveryKeys),
                    const SizedBox(height: 20),
                    _buildMonthGrid(nextMonth, deliveryKeys),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Selected Date & Delivery Summary Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.lavenderLight,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.selectedBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.brandPurple,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${deliveryDates.length} Delivery Days • ${c.durationWeeks} Week${c.durationWeeks > 1 ? 's' : ''} • ${c.frequency.title}',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkCharcoal,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${SubscriptionDraftController.formatShortDate(c.startDate)} → ${SubscriptionDraftController.formatShortDate(c.endDate)} (${c.selectedPeriods.length} meal slot${c.selectedPeriods.length > 1 ? 's' : ''}/day)',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDateRoleChip({
    required String label,
    required String value,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: active
              ? AppColors.brandPurple.withValues(alpha: 0.06)
              : AppColors.pureWhite,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? AppColors.brandPurple : AppColors.borderSubtle,
            width: active ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: active ? AppColors.brandPurple : AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.darkCharcoal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthGrid(DateTime monthStart, Set<String> deliveryKeys) {
    final daysInMonth = DateTime(monthStart.year, monthStart.month + 1, 0).day;
    final leadingBlanks = (monthStart.weekday - 1) % 7; // Mon = 0 .. Sun = 6
    final today = DateTime.now();
    final minDate = DateTime(today.year, today.month, today.day);
    final c = widget.controller;

    final cells = <Widget>[];
    for (int i = 0; i < leadingBlanks; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (int day = 1; day <= daysInMonth; day++) {
      final date = DateTime(monthStart.year, monthStart.month, day);
      final key = SubscriptionDraftController.toDateKey(date);
      final isPast = date.isBefore(minDate);
      final isStart = date == c.startDate;
      final isEnd = date == c.endDate;
      final isDeliveryDay = deliveryKeys.contains(key);
      final inSpan = !date.isBefore(c.startDate) && !date.isAfter(c.endDate);

      Color bg = Colors.transparent;
      Color fg = isPast ? const Color(0xFFBDB6C9) : AppColors.darkCharcoal;
      BoxBorder? border;

      if (isStart || isEnd) {
        bg = AppColors.brandPurple;
        fg = Colors.white;
      } else if (isDeliveryDay) {
        bg = AppColors.electricLime.withValues(alpha: 0.35);
        fg = AppColors.darkCharcoal;
      } else if (inSpan) {
        bg = const Color(0xFFF3EFF8);
        fg = AppColors.textMuted;
      }

      if (isDeliveryDay && !(isStart || isEnd)) {
        border = Border.all(color: AppColors.selectedBorder, width: 1.0);
      }

      cells.add(
        InkWell(
          onTap: isPast ? null : () => _onTapCalendarDate(date),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
              border: border,
            ),
            child: Center(
              child: Text(
                '$day',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12.5,
                  fontWeight: (isStart || isEnd || isDeliveryDay)
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: fg,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          SubscriptionDraftController.formatMonthYear(monthStart),
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.darkCharcoal,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
              .map(
                (label) => Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.15,
          children: cells,
        ),
      ],
    );
  }
}
