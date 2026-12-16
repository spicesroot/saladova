import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../core/auth/admin_role.dart';
import '../core/auth/admin_session_controller.dart';
import '../core/design/admin_design_system.dart';

class AdminShell extends StatelessWidget {
  final AdminSessionController session;
  final String currentPath;
  final String currentLocation;
  final VoidCallback onRefreshPressed;
  final Widget child;

  const AdminShell({
    super.key,
    required this.session,
    required this.currentPath,
    required this.currentLocation,
    required this.onRefreshPressed,
    required this.child,
  });

  IconData _iconForSection(AdminNavSection section) {
    return switch (section) {
      AdminNavSection.dashboard => Icons.space_dashboard_outlined,
      AdminNavSection.reports => Icons.insights_outlined,
      AdminNavSection.products => Icons.lunch_dining_outlined,
      AdminNavSection.pricing => Icons.sell_outlined,
      AdminNavSection.addons => Icons.add_circle_outline,
      AdminNavSection.ingredientLibrary => Icons.eco_outlined,
      AdminNavSection.byos => Icons.tune_rounded,
      AdminNavSection.websiteMedia => Icons.photo_library_outlined,
      AdminNavSection.websiteSections => Icons.web_outlined,
      AdminNavSection.customers => Icons.people_outline_rounded,
      AdminNavSection.orders => Icons.shopping_bag_outlined,
      AdminNavSection.subscriptions => Icons.calendar_month_outlined,
      AdminNavSection.kitchen => Icons.soup_kitchen_outlined,
      AdminNavSection.inventory => Icons.inventory_2_outlined,
      AdminNavSection.suppliers => Icons.storefront_outlined,
      AdminNavSection.delivery => Icons.local_shipping_outlined,
      AdminNavSection.notifications => Icons.notifications_none_rounded,
      AdminNavSection.access => Icons.verified_user_outlined,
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
      backgroundColor: AdminColors.canvasBg,
      drawer: isDesktop
          ? null
          : Drawer(
              backgroundColor: AdminColors.sidebarBg,
              child: _buildSidebarContent(context, closeDrawerOnTap: true),
            ),
      body: Row(
        children: [
          if (isDesktop)
            Container(
              width: 268,
              decoration: const BoxDecoration(
                color: AdminColors.sidebarBg,
                border: Border(right: BorderSide(color: AdminColors.sidebarBorder)),
              ),
              child: _buildSidebarContent(context, closeDrawerOnTap: false),
            ),
          Expanded(
            child: Column(
              children: [
                _buildHeaderBar(context, currentSection, isDesktop),
                Expanded(
                  child: Container(
                    color: AdminColors.canvasBg,
                    padding: EdgeInsets.symmetric(
                      horizontal: isDesktop ? 28 : 16,
                      vertical: isDesktop ? 24 : 16,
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

  Widget _buildSidebarContent(
    BuildContext context, {
    required bool closeDrawerOnTap,
  }) {
    final role = session.currentRole ?? AdminRoleType.staff;
    final allowedSections =
        AdminNavSection.values.where((s) => s.isAllowedFor(role)).toList();

    final groups = <String, List<AdminNavSection>>{};
    for (final section in allowedSections) {
      groups.putIfAbsent(section.groupLabel, () => []).add(section);
    }

    final user = session.currentUser;
    final displayName = user?.fullName ?? 'Admin';
    final initials = displayName.trim().isEmpty
        ? 'A'
        : displayName
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((p) => p[0].toUpperCase())
            .join();

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.brandPurple, AppColors.digitalLavender],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Center(
                    child: Text(
                      'S',
                      style: TextStyle(
                        color: AppColors.pureWhite,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'SALADOVA',
                        style: TextStyle(
                          color: AppColors.pureWhite,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                          fontSize: 15,
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppColors.electricLime,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Operations Console',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(
                                color: const Color(0xFFB7AECB),
                                fontSize: 11,
                              ),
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
          const Divider(height: 1, color: AdminColors.sidebarBorder),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 18),
              children: groups.entries.map((entry) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                        child: Text(
                          entry.key,
                          style: AppTypography.caption.copyWith(
                            color: const Color(0xFF8C81A6),
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                      ...entry.value.map((section) {
                        final selected = currentPath == section.routePath ||
                            currentPath.startsWith('${section.routePath}/');
                        return _SidebarNavItem(
                          label: section.title,
                          icon: _iconForSection(section),
                          selected: selected,
                          onTap: () {
                            if (closeDrawerOnTap) {
                              Navigator.of(context).pop();
                            }
                            if (currentLocation == section.routePath) {
                              onRefreshPressed();
                            } else {
                              context.go(section.routePath);
                            }
                          },
                        );
                      }),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          const Divider(height: 1, color: AdminColors.sidebarBorder),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AdminColors.sidebarSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AdminColors.sidebarBorder),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.brandPurple,
                    child: Text(
                      initials,
                      style: const TextStyle(
                        color: AppColors.pureWhite,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.pureWhite,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user?.email ?? user?.phone ?? role.displayLabel,
                          style: AppTypography.caption.copyWith(
                            color: const Color(0xFFA79DC0),
                            fontSize: 10.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Sign out',
                    onPressed: () => session.logout(),
                    icon: const Icon(
                      Icons.logout_rounded,
                      size: 18,
                      color: Color(0xFFC5BDD9),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderBar(
    BuildContext context,
    AdminNavSection currentSection,
    bool isDesktop,
  ) {
    final role = session.currentRole ?? AdminRoleType.staff;
    final user = session.currentUser;

    return Container(
      height: 68,
      padding: EdgeInsets.symmetric(horizontal: isDesktop ? 28 : 16),
      decoration: const BoxDecoration(
        color: AdminColors.surface,
        border: Border(bottom: BorderSide(color: AdminColors.cardBorder)),
      ),
      child: Row(
        children: [
          if (!isDesktop)
            Builder(
              builder: (ctx) => Padding(
                padding: const EdgeInsets.only(right: 10),
                child: IconButton(
                  icon: const Icon(Icons.menu_rounded, color: AdminColors.textPrimary),
                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                ),
              ),
            ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isDesktop)
                  Row(
                    children: [
                      Text(
                        'SALADOVA',
                        style: AppTypography.caption.copyWith(
                          color: AdminColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          size: 14,
                          color: AdminColors.textMuted,
                        ),
                      ),
                      Text(
                        currentSection.groupLabel,
                        style: AppTypography.caption.copyWith(
                          color: AdminColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                Text(
                  currentSection.title,
                  style: AppTypography.heading2.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AdminColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (isDesktop) ...[
            AdminStatusBadge(
              label: role.displayLabel,
              tone: role.isOwnerAdmin
                  ? AdminBadgeTone.purple
                  : AdminBadgeTone.info,
              icon: Icons.shield_outlined,
            ),
            const SizedBox(width: 12),
            if (user != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AdminColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AdminColors.cardBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.person_outline_rounded,
                      size: 16,
                      color: AdminColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      user.fullName,
                      style: AppTypography.bodySmall.copyWith(
                        color: AdminColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(width: 10),
          ],
          OutlinedButton.icon(
            onPressed: onRefreshPressed,
            icon: const Icon(Icons.refresh_rounded, size: 17),
            label: Text(isDesktop ? 'Refresh' : ''),
            style: OutlinedButton.styleFrom(
              foregroundColor: AdminColors.textPrimary,
              side: const BorderSide(color: AdminColors.cardBorder),
              backgroundColor: AdminColors.surface,
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 14 : 10,
                vertical: 10,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          if (isDesktop) ...[
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: () => session.logout(),
              icon: const Icon(Icons.logout_rounded, size: 16),
              label: const Text('Logout'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AdminColors.errorText,
                side: BorderSide(color: AdminColors.errorText.withValues(alpha: 0.25)),
                backgroundColor: AdminColors.surface,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SidebarNavItem extends StatefulWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarNavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_SidebarNavItem> createState() => _SidebarNavItemState();
}

class _SidebarNavItemState extends State<_SidebarNavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.selected
        ? AdminColors.sidebarActive
        : (_hovered ? AdminColors.sidebarSurface : Colors.transparent);
    final fgColor = widget.selected
        ? AppColors.pureWhite
        : (_hovered ? const Color(0xFFE4DEF2) : const Color(0xFFB7AECB));

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Material(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: widget.selected
                    ? Border.all(
                        color: AppColors.digitalLavender.withValues(alpha: 0.35),
                      )
                    : null,
              ),
              child: Row(
                children: [
                  Container(
                    width: 3,
                    height: 16,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      color: widget.selected
                          ? AppColors.electricLime
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Icon(
                    widget.icon,
                    size: 18,
                    color: widget.selected ? AppColors.electricLime : fgColor,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      widget.label,
                      style: AppTypography.bodyBase.copyWith(
                        color: fgColor,
                        fontWeight:
                            widget.selected ? FontWeight.w600 : FontWeight.w500,
                        fontSize: 13.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
