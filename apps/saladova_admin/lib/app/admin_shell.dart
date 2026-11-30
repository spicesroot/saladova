import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../core/auth/admin_role.dart';
import '../core/auth/admin_session_controller.dart';

class AdminShell extends StatelessWidget {
  final AdminSessionController session;
  final String currentPath;
  final VoidCallback onRefreshPressed;
  final Widget child;

  const AdminShell({
    super.key,
    required this.session,
    required this.currentPath,
    required this.onRefreshPressed,
    required this.child,
  });

  IconData _iconForSection(AdminNavSection section) {
    return switch (section) {
      AdminNavSection.dashboard => Icons.dashboard_outlined,
      AdminNavSection.reports => Icons.analytics_outlined,
      AdminNavSection.products => Icons.lunch_dining_outlined,
      AdminNavSection.categories => Icons.category_outlined,
      AdminNavSection.pricing => Icons.sell_outlined,
      AdminNavSection.addons => Icons.add_circle_outline,
      AdminNavSection.byos => Icons.tune_outlined,
      AdminNavSection.websiteMedia => Icons.photo_library_outlined,
      AdminNavSection.websiteSections => Icons.web_outlined,
      AdminNavSection.customers => Icons.people_outline,
      AdminNavSection.orders => Icons.shopping_bag_outlined,
      AdminNavSection.subscriptions => Icons.calendar_month_outlined,
      AdminNavSection.kitchen => Icons.soup_kitchen_outlined,
      AdminNavSection.inventory => Icons.inventory_2_outlined,
      AdminNavSection.suppliers => Icons.storefront_outlined,
      AdminNavSection.delivery => Icons.local_shipping_outlined,
      AdminNavSection.notifications => Icons.notifications_none,
      AdminNavSection.access => Icons.security_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 960;
    final normalizedSectionPath = currentPath.startsWith('/catalog/products/')
        ? '/catalog/products'
        : currentPath.startsWith('/catalog/byos/')
            ? '/catalog/byos'
            : currentPath;
    final currentSection = AdminNavSection.fromPath(normalizedSectionPath) ??
        AdminNavSection.dashboard;

    return Scaffold(
      backgroundColor: AppColors.pureWhite,
      drawer: isDesktop ? null : Drawer(child: _buildSidebarContent(context, closeDrawerOnTap: true)),
      body: Row(
        children: [
          if (isDesktop)
            Container(
              width: 280,
              decoration: const BoxDecoration(
                color: AppColors.pureWhite,
                border: Border(right: BorderSide(color: AppColors.borderSubtle)),
              ),
              child: _buildSidebarContent(context, closeDrawerOnTap: false),
            ),
          Expanded(
            child: Column(
              children: [
                _buildHeaderBar(context, currentSection, isDesktop),
                Expanded(
                  child: Container(
                    color: AppColors.pureWhite,
                    padding: EdgeInsets.all(
                      isDesktop ? AppSpacing.space6 : AppSpacing.space4,
                    ),
                    child: child,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarContent(BuildContext context, {required bool closeDrawerOnTap}) {
    final role = session.currentRole ?? AdminRoleType.staff;
    final allowedSections = AdminNavSection.values
        .where((s) => s.isAllowedFor(role))
        .toList();

    final groups = <String, List<AdminNavSection>>{};
    for (final section in allowedSections) {
      groups.putIfAbsent(section.groupLabel, () => []).add(section);
    }

    final user = session.currentUser;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.space4,
              vertical: AppSpacing.space5,
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.brandPurple,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: const Text(
                    'SALADOVA',
                    style: TextStyle(
                      color: AppColors.pureWhite,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.space2),
                const Flexible(
                  child: Text(
                    'OPERATIONS',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: AppColors.coral,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: AppColors.borderSubtle, height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.space2),
              children: [
                for (final entry in groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 16, right: 16, top: 14, bottom: 4),
                    child: Text(
                      entry.key,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  for (final section in entry.value)
                    _sidebarItem(
                      context,
                      section,
                      closeDrawerOnTap: closeDrawerOnTap,
                    ),
                ],
              ],
            ),
          ),
          const Divider(color: AppColors.borderSubtle, height: 1),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.space4),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: role.isOwnerAdmin
                      ? AppColors.lavenderLight
                      : const Color(0xFFFFF1ED),
                  child: Icon(
                    role.isOwnerAdmin ? Icons.shield_outlined : Icons.badge_outlined,
                    size: 18,
                    color: role.isOwnerAdmin ? AppColors.brandPurple : AppColors.coral,
                  ),
                ),
                const SizedBox(width: AppSpacing.space3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.fullName ?? 'SALADOVA Admin',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${role.displayLabel} • ${user?.phone ?? ''}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidebarItem(
    BuildContext context,
    AdminNavSection section, {
    required bool closeDrawerOnTap,
  }) {
    final isSelected = currentPath == section.routePath ||
        currentPath.startsWith('${section.routePath}/');

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: isSelected ? AppColors.lavenderLight : Colors.transparent,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: ListTile(
          leading: Icon(
            _iconForSection(section),
            color: isSelected ? AppColors.brandPurple : AppColors.darkCharcoal,
            size: 18,
          ),
          title: Text(
            section.title,
            style: TextStyle(
              color: isSelected ? AppColors.brandPurple : AppColors.darkCharcoal,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              fontSize: 13,
            ),
          ),
          dense: true,
          onTap: () {
            if (closeDrawerOnTap && Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }
            if (isSelected) {
              onRefreshPressed();
            } else {
              context.go(section.routePath);
            }
          },
        ),
      ),
    );
  }

  Widget _buildHeaderBar(
    BuildContext context,
    AdminNavSection section,
    bool isDesktop,
  ) {
    final role = session.currentRole ?? AdminRoleType.staff;
    final user = session.currentUser;

    return Container(
      height: 64,
      padding: EdgeInsets.symmetric(
        horizontal: isDesktop ? AppSpacing.space6 : AppSpacing.space3,
      ),
      decoration: const BoxDecoration(
        color: AppColors.pureWhite,
        border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
      ),
      child: Row(
        children: [
          if (!isDesktop)
            Builder(
              builder: (ctx) => IconButton(
                onPressed: () => Scaffold.of(ctx).openDrawer(),
                icon: const Icon(Icons.menu),
                tooltip: 'Open Navigation',
              ),
            ),
          Expanded(
            child: Text(
              section.title,
              style: AppTypography.heading2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: role.isOwnerAdmin
                  ? AppColors.lavenderLight
                  : const Color(0xFFFFF1ED),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: role.isOwnerAdmin
                    ? AppColors.brandPurple.withValues(alpha: 0.25)
                    : AppColors.coral.withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              role.displayLabel.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: role.isOwnerAdmin ? AppColors.brandPurple : AppColors.coral,
              ),
            ),
          ),
          if (isDesktop && user != null) ...[
            const SizedBox(width: 12),
            Text(
              user.fullName,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
          ],
          const SizedBox(width: 8),
          IconButton(
            onPressed: onRefreshPressed,
            icon: const Icon(Icons.refresh, color: AppColors.brandPurple),
            tooltip: 'Refresh Current Screen',
          ),
          OutlinedButton.icon(
            onPressed: () => session.logout(),
            icon: const Icon(Icons.logout, size: 16),
            label: Text(isDesktop ? 'Logout' : ''),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.darkCharcoal,
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 12 : 8,
                vertical: 8,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
