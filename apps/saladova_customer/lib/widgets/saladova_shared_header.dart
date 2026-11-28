import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

/// Shared mobile top header used consistently across Home, Order, and Natural Products listing.
///
/// Layout (single compact row):
/// - Left: SALADOVA logo
/// - Right: ▼ Horamavu / Bengaluru, Karnataka (right-aligned) + 📍 pin icon at far right
class SaladovaSharedMobileTopBar extends StatelessWidget implements PreferredSizeWidget {
  final Map<String, dynamic>? selectedDeliveryAddress;
  final VoidCallback onLocationTap;

  const SaladovaSharedMobileTopBar({
    super.key,
    required this.selectedDeliveryAddress,
    required this.onLocationTap,
  });

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    final addr = selectedDeliveryAddress;
    final primaryName = addr?['area'] ??
        (addr?['title'] != null ? addr!['title'].toString().split(',').first.trim() : 'Horamavu');
    final secondaryDetails = addr != null
        ? '${addr['city'] ?? 'Bengaluru'}, ${addr['state'] ?? 'Karnataka'}'
        : 'Bengaluru, Karnataka';

    return SafeArea(
      bottom: false,
      child: Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.pureWhite,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 3),
              spreadRadius: 0,
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // LEFT: SALADOVA Brand Logo
            Image.asset(
              'assets/images/logo/saladova_logo.png',
              height: 36,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Text(
                'SALADOVA',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                  fontSize: 18,
                  color: Color(0xFF272139),
                ),
              ),
            ),

            const SizedBox(width: 12),

            // RIGHT: Dropdown arrow immediately left of right-aligned location text + pin at far right
            Flexible(
              child: InkWell(
                onTap: onLocationTap,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 16,
                                  color: Color(0xFF272139),
                                ),
                                const SizedBox(width: 2),
                                Flexible(
                                  child: Text(
                                    primaryName,
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF272139),
                                      height: 1.2,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 1),
                            Text(
                              secondaryDetails,
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w400,
                                color: AppColors.textMuted,
                                height: 1.2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 7),
                      const _RoundedLocationPinIcon(
                        size: 25,
                        color: Color(0xFF272139),
                        strokeWidth: 1.75,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wider, rounded outline map pin icon with a circular centre.
class _RoundedLocationPinIcon extends StatelessWidget {
  final double size;
  final Color color;
  final double strokeWidth;

  const _RoundedLocationPinIcon({
    this.size = 25.0,
    this.color = const Color(0xFF272139),
    this.strokeWidth = 1.75,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _RoundedLocationPinPainter(
        color: color,
        strokeWidth: strokeWidth,
      ),
    );
  }
}

class _RoundedLocationPinPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _RoundedLocationPinPainter({
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    final pinPath = Path()
      ..moveTo(w * 0.50, h * 0.10)
      ..cubicTo(w * 0.71, h * 0.10, w * 0.84, h * 0.23, w * 0.84, h * 0.41)
      ..cubicTo(w * 0.84, h * 0.57, w * 0.68, h * 0.74, w * 0.57, h * 0.85)
      ..quadraticBezierTo(w * 0.50, h * 0.92, w * 0.43, h * 0.85)
      ..cubicTo(w * 0.32, h * 0.74, w * 0.16, h * 0.57, w * 0.16, h * 0.41)
      ..cubicTo(w * 0.16, h * 0.23, w * 0.29, h * 0.10, w * 0.50, h * 0.10)
      ..close();

    canvas.drawPath(pinPath, paint);
    canvas.drawCircle(Offset(w * 0.50, h * 0.41), w * 0.135, paint);
  }

  @override
  bool shouldRepaint(covariant _RoundedLocationPinPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}
