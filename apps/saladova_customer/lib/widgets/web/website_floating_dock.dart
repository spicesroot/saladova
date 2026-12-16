import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/cart_item.dart';
import '../../services/website_app_store.dart';
import 'website_cart_drawer.dart';

/// Single-instance persistent Website bottom-center floating dock rendered inside
/// `MaterialApp.builder` on Web (`kIsWeb`).
/// Stacks at bottom center:
/// - TOP: Mobile-App-synced floating Cart capsule (`SaladovaFloatingCartBar` design
///   & `X -> Back + Remove` confirmation interaction, scaled cleanly for desktop).
/// - BOTTOM: Original fully rounded purple `BUILD YOUR OWN SALAD` capsule (`9999px`)
///   with Lime circular icon, white uppercase headline + supporting text, and Lime arrow.
class WebsiteFloatingDock extends StatelessWidget {
  const WebsiteFloatingDock({super.key});

  bool _shouldHideAll(String route, WebsiteAppStore store) {
    if (store.isCartOpen || store.isAccountDrawerOpen) return true;
    return route == '/checkout' || route == '/login';
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return const SizedBox.shrink();

    final store = WebsiteAppStore.instance;
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final bottomSafe = media.padding.bottom;
    final isDesktop = width >= 900;

    return ListenableBuilder(
      listenable: Listenable.merge([store, websiteRouteNotifier]),
      builder: (_, __) {
        final currentRoute = websiteRouteNotifier.value;
        if (_shouldHideAll(currentRoute, store)) {
          return const SizedBox.shrink();
        }

        final showCart = store.cartItems.isNotEmpty && currentRoute != '/cart';
        final showByos = currentRoute == '/' || currentRoute == '/home';

        if (!showCart && !showByos) {
          return const SizedBox.shrink();
        }

        return Positioned(
          left: 16,
          right: 16,
          bottom: bottomSafe + (isDesktop ? 22 : 16),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.22),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: showCart
                      ? _WebsiteFloatingCartBar(
                          key: const ValueKey('web_floating_cart_bar'),
                          cartItems: store.cartItems,
                          isDesktop: isDesktop,
                          onTap: () => showWebsiteCartOverlay(),
                          onRemoveItem: (_) {
                            if (store.cartItems.isNotEmpty) {
                              store.removeCartItemAt(store.cartItems.length - 1);
                            }
                          },
                        )
                      : const SizedBox.shrink(
                          key: ValueKey('web_floating_cart_empty'),
                        ),
                ),
                if (showCart && showByos) SizedBox(height: isDesktop ? 12 : 10),
                if (showByos)
                  _FloatingByosCapsuleButton(
                    width: width,
                    onTap: () => websiteNavigatorKey.currentState
                        ?.pushNamed('/build-your-own-salad'),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Website counterpart of `SaladovaFloatingCartBar` preserving identical Mobile App
/// visual design and `[View Cart + X] <-> [Back + Remove]` interaction, sized for desktop.
class _WebsiteFloatingCartBar extends StatefulWidget {
  final List<CartItem> cartItems;
  final bool isDesktop;
  final VoidCallback onTap;
  final ValueChanged<CartItem> onRemoveItem;

  const _WebsiteFloatingCartBar({
    super.key,
    required this.cartItems,
    required this.isDesktop,
    required this.onTap,
    required this.onRemoveItem,
  });

  @override
  State<_WebsiteFloatingCartBar> createState() =>
      _WebsiteFloatingCartBarState();
}

class _WebsiteFloatingCartBarState extends State<_WebsiteFloatingCartBar> {
  bool _showRemoveAction = false;

  @override
  void didUpdateWidget(_WebsiteFloatingCartBar oldWidget) {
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
    if (widget.cartItems.isEmpty) return const SizedBox.shrink();

    final targetItem = widget.cartItems.last;
    final totalQuantity =
        widget.cartItems.fold<int>(0, (sum, item) => sum + item.quantity);
    final totalAmount =
        widget.cartItems.fold<double>(0.0, (sum, item) => sum + item.total);
    final itemLabel = totalQuantity == 1 ? '1 item' : '$totalQuantity items';
    final summaryTitle = widget.cartItems.length == 1
        ? targetItem.name
        : '${targetItem.name} + ${widget.cartItems.length - 1} more';
    final isDesktop = widget.isDesktop;

    return Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isDesktop ? 460 : 376,
          minHeight: isDesktop ? 68 : 62,
        ),
        child: Container(
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 14 : 10,
            isDesktop ? 11 : 10,
            isDesktop ? 14 : 10,
            isDesktop ? 11 : 10,
          ),
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: const Color(0xFFEBE7F2), width: 1.0),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF272139).withValues(alpha: 0.13),
                blurRadius: 24,
                offset: const Offset(0, 7),
              ),
              BoxShadow(
                color: AppColors.brandPurple.withValues(alpha: 0.05),
                blurRadius: 10,
                spreadRadius: -2,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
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
                          width: isDesktop ? 44 : 38,
                          height: isDesktop ? 44 : 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFEBE7F2),
                              width: 1.0,
                            ),
                          ),
                          child: ClipOval(
                            child: SaladovaImage.asset(
                              targetItem.image,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        SizedBox(width: isDesktop ? 12 : 8),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                summaryTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: isDesktop ? 14 : 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF272139),
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      itemLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: isDesktop ? 12.5 : 11,
                                        fontWeight: FontWeight.w500,
                                        color: const Color(0xFF756F86),
                                        height: 1.2,
                                      ),
                                    ),
                                  ),
                                  const Text(
                                    ' • ',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFFBFB9CC),
                                    ),
                                  ),
                                  Text(
                                    '₹${totalAmount.toStringAsFixed(0)}',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: isDesktop ? 13.5 : 12,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF272139),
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
              ),
              SizedBox(width: isDesktop ? 10 : 8),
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
                      ? _buildRemoveConfirmControls(targetItem, isDesktop)
                      : _buildDefaultControls(isDesktop),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDefaultControls(bool isDesktop) {
    return Row(
      key: const ValueKey('web_default_cart_controls'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: AppColors.coral,
          borderRadius: BorderRadius.circular(24),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(24),
            hoverColor: AppColors.coralDark.withValues(alpha: 0.25),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 16 : 12,
                vertical: isDesktop ? 11 : 10,
              ),
              child: Text(
                'View Cart',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: isDesktop ? 13 : 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.1,
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: isDesktop ? 8 : 6),
        Material(
          color: const Color(0xFFF4F2F8),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => _showRemoveAction = true),
            customBorder: const CircleBorder(),
            hoverColor: const Color(0xFFE7E2F2),
            child: SizedBox(
              width: isDesktop ? 34 : 30,
              height: isDesktop ? 34 : 30,
              child: const Icon(
                Icons.close_rounded,
                size: 16,
                color: Color(0xFF6C667E),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRemoveConfirmControls(CartItem targetItem, bool isDesktop) {
    return Row(
      key: const ValueKey('web_remove_confirm_controls'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: const Color(0xFFF4F2F8),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => _showRemoveAction = false),
            customBorder: const CircleBorder(),
            hoverColor: const Color(0xFFE7E2F2),
            child: SizedBox(
              width: isDesktop ? 34 : 30,
              height: isDesktop ? 34 : 30,
              child: const Icon(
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
          borderRadius: BorderRadius.circular(24),
          child: InkWell(
            onTap: () {
              setState(() => _showRemoveAction = false);
              widget.onRemoveItem(targetItem);
            },
            borderRadius: BorderRadius.circular(24),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 14 : 12,
                vertical: isDesktop ? 11 : 10,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.delete_outline_rounded,
                    size: 15,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Remove',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: isDesktop ? 13 : 12,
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

class _FloatingByosCapsuleButton extends StatefulWidget {
  final double width;
  final VoidCallback onTap;

  const _FloatingByosCapsuleButton({
    required this.width,
    required this.onTap,
  });

  @override
  State<_FloatingByosCapsuleButton> createState() =>
      _FloatingByosCapsuleButtonState();
}

class _FloatingByosCapsuleButtonState extends State<_FloatingByosCapsuleButton>
    with SingleTickerProviderStateMixin {
  bool _hovered = false;
  bool _pressed = false;
  late final AnimationController _edgeController;

  @override
  void initState() {
    super.initState();
    _edgeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    if (disableMotion) {
      if (_edgeController.isAnimating) _edgeController.stop();
    } else if (!_edgeController.isAnimating) {
      _edgeController.repeat();
    }
  }

  @override
  void dispose() {
    _edgeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final scale =
        disableMotion ? 1.0 : (_pressed ? 0.97 : (_hovered ? 1.03 : 1.0));
    final w = widget.width;
    final isDesktop = w >= 900;
    final isCompact = w < 600;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: Material(
            color: Colors.transparent,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: EdgeInsets.fromLTRB(
                    isDesktop ? 6 : (isCompact ? 5 : 6),
                    isDesktop ? 6 : (isCompact ? 5 : 6),
                    isDesktop ? 30 : (isCompact ? 20 : 24),
                    isDesktop ? 6 : (isCompact ? 5 : 6),
                  ),
                  decoration: BoxDecoration(
                    color: _hovered
                        ? const Color(0xFF420060)
                        : AppColors.brandPurple,
                    borderRadius: BorderRadius.circular(9999),
                    border: Border.all(
                      color: AppColors.electricLime
                          .withValues(alpha: _hovered ? 0.95 : 0.72),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.brandPurple
                            .withValues(alpha: _hovered ? 0.36 : 0.26),
                        blurRadius: _hovered ? 24 : 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: isDesktop ? 58 : (isCompact ? 42 : 50),
                        height: isDesktop ? 58 : (isCompact ? 42 : 50),
                        decoration: const BoxDecoration(
                          color: AppColors.electricLime,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.spa_rounded,
                          size: isDesktop ? 28 : (isCompact ? 21 : 24),
                          color: const Color(0xFF270A35),
                        ),
                      ),
                      SizedBox(width: isDesktop ? 18 : (isCompact ? 12 : 14)),
                      Flexible(
                        child: Text(
                          'BUILD YOUR OWN SALAD',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize:
                                isDesktop ? 18.5 : (isCompact ? 15 : 16.5),
                            fontWeight: FontWeight.w800,
                            letterSpacing: isDesktop ? 1.0 : 0.85,
                            color: AppColors.pureWhite,
                            height: 1.2,
                          ),
                        ),
                      ),
                      SizedBox(width: isDesktop ? 16 : (isCompact ? 10 : 14)),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: isDesktop ? 23 : (isCompact ? 19 : 21),
                        color: AppColors.electricLime,
                      ),
                    ],
                  ),
                ),
                if (!disableMotion)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: AnimatedBuilder(
                          animation: _edgeController,
                          builder: (_, __) => CustomPaint(
                            painter: _CapsuleEdgeLightPainter(
                              progress: _edgeController.value,
                              hovered: _hovered,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CapsuleEdgeLightPainter extends CustomPainter {
  final double progress;
  final bool hovered;

  const _CapsuleEdgeLightPainter({
    required this.progress,
    required this.hovered,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    const strokeInset = 0.75;
    final rect = Rect.fromLTWH(
      strokeInset,
      strokeInset,
      size.width - strokeInset * 2,
      size.height - strokeInset * 2,
    );
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.height / 2),
    );

    final angle = progress * math.pi * 2;
    final violetTrail =
        const Color(0xFFD27BFF).withValues(alpha: hovered ? 0.82 : 0.62);
    final limeBeam =
        AppColors.electricLime.withValues(alpha: hovered ? 0.98 : 0.88);
    final peakGlow =
        const Color(0xFFF3FFB8).withValues(alpha: hovered ? 1.0 : 0.94);

    final sweep = SweepGradient(
      center: Alignment.center,
      startAngle: 0,
      endAngle: math.pi * 2,
      transform: GradientRotation(angle),
      colors: [
        Colors.transparent,
        Colors.transparent,
        violetTrail,
        limeBeam,
        peakGlow,
        violetTrail,
        Colors.transparent,
      ],
      stops: const [
        0.00,
        0.60,
        0.74,
        0.87,
        0.94,
        0.98,
        1.00,
      ],
    );

    final shader = sweep.createShader(Offset.zero & size);

    // Subtle soft glow tracking the moving edge light
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = hovered ? 6.0 : 4.5
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, hovered ? 5.5 : 4.0)
      ..shader = shader;
    canvas.drawRRect(rrect, glowPaint);

    // Sharp integrated travelling light along the existing capsule border
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = hovered ? 2.1 : 1.8
      ..shader = shader;
    canvas.drawRRect(rrect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _CapsuleEdgeLightPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.hovered != hovered;
}
