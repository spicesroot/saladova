import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../models/cart_item.dart';

/// Reusable capsule-shaped floating cart bar positioned above the bottom navigation.
/// Pure white surface with Coral primary CTA (`View Cart`) and an interactive `X -> Remove` flow.
class SaladovaFloatingCartBar extends StatefulWidget {
  final List<CartItem> cartItems;
  final VoidCallback onTap;
  final ValueChanged<CartItem>? onRemoveItem;

  const SaladovaFloatingCartBar({
    super.key,
    required this.cartItems,
    required this.onTap,
    this.onRemoveItem,
  });

  @override
  State<SaladovaFloatingCartBar> createState() => _SaladovaFloatingCartBarState();
}

class _SaladovaFloatingCartBarState extends State<SaladovaFloatingCartBar> {
  bool _showRemoveAction = false;

  @override
  void didUpdateWidget(SaladovaFloatingCartBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.cartItems.isEmpty) {
      _showRemoveAction = false;
    } else if (oldWidget.cartItems.length != widget.cartItems.length ||
        (oldWidget.cartItems.isNotEmpty &&
            oldWidget.cartItems.last.id != widget.cartItems.last.id)) {
      _showRemoveAction = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.cartItems.isEmpty) {
      return const SizedBox.shrink();
    }

    final targetItem = widget.cartItems.last;
    final totalQuantity = widget.cartItems.fold<int>(0, (sum, item) => sum + item.quantity);
    final totalAmount = widget.cartItems.fold<double>(0.0, (sum, item) => sum + item.total);
    final itemLabel = totalQuantity == 1 ? '1 item' : '$totalQuantity items';
    final summaryTitle = widget.cartItems.length == 1
        ? targetItem.name
        : '${targetItem.name} + ${widget.cartItems.length - 1} more';

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 368, minHeight: 62),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        decoration: BoxDecoration(
          color: AppColors.pureWhite,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: const Color(0xFFEBE7F2), width: 1.0),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF272139).withValues(alpha: 0.12),
              blurRadius: 22,
              spreadRadius: 0,
              offset: const Offset(0, 6),
            ),
            BoxShadow(
              color: const Color(0xFF500073).withValues(alpha: 0.05),
              blurRadius: 10,
              spreadRadius: -2,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // Product Thumbnail + Order Summary (tappable to open Cart)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (_showRemoveAction) {
                    setState(() => _showRemoveAction = false);
                  } else {
                    widget.onTap();
                  }
                },
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFEBE7F2), width: 1.0),
                      ),
                      child: ClipOval(
                        child: SaladovaImage.asset(
                          targetItem.image,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            summaryTitle,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF272139),
                              height: 1.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 1.5),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  itemLabel,
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFF756F86),
                                    height: 1.2,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const Text(
                                ' • ',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFFBFB9CC),
                                ),
                              ),
                              Text(
                                '₹${totalAmount.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF272139),
                                  height: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(width: 8),

            // Animated horizontal transition between [View Cart + X] and [Dismiss + Remove]
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  final offsetAnim = Tween<Offset>(
                    begin: const Offset(0.25, 0.0),
                    end: Offset.zero,
                  ).animate(animation);
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(position: offsetAnim, child: child),
                  );
                },
                child: _showRemoveAction
                    ? _buildRemoveConfirmControls(targetItem)
                    : _buildDefaultControls(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDefaultControls() {
    return Row(
      key: const ValueKey('default_cart_controls'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: AppColors.coral,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(22),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Text(
                'View Cart',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.1,
                ),
              ),
            ),
          ),
        ),
        if (widget.onRemoveItem != null) ...[
          const SizedBox(width: 6),
          Material(
            color: const Color(0xFFF4F2F8),
            shape: const CircleBorder(),
            child: InkWell(
              onTap: () => setState(() => _showRemoveAction = true),
              customBorder: const CircleBorder(),
              child: const SizedBox(
                width: 30,
                height: 30,
                child: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: Color(0xFF6C667E),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildRemoveConfirmControls(CartItem targetItem) {
    return Row(
      key: const ValueKey('remove_confirm_controls'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: const Color(0xFFF4F2F8),
          shape: const CircleBorder(),
          child: InkWell(
            onTap: () => setState(() => _showRemoveAction = false),
            customBorder: const CircleBorder(),
            child: const SizedBox(
              width: 30,
              height: 30,
              child: Icon(
                Icons.arrow_back_rounded,
                size: 16,
                color: Color(0xFF6C667E),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Material(
          color: const Color(0xFFD92D20),
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            onTap: () {
              setState(() => _showRemoveAction = false);
              widget.onRemoveItem?.call(targetItem);
            },
            borderRadius: BorderRadius.circular(22),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.delete_outline_rounded, size: 14, color: Colors.white),
                  SizedBox(width: 4),
                  Text(
                    'Remove',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
