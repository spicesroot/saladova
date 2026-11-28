import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../services/customer_session_service.dart';
import '../../services/website_app_store.dart';
import 'website_cart_drawer.dart';
import 'website_global_footer.dart';
import 'website_header.dart';

/// Opens the Website Right-Side Account Drawer when an authenticated customer
/// clicks Account in the header.
/// Supports smooth right slide-in/out animation, dimmed backdrop click-to-close,
/// Escape key closing, background scroll blocking, and dedicated route navigation.
Future<void> showWebsiteAccountDrawer(BuildContext rootContext) async {
  final store = WebsiteAppStore.instance;
  if (!store.isAuthenticated) {
    Navigator.of(rootContext).pushNamed('/login');
    return;
  }

  store.setAccountDrawerOpen(true);
  try {
    await showGeneralDialog<void>(
      context: rootContext,
      barrierDismissible: true,
      barrierLabel: 'Close account drawer',
      barrierColor: Colors.black.withValues(alpha: 0.42),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (dialogCtx, _, __) {
        return _WebsiteAccountDrawerHost(
          rootContext: rootContext,
          onClose: () => Navigator.of(dialogCtx).pop(),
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
            begin: const Offset(1.0, 0.0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    );
  } finally {
    store.setAccountDrawerOpen(false);
  }
}

class _WebsiteAccountDrawerHost extends StatelessWidget {
  final BuildContext rootContext;
  final VoidCallback onClose;

  const _WebsiteAccountDrawerHost({
    required this.rootContext,
    required this.onClose,
  });

  String _initialsFor(CustomerProfile? profile) {
    final name = (profile?.fullName ?? '').trim();
    if (name.isNotEmpty) {
      final parts = name.split(RegExp(r'\s+'));
      if (parts.length >= 2 && parts[1].isNotEmpty) {
        return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
      }
      return name.substring(0, 1).toUpperCase();
    }
    return 'S';
  }

  void _navigateToRoute(String route) {
    onClose();
    Navigator.of(rootContext).pushNamed(route);
  }

  Future<void> _handleLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.pureWhite,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Log Out?',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.darkCharcoal,
          ),
        ),
        content: const Text(
          'Are you sure you want to log out of your SALADOVA account?',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13.5,
            color: AppColors.textMuted,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(
              'Cancel',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: AppColors.pureWhite,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Logout',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await CustomerSessionManager.instance.logout();
    onClose();
    if (rootContext.mounted) {
      Navigator.of(rootContext).pushNamedAndRemoveUntil('/', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = CustomerSessionManager.instance;
    final store = WebsiteAppStore.instance;
    final width = MediaQuery.sizeOf(context).width;
    final drawerWidth = width < 460 ? width * 0.90 : 390.0;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): onClose,
      },
      child: Focus(
        autofocus: true,
        child: Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: AppColors.pureWhite,
            elevation: 24,
            shadowColor: Colors.black.withValues(alpha: 0.25),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(24),
              bottomLeft: Radius.circular(24),
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: drawerWidth,
              height: double.infinity,
              child: ListenableBuilder(
                listenable: Listenable.merge([session, store]),
                builder: (ctx, _) {
                  final profile = session.profile;
                  final name = profile?.displayName ?? 'SALADOVA Member';
                  final phone = (profile?.phone ?? '').trim();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Drawer Top Bar + Profile Card
                      Container(
                        padding: const EdgeInsets.fromLTRB(24, 22, 18, 22),
                        decoration: const BoxDecoration(
                          color: Color(0xFFFAF7FD),
                          border: Border(
                            bottom: BorderSide(color: AppColors.borderSubtle),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'MY ACCOUNT',
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.6,
                                    color: AppColors.brandPurple,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Close',
                                  onPressed: onClose,
                                  icon: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppColors.pureWhite,
                                      border: Border.all(
                                          color: AppColors.borderSubtle),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: AppColors.darkCharcoal,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            InkWell(
                              onTap: () => _navigateToRoute('/account'),
                              borderRadius: BorderRadius.circular(16),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 54,
                                      height: 54,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: AppColors.brandPurple,
                                        border: Border.all(
                                          color: AppColors.selectedBorder,
                                          width: 2,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        _initialsFor(profile),
                                        style: const TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.pureWhite,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontFamily: 'Poppins',
                                              fontSize: 17,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.darkCharcoal,
                                            ),
                                          ),
                                          if (phone.isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              phone,
                                              style: const TextStyle(
                                                fontFamily: 'Poppins',
                                                fontSize: 13,
                                                color: AppColors.textMuted,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      color: AppColors.textMuted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // 2. Navigation Links -> Dedicated Website Pages
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 16,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _DrawerMenuItem(
                                icon: Icons.person_outline_rounded,
                                label: 'Profile / My Account',
                                onTap: () => _navigateToRoute('/account/profile'),
                              ),
                              _DrawerMenuItem(
                                icon: Icons.autorenew_rounded,
                                label: 'My Subscriptions',
                                badgeText: store.activeSubscriptions.isNotEmpty
                                    ? '${store.activeSubscriptions.length}'
                                    : null,
                                onTap: () => _navigateToRoute('/account/subscriptions'),
                              ),
                              _DrawerMenuItem(
                                icon: Icons.receipt_long_outlined,
                                label: 'Order History',
                                onTap: () => _navigateToRoute('/account/orders'),
                              ),
                              _DrawerMenuItem(
                                icon: Icons.location_on_outlined,
                                label: 'Address Book',
                                onTap: () => _navigateToRoute('/account/addresses'),
                              ),
                              _DrawerMenuItem(
                                icon: Icons.favorite_border_rounded,
                                label: 'Saved Products',
                                badgeText: store.savedProductIds.isNotEmpty
                                    ? '${store.savedProductIds.length}'
                                    : null,
                                onTap: () =>
                                    _navigateToRoute('/account/saved-products'),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 10,
                                ),
                                child: Divider(
                                  height: 1,
                                  color: AppColors.borderSubtle,
                                ),
                              ),
                              _DrawerMenuItem(
                                icon: Icons.description_outlined,
                                label: 'Terms and Conditions',
                                onTap: () => _navigateToRoute('/terms'),
                              ),
                              _DrawerMenuItem(
                                icon: Icons.support_agent_outlined,
                                label: 'Contact Us',
                                onTap: () => _navigateToRoute('/contact'),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // 3. Logout Action at Footer
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
                        decoration: const BoxDecoration(
                          border: Border(
                            top: BorderSide(color: AppColors.borderSubtle),
                          ),
                        ),
                        child: OutlinedButton.icon(
                          onPressed: () => _handleLogout(context),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.coralDark,
                            side: BorderSide(
                              color: AppColors.coral.withValues(alpha: 0.45),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.logout_rounded, size: 18),
                          label: const Text(
                            'Logout',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DrawerMenuItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? badgeText;
  final VoidCallback onTap;

  const _DrawerMenuItem({
    required this.icon,
    required this.label,
    this.badgeText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        hoverColor: const Color(0xFFF6F2FC),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.lavenderLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: AppColors.brandPurple),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkCharcoal,
                  ),
                ),
              ),
              if (badgeText != null) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.lavenderLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    badgeText!,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandPurple,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared Website page shell for all secondary Website pages (`/salads`, `/products/:slug`,
/// `/cart`, `/checkout`, `/login`, `/account/...`, `/subscriptions`, `/build-your-own-salad`,
/// `/terms`, `/privacy`, `/contact`, `/orders/:id`).
/// Does NOT alter the approved Homepage (`/`).
class WebsitePageShell extends StatelessWidget {
  final Widget child;
  final List<WebsiteBreadcrumbItem> breadcrumbs;
  final bool includeFooter;
  final bool scrollContent;

  const WebsitePageShell({
    super.key,
    required this.child,
    this.breadcrumbs = const [],
    this.includeFooter = true,
    this.scrollContent = true,
  });

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;

    return Scaffold(
      backgroundColor: AppColors.pureWhite,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([store, store.sessionManager]),
          builder: (ctx, _) {
            return Column(
              children: [
                WebsiteHeader(
                  selectedDeliveryAddress: store.selectedDeliveryAddress,
                  cartItemCount: store.totalCartCount,
                  isAuthenticated: store.isAuthenticated,
                  supportPhone: store.supportPhone,
                  onLogoTap: () => Navigator.of(ctx)
                      .pushNamedAndRemoveUntil('/', (route) => false),
                  onSupportTap: () => Navigator.of(ctx).pushNamed('/contact'),
                  onLocationTap: () =>
                      WebsiteAppStore.showLocationDialog(ctx),
                  onCartTap: () => showWebsiteCartOverlay(ctx),
                  onAccountTap: () => showWebsiteAccountDrawer(ctx),
                ),
                if (breadcrumbs.isNotEmpty)
                  _WebsiteBreadcrumbStrip(breadcrumbs: breadcrumbs),
                Expanded(
                  child: scrollContent
                      ? SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              child,
                              if (includeFooter) const WebsiteGlobalFooter(),
                            ],
                          ),
                        )
                      : child,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class WebsiteBreadcrumbItem {
  final String label;
  final String? route;

  const WebsiteBreadcrumbItem({required this.label, this.route});
}

class _WebsiteBreadcrumbStrip extends StatelessWidget {
  final List<WebsiteBreadcrumbItem> breadcrumbs;

  const _WebsiteBreadcrumbStrip({required this.breadcrumbs});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPad = width >= 1024 ? 64.0 : (width >= 640 ? 32.0 : 16.0);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: horizontalPad, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xFFFAF9FC),
        border: Border(
          bottom: BorderSide(color: AppColors.borderSubtle, width: 1.0),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              InkWell(
                onTap: () => Navigator.of(context)
                    .pushNamedAndRemoveUntil('/', (r) => false),
                child: const Text(
                  'Home',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              for (var i = 0; i < breadcrumbs.length; i++) ...[
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: AppColors.textMuted,
                ),
                if (breadcrumbs[i].route != null &&
                    i < breadcrumbs.length - 1)
                  InkWell(
                    onTap: () => Navigator.of(context)
                        .pushNamed(breadcrumbs[i].route!),
                    child: Text(
                      breadcrumbs[i].label,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textMuted,
                      ),
                    ),
                  )
                else
                  Text(
                    breadcrumbs[i].label,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandPurple,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
