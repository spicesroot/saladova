import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/cart_item.dart';
import '../../models/subscription_draft.dart';
import '../byos_stepper_sheet.dart';

/// Stage 5: Meal Plan Summary
/// Grouped by Week -> Delivery Date -> Meal Period (Breakfast / Lunch / Dinner)
/// Supports Edit / Swap back into Stage 4 cursor & Build from Scratch (BYOS isolated from cart)
class SubscriptionStage5Summary extends StatelessWidget {
  final SubscriptionDraftController controller;

  const SubscriptionStage5Summary({
    super.key,
    required this.controller,
  });

  void _openByosForSlot(
    BuildContext context,
    String dateKey,
    MealPeriod period,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ByosStepperSheet(
        confirmButtonLabel: 'Assign to ${period.title}',
        onAddByosToCart: (CartItem customItem) {
          controller.addCustomByosToSlot(dateKey, period, customItem);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final totalWeeks = c.totalWeeks;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Stage 5 of 6 • Review Schedule',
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
          'Meal Plan Summary',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.darkCharcoal,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${c.assignedSlotCount} of ${c.totalPossibleSlots} meal slots scheduled • Subtotal ₹${c.itemTotal.toStringAsFixed(0)}',
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 18),

        ...List.generate(totalWeeks, (weekIdx) {
          final weekDates = c.datesForWeek(weekIdx);
          if (weekDates.isEmpty) return const SizedBox.shrink();

          return Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.brandPurple,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'WEEK ${weekIdx + 1} (${SubscriptionDraftController.formatShortDate(weekDates.first)} – ${SubscriptionDraftController.formatShortDate(weekDates.last)})',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ...weekDates.map((date) => _buildDateCard(context, date)),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildDateCard(BuildContext context, DateTime date) {
    final c = controller;
    final dateKey = SubscriptionDraftController.toDateKey(date);
    final skipped = c.isDateSkipped(dateKey);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: skipped ? const Color(0xFFF9F7FC) : AppColors.pureWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: skipped ? AppColors.borderSubtle : AppColors.selectedBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  SubscriptionDraftController.formatFullDate(date),
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkCharcoal,
                  ),
                ),
              ),
              if (skipped)
                TextButton(
                  onPressed: () => c.toggleSkipDate(dateKey),
                  child: const Text(
                    'Skipped • Undo',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.coral,
                    ),
                  ),
                ),
            ],
          ),
          if (!skipped) ...[
            const SizedBox(height: 8),
            ...c.selectedPeriods.map((period) {
              final items = c.itemsForSlot(dateKey, period);
              final slot = c.slotForPeriod(period);
              return _buildPeriodSection(context, date, dateKey, period, slot, items);
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildPeriodSection(
    BuildContext context,
    DateTime date,
    String dateKey,
    MealPeriod period,
    SubscriptionDeliverySlot? slot,
    List<SubscriptionMealItem> items,
  ) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF8FC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFECE7F4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.lavenderLight,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  period.title.toUpperCase(),
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandPurple,
                  ),
                ),
              ),
              if (slot != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    slot.window,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ] else
                const Spacer(),
              TextButton.icon(
                onPressed: () => controller.editSlotInPlanner(date, period),
                icon: const Icon(Icons.swap_horiz_rounded, size: 15, color: AppColors.brandPurple),
                label: Text(
                  items.isEmpty ? 'Select' : 'Edit / Swap',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandPurple,
                  ),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              const SizedBox(width: 4),
              TextButton.icon(
                onPressed: () => _openByosForSlot(context, dateKey, period),
                icon: const Icon(Icons.auto_fix_high_rounded, size: 14, color: AppColors.coral),
                label: const Text(
                  'BYOS',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.coral,
                  ),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'No meal assigned yet — tap Select or Build from Scratch (BYOS).',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11.5,
                  color: AppColors.textMuted,
                ),
              ),
            )
          else
            ...items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: SaladovaImage.asset(
                          item.imagePath,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkCharcoal,
                            ),
                          ),
                          Text(
                            '${item.subtitle}${item.isByos ? ' • Custom BYOS' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '₹${item.lineTotal.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                        if (item.quantity > 1)
                          Text(
                            'Qty ${item.quantity}',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 10.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: AppColors.coral,
                      ),
                      onPressed: () => controller.removeSlotItemCompletely(
                        dateKey,
                        period,
                        item.itemId,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
