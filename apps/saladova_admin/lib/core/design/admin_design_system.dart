import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

/// Enterprise SaaS visual tokens for SALADOVA Admin Operations.
class AdminColors {
  AdminColors._();

  static const Color canvasBg = Color(0xFFF6F5FA);
  static const Color surface = AppColors.pureWhite;
  static const Color surfaceSubtle = Color(0xFFFAF9FD);
  static const Color sidebarBg = Color(0xFF1A1329);
  static const Color sidebarSurface = Color(0xFF251C39);
  static const Color sidebarActive = Color(0xFF33264F);
  static const Color sidebarBorder = Color(0xFF2E2346);
  static const Color cardBorder = Color(0xFFE9E5F3);
  static const Color divider = Color(0xFFEDEAF5);

  static const Color primary = AppColors.brandPurple;
  static const Color primarySoft = Color(0xFFF3ECF8);
  static const Color accentLime = AppColors.electricLime;
  static const Color accentCoral = AppColors.coral;
  static const Color textPrimary = AppColors.darkCharcoal;
  static const Color textSecondary = Color(0xFF5D5670);
  static const Color textMuted = AppColors.textMuted;

  static const Color successBg = Color(0xFFEAF7EF);
  static const Color successText = Color(0xFF176B3A);
  static const Color warningBg = Color(0xFFFFF6E5);
  static const Color warningText = Color(0xFF9A5B00);
  static const Color errorBg = Color(0xFFFDECEC);
  static const Color errorText = Color(0xFFB42318);
  static const Color infoBg = Color(0xFFEEF2FF);
  static const Color infoText = Color(0xFF3730A3);
}

class AdminShadows {
  AdminShadows._();

  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color(0x0A272139),
      blurRadius: 6,
      offset: Offset(0, 2),
    ),
    BoxShadow(
      color: Color(0x0D500073),
      blurRadius: 20,
      offset: Offset(0, 8),
    ),
  ];

  static const List<BoxShadow> elevated = [
    BoxShadow(
      color: Color(0x12272139),
      blurRadius: 12,
      offset: Offset(0, 4),
    ),
    BoxShadow(
      color: Color(0x14500073),
      blurRadius: 28,
      offset: Offset(0, 12),
    ),
  ];
}

enum AdminBadgeTone { success, warning, error, info, purple, neutral }

class AdminStatusBadge extends StatelessWidget {
  final String label;
  final AdminBadgeTone tone;
  final IconData? icon;
  final bool showDot;

  const AdminStatusBadge({
    super.key,
    required this.label,
    this.tone = AdminBadgeTone.neutral,
    this.icon,
    this.showDot = true,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      AdminBadgeTone.success => (AdminColors.successBg, AdminColors.successText),
      AdminBadgeTone.warning => (AdminColors.warningBg, AdminColors.warningText),
      AdminBadgeTone.error => (AdminColors.errorBg, AdminColors.errorText),
      AdminBadgeTone.info => (AdminColors.infoBg, AdminColors.infoText),
      AdminBadgeTone.purple => (AdminColors.primarySoft, AdminColors.primary),
      AdminBadgeTone.neutral => (AdminColors.surfaceSubtle, AdminColors.textSecondary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 5),
          ] else if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: AppTypography.bodySmall.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class AdminSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const AdminSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AdminColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AdminColors.cardBorder),
        boxShadow: AdminShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null || trailing != null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title!,
                          style: AppTypography.heading3.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AdminColors.textPrimary,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style: AppTypography.bodySmall.copyWith(
                              color: AdminColors.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1, color: AdminColors.divider),
            const SizedBox(height: 16),
          ],
          child,
        ],
      ),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: content,
      ),
    );
  }
}

class AdminKpiCard extends StatefulWidget {
  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final AdminBadgeTone? badgeTone;
  final String? badgeText;
  final VoidCallback? onTap;

  const AdminKpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    this.accentColor = AdminColors.primary,
    this.badgeTone,
    this.badgeText,
    this.onTap,
  });

  @override
  State<AdminKpiCard> createState() => _AdminKpiCardState();
}

class _AdminKpiCardState extends State<AdminKpiCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: AdminColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered && widget.onTap != null
                ? widget.accentColor.withValues(alpha: 0.45)
                : AdminColors.cardBorder,
          ),
          boxShadow: _hovered && widget.onTap != null
              ? AdminShadows.elevated
              : AdminShadows.card,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: widget.accentColor.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          widget.icon,
                          color: widget.accentColor,
                          size: 20,
                        ),
                      ),
                      const Spacer(),
                      if (widget.badgeText != null)
                        AdminStatusBadge(
                          label: widget.badgeText!,
                          tone: widget.badgeTone ?? AdminBadgeTone.neutral,
                          showDot: false,
                        )
                      else if (widget.onTap != null)
                        Icon(
                          Icons.arrow_outward_rounded,
                          size: 16,
                          color: _hovered
                              ? widget.accentColor
                              : AdminColors.textMuted,
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    widget.label,
                    style: AppTypography.bodySmall.copyWith(
                      color: AdminColors.textMuted,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.value,
                    style: AppTypography.display1.copyWith(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: AdminColors.textPrimary,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall.copyWith(
                      color: AdminColors.textSecondary,
                      fontSize: 12,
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

class AdminSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const AdminSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTypography.heading2.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AdminColors.textPrimary,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: AppTypography.bodySmall.copyWith(
                    color: AdminColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class AdminSkeletonBox extends StatelessWidget {
  final double width;
  final double height;
  final double radius;

  const AdminSkeletonBox({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.radius = 8,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFECE8F4),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
