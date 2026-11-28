import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../models/cart_item.dart';

/// Polished SALADOVA Cart Sheet displaying all selected Fresh Food and Natural
/// Products cleanly with responsive multi-item scrolling, branded quantity controls,
/// coupon application, price breakdown, and full-width Proceed to Checkout CTA.
class CartSheet extends StatelessWidget {
  final List<CartItem> cartItems;
  final ValueListenable<int> cartRevision;
  final DeliveryConfig deliveryConfig;
  final Map<String, dynamic>? activeKitchen;
  final TextEditingController promoController;
  final bool isPromoApplied;
  final double appliedDiscount;
  final SaladovaApiClient apiClient;
  final VoidCallback onCartMutated;
  final void Function({
    required bool applied,
    String? code,
    required double discount,
  }) onPromoUpdated;
  final VoidCallback onExploreMenu;
  final VoidCallback onProceedToCheckout;

  const CartSheet({
    super.key,
    required this.cartItems,
    required this.cartRevision,
    required this.deliveryConfig,
    required this.activeKitchen,
    required this.promoController,
    required this.isPromoApplied,
    required this.appliedDiscount,
    required this.apiClient,
    required this.onCartMutated,
    required this.onPromoUpdated,
    required this.onExploreMenu,
    required this.onProceedToCheckout,
  });

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bottomInset = media.viewInsets.bottom;
    final safeBottom = media.padding.bottom;
    final availableHeight = (media.size.height - bottomInset).clamp(280.0, media.size.height);

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ValueListenableBuilder<int>(
        valueListenable: cartRevision,
        builder: (context, _, __) {
          final isCartEmpty = cartItems.isEmpty;
          final totalUnits =
              cartItems.fold<int>(0, (sum, item) => sum + item.quantity);
          final subtotal =
              cartItems.fold<double>(0.0, (sum, item) => sum + item.total);
          final rawDiscount = isPromoApplied
              ? (appliedDiscount > 0 ? appliedDiscount : subtotal * 0.10)
              : 0.0;
          final discount = rawDiscount.clamp(0.0, subtotal);

          final freeThreshold = deliveryConfig.freeDeliveryThreshold ??
              double.tryParse(
                activeKitchen?['freeDeliveryThreshold']?.toString() ?? '499.0',
              ) ??
              499.0;
          final baseFee = deliveryConfig.deliveryChargeAmount;
          final deliveryFee = subtotal >= freeThreshold ? 0.0 : baseFee;
          final gst = (subtotal - discount) * 0.05;
          final grandTotal = (subtotal - discount) + deliveryFee + gst;

          return Container(
            constraints: BoxConstraints(maxHeight: availableHeight * 0.88),
            decoration: const BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Header & Drag Handle
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
                  child: Column(
                    children: [
                      Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCD7E6),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Text(
                            'Your Fresh Bag',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkCharcoal,
                              letterSpacing: -0.3,
                            ),
                          ),
                          if (!isCartEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.lavenderLight,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$totalUnits ${totalUnits == 1 ? 'item' : 'items'}',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.brandPurple,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.darkCharcoal,
                              size: 22,
                            ),
                            onPressed: () => Navigator.pop(context),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFECE7F4)),

                // 2. Empty State OR Scrollable Product List
                if (isCartEmpty)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      24,
                      24,
                      24 + (bottomInset > 0 ? 8 : safeBottom),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 120,
                          height: 120,
                          child: SaladovaImage.asset(
                            'assets/images/empty_states/empty_cart.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Your Bag is Empty',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Add a fresh chef salad, healthy bowl, or explore Spices Roots natural pantry!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                            color: AppColors.textMuted,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 18),
                        SaladovaPrimaryButton(
                          label: 'Start Exploring Menu',
                          fullWidth: true,
                          onPressed: onExploreMenu,
                        ),
                      ],
                    ),
                  )
                else ...[
                  Flexible(
                    fit: FlexFit.loose,
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      itemCount: cartItems.length,
                      separatorBuilder: (_, __) => const Divider(
                        height: 18,
                        color: Color(0xFFF0ECF6),
                      ),
                      itemBuilder: (context, index) => _buildCartProductRow(
                        index: index,
                        item: cartItems[index],
                      ),
                    ),
                  ),

                  // 3. Bottom Summary, Coupon Input & Full-Width Proceed CTA
                  Container(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      12,
                      20,
                      16 + (bottomInset > 0 ? 4 : safeBottom),
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite,
                      border: const Border(
                        top: BorderSide(color: Color(0xFFECE7F4)),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF272139).withValues(alpha: 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, -3),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Promo Code Input
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 42,
                                child: TextField(
                                  controller: promoController,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.darkCharcoal,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'Enter coupon (Try: FRESHBOLD)',
                                    hintStyle: const TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 12,
                                      color: AppColors.textMuted,
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    isDense: true,
                                    filled: true,
                                    fillColor: const Color(0xFFFAF8FC),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: const BorderSide(
                                        color: AppColors.borderSubtle,
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: const BorderSide(
                                        color: AppColors.brandPurple,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 42,
                              child: ElevatedButton(
                                onPressed: () =>
                                    _applyCoupon(context, subtotal),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.brandPurple,
                                  foregroundColor: AppColors.pureWhite,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: Text(
                                  isPromoApplied ? 'Applied' : 'Apply',
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        _priceRow(
                          'Subtotal',
                          '₹${subtotal.toStringAsFixed(2)}',
                        ),
                        if (isPromoApplied)
                          _priceRow(
                            'Promo Discount',
                            '-₹${discount.toStringAsFixed(2)}',
                            isHighlight: true,
                          ),
                        _priceRow(
                          'Delivery Charges',
                          deliveryFee == 0
                              ? 'FREE'
                              : '₹${deliveryFee.toStringAsFixed(2)}',
                          isHighlight: deliveryFee == 0,
                        ),
                        _priceRow('GST (5%)', '₹${gst.toStringAsFixed(2)}'),
                        const Divider(height: 16, color: Color(0xFFECE7F4)),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Total Payable',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.darkCharcoal,
                              ),
                            ),
                            Text(
                              '₹${grandTotal.toStringAsFixed(2)}',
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

                        // Full-Width Proceed to Checkout CTA
                        SaladovaPrimaryButton(
                          label:
                              'Proceed to Checkout • ₹${grandTotal.toStringAsFixed(0)} →',
                          fullWidth: true,
                          onPressed: onProceedToCheckout,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildCartProductRow({
    required int index,
    required CartItem item,
  }) {
    final packText = (item.subtitle ?? '').trim();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Thumbnail matching SALADOVA card radius & subtle border
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: const Color(0xFFECE7F4)),
            color: const Color(0xFFFAF8FC),
          ),
          clipBehavior: Clip.antiAlias,
          child: SaladovaImage.asset(
            item.image,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(width: 12),

        // Product Name, Pack Size / Weight & Unit Price
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                item.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkCharcoal,
                  height: 1.25,
                ),
              ),
              if (packText.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  packText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted,
                    height: 1.2,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Row(
                children: [
                  Text(
                    '₹${item.price.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                  if (item.quantity > 1) ...[
                    const SizedBox(width: 6),
                    Text(
                      '• ₹${item.total.toStringAsFixed(0)} total',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.brandPurple,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),

        // Branded SALADOVA Quantity Stepper Control
        Container(
          height: 34,
          decoration: BoxDecoration(
            color: const Color(0xFFF8F5FC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.selectedBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () {
                  if (item.quantity > 1) {
                    item.quantity--;
                  } else {
                    cartItems.removeAt(index);
                  }
                  onCartMutated();
                },
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(9),
                ),
                child: SizedBox(
                  width: 32,
                  height: 34,
                  child: Icon(
                    item.quantity == 1
                        ? Icons.delete_outline_rounded
                        : Icons.remove_rounded,
                    size: 16,
                    color: item.quantity == 1
                        ? AppColors.coral
                        : AppColors.brandPurple,
                  ),
                ),
              ),
              Container(
                constraints: const BoxConstraints(minWidth: 24),
                alignment: Alignment.center,
                child: Text(
                  '${item.quantity}',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkCharcoal,
                  ),
                ),
              ),
              InkWell(
                onTap: () {
                  item.quantity++;
                  onCartMutated();
                },
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(9),
                ),
                child: const SizedBox(
                  width: 32,
                  height: 34,
                  child: Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: AppColors.brandPurple,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _priceRow(String label, String value, {bool isHighlight = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: AppColors.textMuted,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isHighlight
                  ? const Color(0xFF0F8A43)
                  : AppColors.darkCharcoal,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _applyCoupon(BuildContext context, double subtotal) async {
    final code = promoController.text.trim();
    if (code.isEmpty) return;

    try {
      final check = await apiClient.validateCoupon(code, subtotal);
      final data = check['data'];
      if (check['success'] == true && data != null && data['isValid'] == true) {
        onPromoUpdated(
          applied: true,
          code: data['code']?.toString(),
          discount: double.tryParse(data['discountAmount'].toString()) ?? 0.0,
        );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(data['message'] ?? 'Coupon applied!')),
          );
        }
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(data?['message'] ?? 'Invalid coupon code.')),
          );
        }
      }
    } catch (_) {
      if (code.toUpperCase() == 'FRESHBOLD' && subtotal >= 250) {
        onPromoUpdated(
          applied: true,
          code: 'FRESHBOLD',
          discount: subtotal * 0.10,
        );
      }
    }
  }
}
