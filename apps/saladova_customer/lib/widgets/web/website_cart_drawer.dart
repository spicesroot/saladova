import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/cart_item.dart';
import '../../services/website_app_store.dart';

/// Shared navigator key and active route tracker for the Website app so
/// floating controls always resolve a live overlay/navigator context.
final GlobalKey<NavigatorState> websiteNavigatorKey = GlobalKey<NavigatorState>();
final ValueNotifier<String> websiteRouteNotifier = ValueNotifier<String>('/');

class WebsiteRouteTracker extends NavigatorObserver {
  void _syncRoute(Route<dynamic>? route) {
    final name = (route?.settings.name ?? '/').trim();
    final path = Uri.tryParse(name.isEmpty ? '/' : name)?.path ?? '/';
    final normalized = (path.length > 1 && path.endsWith('/'))
        ? path.substring(0, path.length - 1)
        : (path.isEmpty ? '/' : path);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (websiteRouteNotifier.value != normalized) {
        websiteRouteNotifier.value = normalized;
      }
    });
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    if (route is PageRoute) _syncRoute(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    if (previousRoute is PageRoute) _syncRoute(previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (newRoute is PageRoute) _syncRoute(newRoute);
  }
}

/// Opens the Website Cart Panel mirroring the exact SALADOVA Mobile App
/// bottom-sheet Cart experience (`CartSheet` in `lib/screens/cart_sheet.dart`),
/// scaled up cleanly in width, spacing, thumbnails, typography, and controls
/// for comfortable desktop use while keeping identical interactions.
Future<void> showWebsiteCartOverlay([BuildContext? fallbackContext]) async {
  final store = WebsiteAppStore.instance;
  if (store.isCartOpen) return;

  final dialogCtx =
      websiteNavigatorKey.currentState?.overlay?.context ?? fallbackContext;
  if (dialogCtx == null || !dialogCtx.mounted) return;

  store.setCartOpen(true);
  try {
    await showGeneralDialog<void>(
      context: dialogCtx,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Close cart',
      barrierColor: Colors.black.withValues(alpha: 0.45),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, _, __) {
        return _WebsiteCartSheetHost(
          onClose: () => Navigator.of(ctx, rootNavigator: true).pop(),
          onExploreMenu: () {
            Navigator.of(ctx, rootNavigator: true).pop();
            websiteNavigatorKey.currentState?.pushNamed('/natural-products');
          },
          onProceedToCheckout: () {
            Navigator.of(ctx, rootNavigator: true).pop();
            websiteNavigatorKey.currentState?.pushNamed('/checkout');
          },
        );
      },
      transitionBuilder: (_, animation, __, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.0, 1.0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    );
  } finally {
    store.setCartOpen(false);
  }
}

class _WebsiteCartSheetHost extends StatelessWidget {
  final VoidCallback onClose;
  final VoidCallback onExploreMenu;
  final VoidCallback onProceedToCheckout;

  const _WebsiteCartSheetHost({
    required this.onClose,
    required this.onExploreMenu,
    required this.onProceedToCheckout,
  });

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final height = media.size.height;
    final bottomInset = media.viewInsets.bottom;
    final isDesktop = width >= 720;
    final sheetWidth = isDesktop ? (width >= 1024 ? 640.0 : 540.0) : width;
    final availableHeight = (height - bottomInset).clamp(320.0, height);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): onClose,
      },
      child: Focus(
        autofocus: true,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              color: AppColors.pureWhite,
              elevation: 28,
              shadowColor: const Color(0xFF272139).withValues(alpha: 0.24),
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(isDesktop ? 28 : 24),
              ),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: sheetWidth,
                  maxHeight: availableHeight * 0.88,
                ),
                child: WebsiteMobileSyncedCartView(
                  isDesktop: isDesktop,
                  onClose: onClose,
                  onContinueShopping: onClose,
                  onExploreMenu: onExploreMenu,
                  onProceedToCheckout: onProceedToCheckout,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Core Cart Panel mirroring `CartSheet` (`lib/screens/cart_sheet.dart`) in
/// layout, hierarchy, controls, promo code flow, price rows, and checkout CTA,
/// proportionally scaled for desktop screens.
class WebsiteMobileSyncedCartView extends StatefulWidget {
  final bool isDesktop;
  final bool embedInScrollPage;
  final VoidCallback? onClose;
  final VoidCallback onContinueShopping;
  final VoidCallback onExploreMenu;
  final VoidCallback onProceedToCheckout;

  const WebsiteMobileSyncedCartView({
    super.key,
    required this.isDesktop,
    this.embedInScrollPage = false,
    this.onClose,
    required this.onContinueShopping,
    required this.onExploreMenu,
    required this.onProceedToCheckout,
  });

  @override
  State<WebsiteMobileSyncedCartView> createState() =>
      _WebsiteMobileSyncedCartViewState();
}

class _WebsiteMobileSyncedCartViewState
    extends State<WebsiteMobileSyncedCartView> {
  final TextEditingController _promoController = TextEditingController();
  bool _isApplyingPromo = false;
  String? _promoFeedback;
  bool _promoSuccess = false;

  @override
  void initState() {
    super.initState();
    final existingCode = WebsiteAppStore.instance.appliedCouponCode;
    if (existingCode != null && existingCode.isNotEmpty) {
      _promoController.text = existingCode;
    }
  }

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  Future<void> _handleCouponAction(WebsiteAppStore store) async {
    setState(() {
      _isApplyingPromo = true;
      _promoFeedback = null;
      _promoSuccess = false;
    });
    final err = await store.applyCoupon(_promoController.text);
    if (!mounted) return;
    setState(() {
      _isApplyingPromo = false;
      _promoSuccess = err == null;
      _promoFeedback = err ?? 'Coupon applied!';
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;
    final isDesktop = widget.isDesktop;

    return ListenableBuilder(
      listenable: store,
      builder: (ctx, _) {
        final items = store.cartItems;
        final isCartEmpty = items.isEmpty;
        final totalUnits = store.totalCartCount;
        final subtotal = store.subtotal;
        final discount = store.effectiveDiscount;
        final deliveryFee = store.deliveryFee;
        final gst = store.gst;
        final grandTotal = store.grandTotal;
        final bottomSafe = MediaQuery.of(ctx).padding.bottom;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Header & Drag Handle matching CartSheet verbatim
            Padding(
              padding: EdgeInsets.fromLTRB(
                isDesktop ? 28 : 20,
                isDesktop ? 14 : 10,
                isDesktop ? 20 : 12,
                isDesktop ? 14 : 10,
              ),
              child: Column(
                children: [
                  if (!widget.embedInScrollPage) ...[
                    Container(
                      width: isDesktop ? 48 : 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCD7E6),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    SizedBox(height: isDesktop ? 14 : 10),
                  ],
                  Row(
                    children: [
                      Text(
                        'Your Fresh Bag',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: isDesktop ? 23 : 19,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkCharcoal,
                          letterSpacing: -0.3,
                        ),
                      ),
                      if (!isCartEmpty) ...[
                        SizedBox(width: isDesktop ? 10 : 8),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: isDesktop ? 11 : 8,
                            vertical: isDesktop ? 3.5 : 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.lavenderLight,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$totalUnits ${totalUnits == 1 ? 'item' : 'items'}',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: isDesktop ? 12.5 : 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.brandPurple,
                            ),
                          ),
                        ),
                      ],
                      const Spacer(),
                      if (widget.onClose != null)
                        IconButton(
                          icon: Icon(
                            Icons.close_rounded,
                            color: AppColors.darkCharcoal,
                            size: isDesktop ? 24 : 22,
                          ),
                          onPressed: widget.onClose,
                          padding: EdgeInsets.zero,
                          constraints: BoxConstraints(
                            minWidth: isDesktop ? 38 : 34,
                            minHeight: isDesktop ? 38 : 34,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFECE7F4)),

            // 2. Empty State OR Scrollable Product List matching CartSheet
            if (isCartEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isDesktop ? 36 : 24,
                  isDesktop ? 36 : 24,
                  isDesktop ? 36 : 24,
                  (isDesktop ? 36 : 24) + bottomSafe,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: isDesktop ? 156 : 120,
                      height: isDesktop ? 156 : 120,
                      child: const SaladovaImage.asset(
                        'assets/images/empty_states/empty_cart.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                    SizedBox(height: isDesktop ? 18 : 14),
                    Text(
                      'Your Bag is Empty',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: isDesktop ? 21 : 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkCharcoal,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: Text(
                        'Add a fresh chef salad, healthy bowl, or explore Spices Roots natural pantry!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: isDesktop ? 14 : 12.5,
                          color: AppColors.textMuted,
                          height: 1.4,
                        ),
                      ),
                    ),
                    SizedBox(height: isDesktop ? 24 : 18),
                    SizedBox(
                      width: isDesktop ? 320 : double.infinity,
                      child: SaladovaPrimaryButton(
                        label: 'Start Exploring Menu',
                        fullWidth: true,
                        onPressed: widget.onExploreMenu,
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              if (widget.embedInScrollPage)
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(
                    horizontal: isDesktop ? 28 : 20,
                    vertical: isDesktop ? 16 : 10,
                  ),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => Divider(
                    height: isDesktop ? 24 : 18,
                    color: const Color(0xFFF0ECF6),
                  ),
                  itemBuilder: (_, index) => _buildCartProductRow(
                    store: store,
                    index: index,
                    item: items[index],
                    isDesktop: isDesktop,
                  ),
                )
              else
                Flexible(
                  fit: FlexFit.loose,
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.symmetric(
                      horizontal: isDesktop ? 28 : 20,
                      vertical: isDesktop ? 16 : 10,
                    ),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => Divider(
                      height: isDesktop ? 24 : 18,
                      color: const Color(0xFFF0ECF6),
                    ),
                    itemBuilder: (_, index) => _buildCartProductRow(
                      store: store,
                      index: index,
                      item: items[index],
                      isDesktop: isDesktop,
                    ),
                  ),
                ),

              // 3. Bottom Summary, Coupon Input & Full-Width Proceed CTA matching CartSheet
              Container(
                padding: EdgeInsets.fromLTRB(
                  isDesktop ? 28 : 20,
                  isDesktop ? 16 : 12,
                  isDesktop ? 28 : 20,
                  (isDesktop ? 22 : 16) + bottomSafe,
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
                            height: isDesktop ? 48 : 42,
                            child: TextField(
                              controller: _promoController,
                              textCapitalization: TextCapitalization.characters,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: isDesktop ? 14 : 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.darkCharcoal,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Enter coupon (Try: FRESHBOLD)',
                                hintStyle: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: isDesktop ? 13 : 12,
                                  color: AppColors.textMuted,
                                ),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: isDesktop ? 14 : 12,
                                  vertical: isDesktop ? 12 : 10,
                                ),
                                isDense: true,
                                filled: true,
                                fillColor: const Color(0xFFFAF8FC),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                      isDesktop ? 12 : 10),
                                  borderSide: const BorderSide(
                                    color: AppColors.borderSubtle,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                      isDesktop ? 12 : 10),
                                  borderSide: const BorderSide(
                                    color: AppColors.brandPurple,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: isDesktop ? 10 : 8),
                        SizedBox(
                          height: isDesktop ? 48 : 42,
                          child: ElevatedButton(
                            onPressed: _isApplyingPromo
                                ? null
                                : () => _handleCouponAction(store),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.brandPurple,
                              foregroundColor: AppColors.pureWhite,
                              elevation: 0,
                              padding: EdgeInsets.symmetric(
                                horizontal: isDesktop ? 22 : 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(isDesktop ? 12 : 10),
                              ),
                            ),
                            child: Text(
                              _isApplyingPromo
                                  ? '...'
                                  : (store.isPromoApplied ? 'Applied' : 'Apply'),
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: isDesktop ? 13.5 : 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_promoFeedback != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _promoFeedback!,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _promoSuccess
                              ? const Color(0xFF0F8A43)
                              : AppColors.coralDark,
                        ),
                      ),
                    ],
                    SizedBox(height: isDesktop ? 16 : 12),

                    _priceRow(
                      'Subtotal',
                      '₹${subtotal.toStringAsFixed(2)}',
                      isDesktop: isDesktop,
                    ),
                    if (store.isPromoApplied)
                      _priceRow(
                        'Promo Discount',
                        '-₹${discount.toStringAsFixed(2)}',
                        isHighlight: true,
                        isDesktop: isDesktop,
                      ),
                    _priceRow(
                      'Delivery Charges',
                      deliveryFee == 0
                          ? 'FREE'
                          : '₹${deliveryFee.toStringAsFixed(2)}',
                      isHighlight: deliveryFee == 0,
                      isDesktop: isDesktop,
                    ),
                    _priceRow(
                      'GST (5%)',
                      '₹${gst.toStringAsFixed(2)}',
                      isDesktop: isDesktop,
                    ),
                    Divider(
                      height: isDesktop ? 20 : 16,
                      color: const Color(0xFFECE7F4),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total Payable',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: isDesktop ? 17 : 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                        Text(
                          '₹${grandTotal.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: isDesktop ? 21 : 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.brandPurple,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: isDesktop ? 18 : 14),

                    // Full-Width Proceed to Checkout CTA matching CartSheet verbatim
                    SizedBox(
                      height: isDesktop ? 52 : 48,
                      child: SaladovaPrimaryButton(
                        label:
                            'Proceed to Checkout • ₹${grandTotal.toStringAsFixed(0)} →',
                        fullWidth: true,
                        onPressed: widget.onProceedToCheckout,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildCartProductRow({
    required WebsiteAppStore store,
    required int index,
    required CartItem item,
    required bool isDesktop,
  }) {
    final packText = (item.subtitle ?? '').trim();
    final thumbSize = isDesktop ? 72.0 : 56.0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Thumbnail matching SALADOVA card radius & subtle border (scaled for desktop)
        Container(
          width: thumbSize,
          height: thumbSize,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(isDesktop ? 14 : 11),
            border: Border.all(color: const Color(0xFFECE7F4)),
            color: const Color(0xFFFAF8FC),
          ),
          clipBehavior: Clip.antiAlias,
          child: SaladovaImage.asset(
            item.image,
            fit: BoxFit.cover,
          ),
        ),
        SizedBox(width: isDesktop ? 16 : 12),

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
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: isDesktop ? 15.5 : 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkCharcoal,
                  height: 1.25,
                ),
              ),
              if (packText.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  packText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: isDesktop ? 12.5 : 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted,
                    height: 1.25,
                  ),
                ),
              ],
              const SizedBox(height: 5),
              Row(
                children: [
                  Text(
                    '₹${item.price.toStringAsFixed(0)}',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: isDesktop ? 14.5 : 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                  if (item.quantity > 1) ...[
                    const SizedBox(width: 6),
                    Text(
                      '• ₹${item.total.toStringAsFixed(0)} total',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: isDesktop ? 12.5 : 11,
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
        SizedBox(width: isDesktop ? 14 : 10),

        // Branded SALADOVA Quantity Stepper Control (same minus/trash & plus icons)
        Container(
          height: isDesktop ? 40 : 34,
          decoration: BoxDecoration(
            color: const Color(0xFFF8F5FC),
            borderRadius: BorderRadius.circular(isDesktop ? 11 : 10),
            border: Border.all(color: AppColors.selectedBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => store.decrementCartItem(index),
                borderRadius: BorderRadius.horizontal(
                  left: Radius.circular(isDesktop ? 10 : 9),
                ),
                child: SizedBox(
                  width: isDesktop ? 36 : 32,
                  height: isDesktop ? 40 : 34,
                  child: Icon(
                    item.quantity == 1
                        ? Icons.delete_outline_rounded
                        : Icons.remove_rounded,
                    size: isDesktop ? 18 : 16,
                    color: item.quantity == 1
                        ? AppColors.coral
                        : AppColors.brandPurple,
                  ),
                ),
              ),
              Container(
                constraints: BoxConstraints(minWidth: isDesktop ? 28 : 24),
                alignment: Alignment.center,
                child: Text(
                  '${item.quantity}',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: isDesktop ? 14.5 : 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkCharcoal,
                  ),
                ),
              ),
              InkWell(
                onTap: () => store.incrementCartItem(index),
                borderRadius: BorderRadius.horizontal(
                  right: Radius.circular(isDesktop ? 10 : 9),
                ),
                child: SizedBox(
                  width: isDesktop ? 36 : 32,
                  height: isDesktop ? 40 : 34,
                  child: Icon(
                    Icons.add_rounded,
                    size: isDesktop ? 18 : 16,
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

  Widget _priceRow(
    String label,
    String value, {
    bool isHighlight = false,
    required bool isDesktop,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: isDesktop ? 7 : 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: isDesktop ? 14 : 12.5,
              fontWeight: FontWeight.w500,
              color: AppColors.textMuted,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: isDesktop ? 14.5 : 13,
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
}
