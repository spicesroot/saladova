import 'package:flutter/material.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/catalog_item.dart';
import '../../services/customer_session_service.dart';
import '../entry/phone_login_screen.dart';
import 'address_book_screen.dart';
import 'contact_us_screen.dart';
import 'edit_profile_screen.dart';
import 'legal_info_screen.dart';
import 'order_history_screen.dart';
import 'saved_products_screen.dart';

/// Polished Account Tab displaying authenticated customer profile, exact
/// 6-item navigation menu, and confirmed Logout flow.
class AccountTabView extends StatelessWidget {
  final CustomerSessionManager sessionManager;
  final bool isDesktop;
  final bool hasFloatingCartBar;
  final int activeSubscriptionCount;
  final int savedCount;
  final String? selectedAddressId;
  final DeliveryConfig deliveryConfig;
  final List<CatalogProduct> catalogProducts;
  final Set<String> savedProductIds;
  final VoidCallback onOpenSubscriptions;
  final VoidCallback onStartShopping;
  final VoidCallback onExploreProducts;
  final Function(CatalogProduct, int) onAddToCart;
  final Future<void> Function(CatalogProduct product, bool nextSaved)
      onSavedChanged;
  final ValueChanged<List<Map<String, dynamic>>> onAddressesSynced;
  final ValueChanged<Map<String, dynamic>> onSelectActiveAddress;

  const AccountTabView({
    super.key,
    required this.sessionManager,
    required this.isDesktop,
    required this.hasFloatingCartBar,
    required this.activeSubscriptionCount,
    required this.savedCount,
    required this.selectedAddressId,
    required this.deliveryConfig,
    required this.catalogProducts,
    required this.savedProductIds,
    required this.onOpenSubscriptions,
    required this.onStartShopping,
    required this.onExploreProducts,
    required this.onAddToCart,
    required this.onSavedChanged,
    required this.onAddressesSynced,
    required this.onSelectActiveAddress,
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

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.pureWhite,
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
            onPressed: () => Navigator.pop(ctx, false),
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
            onPressed: () => Navigator.pop(ctx, true),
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

    if (confirmed != true || !context.mounted) return;
    await sessionManager.logout();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => const PhoneLoginScreen(),
      ),
      (route) => false,
    );
  }

  void _requireAuthAndPush(BuildContext context, Widget destination) {
    if (!sessionManager.hasAuthenticatedSession) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const PhoneLoginScreen(),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => destination),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: sessionManager,
      builder: (context, _) {
        final safeBottom = MediaQuery.of(context).padding.bottom;
        final bottomPad = isDesktop
            ? 48.0
            : safeBottom + (hasFloatingCartBar ? 176.0 : 108.0);
        final isAuthenticated = sessionManager.hasAuthenticatedSession;
        final profile = sessionManager.profile;

        return RefreshIndicator(
          onRefresh: () async {
            if (isAuthenticated) {
              await sessionManager.refreshProfile();
            }
          },
          color: AppColors.brandPurple,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              isDesktop ? 40 : 16,
              20,
              isDesktop ? 40 : 16,
              bottomPad,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Account',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.darkCharcoal,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 16),

                    _buildProfileHeader(context, isAuthenticated, profile),
                    const SizedBox(height: 22),

                    // Exact 6-item Account Menu
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.borderSubtle),
                        boxShadow: AppShadows.sm,
                      ),
                      child: Column(
                        children: [
                          _buildMenuRow(
                            icon: Icons.calendar_month_outlined,
                            label: 'Subscription',
                            badgeText: activeSubscriptionCount > 0
                                ? '$activeSubscriptionCount'
                                : null,
                            onTap: onOpenSubscriptions,
                          ),
                          _divider(),
                          _buildMenuRow(
                            icon: Icons.receipt_long_outlined,
                            label: 'Order History',
                            onTap: () => _requireAuthAndPush(
                              context,
                              OrderHistoryScreen(
                                apiClient: sessionManager.apiClient,
                                onStartShopping: onStartShopping,
                              ),
                            ),
                          ),
                          _divider(),
                          _buildMenuRow(
                            icon: Icons.location_on_outlined,
                            label: 'Address Book',
                            onTap: () => _requireAuthAndPush(
                              context,
                              AddressBookScreen(
                                sessionManager: sessionManager,
                                deliveryConfig: deliveryConfig,
                                selectedAddressId: selectedAddressId,
                                onAddressesSynced: onAddressesSynced,
                                onSelectActiveAddress: onSelectActiveAddress,
                              ),
                            ),
                          ),
                          _divider(),
                          _buildMenuRow(
                            icon: Icons.favorite_border_rounded,
                            label: 'Saved',
                            badgeText: savedCount > 0 ? '$savedCount' : null,
                            onTap: () => _requireAuthAndPush(
                              context,
                              SavedProductsScreen(
                                sessionManager: sessionManager,
                                catalogProducts: catalogProducts,
                                initialSavedIds: savedProductIds,
                                onAddToCart: onAddToCart,
                                onSavedChanged: onSavedChanged,
                                onExploreProducts: onExploreProducts,
                              ),
                            ),
                          ),
                          _divider(),
                          _buildMenuRow(
                            icon: Icons.privacy_tip_outlined,
                            label: 'Privacy Policy',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => LegalInfoScreen(
                                    apiClient: sessionManager.apiClient,
                                    initialSection: 'privacy',
                                  ),
                                ),
                              );
                            },
                          ),
                          _divider(),
                          _buildMenuRow(
                            icon: Icons.description_outlined,
                            label: 'Terms & Conditions',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => LegalInfoScreen(
                                    apiClient: sessionManager.apiClient,
                                    initialSection: 'terms',
                                  ),
                                ),
                              );
                            },
                          ),
                          _divider(),
                          _buildMenuRow(
                            icon: Icons.support_agent_outlined,
                            label: 'Contact Us',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ContactUsScreen(
                                    apiClient: sessionManager.apiClient,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),

                    if (isAuthenticated) ...[
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _confirmLogout(context),
                          icon: const Icon(
                            Icons.logout_rounded,
                            size: 18,
                            color: AppColors.error,
                          ),
                          label: const Text(
                            'Logout',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.error,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            backgroundColor: AppColors.pureWhite,
                            side: BorderSide(
                              color: AppColors.error.withValues(alpha: 0.35),
                              width: 1.2,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildProfileHeader(
    BuildContext context,
    bool isAuthenticated,
    CustomerProfile? profile,
  ) {
    if (!isAuthenticated) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFFAF8FC),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.selectedBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sign In to Your Account',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.darkCharcoal,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Access your orders, saved addresses, subscriptions, and favourite items.',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 14),
            SaladovaPrimaryButton(
              label: 'Sign In via Mobile OTP',
              icon: Icons.phone_iphone_rounded,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PhoneLoginScreen(),
                  ),
                );
              },
            ),
          ],
        ),
      );
    }

    final displayName = (profile?.fullName?.trim().isNotEmpty == true)
        ? profile!.fullName!.trim()
        : 'SALADOVA Member';
    final phone = (profile?.phone ?? '').trim();
    final email = (profile?.email ?? '').trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.selectedBorder, width: 1.3),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: AppColors.lavenderLight,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  _initialsFor(profile),
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandPurple,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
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
                          fontWeight: FontWeight.w500,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final updated = await Navigator.of(context).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) =>
                          EditProfileScreen(sessionManager: sessionManager),
                    ),
                  );
                  if (updated == true) {
                    await sessionManager.refreshProfile();
                  }
                },
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 15,
                  color: AppColors.brandPurple,
                ),
                label: const Text(
                  'Edit Profile',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandPurple,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  side: const BorderSide(color: AppColors.selectedBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
          if (sessionManager.profileError != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      sessionManager.profileError!,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11.5,
                        color: AppColors.error,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: sessionManager.refreshProfile,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _divider() => const Divider(
        height: 1,
        indent: 64,
        endIndent: 16,
        color: AppColors.borderSubtle,
      );

  Widget _buildMenuRow({
    required IconData icon,
    required String label,
    String? badgeText,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.lavenderLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: AppColors.brandPurple),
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
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.lavenderLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badgeText,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandPurple,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
