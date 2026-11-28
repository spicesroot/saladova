import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

/// Minimal, premium Website-only header displaying:
/// 1. SALADOVA Logo (left)
/// 2. Support Contact (when configured via public settings)
/// 3. Location Selector
/// 4. Cart
/// 5. Account
class WebsiteHeader extends StatelessWidget implements PreferredSizeWidget {
  final Map<String, dynamic>? selectedDeliveryAddress;
  final int cartItemCount;
  final bool isAuthenticated;
  final String? supportPhone;
  final VoidCallback onLogoTap;
  final VoidCallback? onSupportTap;
  final VoidCallback onLocationTap;
  final VoidCallback onCartTap;
  final VoidCallback onAccountTap;

  const WebsiteHeader({
    super.key,
    required this.selectedDeliveryAddress,
    required this.cartItemCount,
    required this.isAuthenticated,
    this.supportPhone,
    required this.onLogoTap,
    this.onSupportTap,
    required this.onLocationTap,
    required this.onCartTap,
    required this.onAccountTap,
  });

  @override
  Size get preferredSize => const Size.fromHeight(72);

  String _resolveAreaLabel() {
    final addr = selectedDeliveryAddress;
    final area = addr?['area']?.toString().trim();
    if (area != null && area.isNotEmpty) return area;
    final title = addr?['title']?.toString().trim();
    if (title != null && title.isNotEmpty) {
      return title.split(',').first.trim();
    }
    return 'Horamavu';
  }

  String _formatSupportPhone(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('+91') && trimmed.length == 13 && !trimmed.contains(' ')) {
      return '+91 ${trimmed.substring(3)}';
    }
    return trimmed;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isCompact = width < 640;
    final isTablet = width >= 640 && width < 1024;
    final horizontalPadding = isCompact ? 16.0 : (isTablet ? 28.0 : 48.0);
    final areaLabel = _resolveAreaLabel();

    return Material(
      color: AppColors.pureWhite,
      child: Container(
        height: preferredSize.height,
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        decoration: const BoxDecoration(
          color: AppColors.pureWhite,
          border: Border(
            bottom: BorderSide(color: AppColors.borderSubtle, width: 1),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 1. SALADOVA Brand Logo
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: onLogoTap,
                behavior: HitTestBehavior.opaque,
                child: Semantics(
                  button: true,
                  label: 'SALADOVA Home',
                  child: Image.asset(
                    'assets/images/logo/saladova_logo.png',
                    width: isCompact ? 106 : 129,
                    height: isCompact ? 36 : 44,
                    fit: BoxFit.contain,
                    alignment: Alignment.centerLeft,
                    errorBuilder: (_, __, ___) => const Text(
                      'SALADOVA',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.8,
                        fontSize: 18,
                        color: AppColors.brandPurple,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(width: 12),

            // Right utility cluster: Support Contact, Location Selector, Cart, Account
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (supportPhone != null && supportPhone!.trim().isNotEmpty) ...[
                    Builder(
                      builder: (context) {
                        final formattedPhone = _formatSupportPhone(supportPhone!);
                        return Tooltip(
                          message: 'Call $formattedPhone',
                          child: InkWell(
                            onTap: onSupportTap,
                            borderRadius: BorderRadius.circular(24),
                            child: width >= 780
                                ? Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.pureWhite,
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(
                                        color: AppColors.borderSubtle,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.phone,
                                          size: 17,
                                          color: AppColors.brandPurple,
                                        ),
                                        const SizedBox(width: 7),
                                        Text(
                                          formattedPhone,
                                          style: const TextStyle(
                                            fontFamily: 'Poppins',
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.darkCharcoal,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppColors.pureWhite,
                                      border: Border.all(
                                        color: AppColors.borderSubtle,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.phone,
                                      size: 18,
                                      color: AppColors.brandPurple,
                                    ),
                                  ),
                          ),
                        );
                      },
                    ),
                    SizedBox(width: isCompact ? 8 : 10),
                  ],

                  // Location Selector
                  Flexible(
                    child: InkWell(
                      onTap: onLocationTap,
                      borderRadius: BorderRadius.circular(24),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: isCompact ? 10 : 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.pureWhite,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              size: 16,
                              color: AppColors.brandPurple,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: isCompact ? 96 : 160,
                                ),
                                child: Text(
                                  areaLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: isCompact ? 12 : 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.darkCharcoal,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 16,
                              color: AppColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  SizedBox(width: isCompact ? 8 : 10),

                  // 3. Cart Icon with live item count badge
                  Tooltip(
                    message: 'Cart',
                    child: InkWell(
                      onTap: onCartTap,
                      borderRadius: BorderRadius.circular(22),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.pureWhite,
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            const Icon(
                              Icons.shopping_bag_outlined,
                              size: 19,
                              color: AppColors.darkCharcoal,
                            ),
                            if (cartItemCount > 0)
                              Positioned(
                                top: -4,
                                right: -4,
                                child: Container(
                                  constraints: const BoxConstraints(
                                    minWidth: 18,
                                    minHeight: 18,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  decoration: const BoxDecoration(
                                    color: AppColors.coral,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    cartItemCount > 99
                                        ? '99+'
                                        : cartItemCount.toString(),
                                    style: const TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.pureWhite,
                                      height: 1.0,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  SizedBox(width: isCompact ? 8 : 10),

                  // 4. Account Icon
                  Tooltip(
                    message: 'Account',
                    child: InkWell(
                      onTap: onAccountTap,
                      borderRadius: BorderRadius.circular(22),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isAuthenticated
                              ? AppColors.brandPurple.withValues(alpha: 0.08)
                              : AppColors.pureWhite,
                          border: Border.all(
                            color: isAuthenticated
                                ? AppColors.brandPurple.withValues(alpha: 0.35)
                                : AppColors.borderSubtle,
                          ),
                        ),
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            Icon(
                              isAuthenticated
                                  ? Icons.person_rounded
                                  : Icons.person_outline_rounded,
                              size: 20,
                              color: isAuthenticated
                                  ? AppColors.brandPurple
                                  : AppColors.darkCharcoal,
                            ),
                            if (isAuthenticated)
                              Positioned(
                                top: 2,
                                right: 2,
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: AppColors.limeDark,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.pureWhite,
                                      width: 1.2,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
