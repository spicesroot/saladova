import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

class WebsiteStoreBadgeButton extends StatefulWidget {
  final String eyebrow;
  final String storeName;
  final String? tooltip;
  final bool isGooglePlay;
  final bool isEnabled;
  final VoidCallback? onTap;

  const WebsiteStoreBadgeButton({
    super.key,
    required this.eyebrow,
    required this.storeName,
    this.tooltip,
    required this.isGooglePlay,
    this.isEnabled = true,
    required this.onTap,
  });

  @override
  State<WebsiteStoreBadgeButton> createState() =>
      _WebsiteStoreBadgeButtonState();
}

class _WebsiteStoreBadgeButtonState extends State<WebsiteStoreBadgeButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final activeHover = _hovered && widget.isEnabled;
    final bgColor = activeHover ? const Color(0xFF420060) : AppColors.brandPurple;
    final borderColor =
        Colors.white.withValues(alpha: activeHover ? 0.45 : 0.25);

    final badge = AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandPurple
                .withValues(alpha: activeHover ? 0.34 : 0.22),
            blurRadius: activeHover ? 14 : 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 26,
            height: 26,
            child: Center(
              child: widget.isGooglePlay
                  ? SizedBox(
                      width: 22,
                      height: 24,
                      child: CustomPaint(
                        painter: _OfficialGooglePlayIconPainter(),
                      ),
                    )
                  : const Icon(
                      Icons.apple_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
            ),
          ),
          const SizedBox(width: 11),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.eyebrow,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  height: 1.1,
                  letterSpacing: 0.35,
                  color: Colors.white,
                ),
              ),
              Text(
                widget.storeName,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (!widget.isEnabled) {
      if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
        return Tooltip(
          message: '${widget.tooltip} · Store link coming soon',
          child: badge,
        );
      }
      return badge;
    }

    final interactive = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(onTap: widget.onTap, child: badge),
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      return Tooltip(
        message: widget.tooltip!,
        child: interactive,
      );
    }

    return interactive;
  }
}

class _OfficialGooglePlayIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final topLeft = Offset(w * 0.08, h * 0.06);
    final bottomLeft = Offset(w * 0.08, h * 0.94);
    final rightTip = Offset(w * 0.94, h * 0.50);
    final midCross = Offset(w * 0.56, h * 0.50);
    final topRightJoin = Offset(w * 0.72, h * 0.37);
    final bottomRightJoin = Offset(w * 0.72, h * 0.63);

    // Clip to a softly rounded Google Play triangle silhouette.
    final clipPath = Path()
      ..moveTo(w * 0.08, h * 0.14)
      ..quadraticBezierTo(w * 0.08, h * 0.04, w * 0.17, h * 0.09)
      ..lineTo(w * 0.88, h * 0.45)
      ..quadraticBezierTo(w * 0.96, h * 0.50, w * 0.88, h * 0.55)
      ..lineTo(w * 0.17, h * 0.91)
      ..quadraticBezierTo(w * 0.08, h * 0.96, w * 0.08, h * 0.86)
      ..close();

    canvas.save();
    canvas.clipPath(clipPath);

    // Blue left segment
    canvas.drawPath(
      Path()
        ..moveTo(topLeft.dx, topLeft.dy)
        ..lineTo(midCross.dx, midCross.dy)
        ..lineTo(bottomLeft.dx, bottomLeft.dy)
        ..close(),
      Paint()..color = const Color(0xFF4285F4),
    );

    // Green top segment
    canvas.drawPath(
      Path()
        ..moveTo(topLeft.dx, topLeft.dy)
        ..lineTo(topRightJoin.dx, topRightJoin.dy)
        ..lineTo(midCross.dx, midCross.dy)
        ..close(),
      Paint()..color = const Color(0xFF34A853),
    );

    // Yellow right tip
    canvas.drawPath(
      Path()
        ..moveTo(topRightJoin.dx, topRightJoin.dy)
        ..lineTo(rightTip.dx, rightTip.dy)
        ..lineTo(bottomRightJoin.dx, bottomRightJoin.dy)
        ..lineTo(midCross.dx, midCross.dy)
        ..close(),
      Paint()..color = const Color(0xFFFBBC04),
    );

    // Red bottom segment
    canvas.drawPath(
      Path()
        ..moveTo(midCross.dx, midCross.dy)
        ..lineTo(bottomRightJoin.dx, bottomRightJoin.dy)
        ..lineTo(bottomLeft.dx, bottomLeft.dy)
        ..close(),
      Paint()..color = const Color(0xFFEA4335),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
