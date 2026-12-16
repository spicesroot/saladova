import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../design/admin_design_system.dart';

class AdminErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  final bool isForbidden;

  const AdminErrorBanner({
    super.key,
    required this.message,
    this.onRetry,
    this.isForbidden = false,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isForbidden ? AdminColors.warningBg : AdminColors.errorBg;
    final accentColor = isForbidden ? AdminColors.warningText : AdminColors.errorText;
    final icon = isForbidden ? Icons.lock_outline_rounded : Icons.error_outline_rounded;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accentColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, color: accentColor, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodyBase.copyWith(
                color: accentColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: Icon(Icons.refresh_rounded, size: 16, color: accentColor),
              label: Text(
                'Retry',
                style: AppTypography.bodySmall.copyWith(
                  color: accentColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: accentColor.withValues(alpha: 0.35)),
                backgroundColor: AppColors.pureWhite,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class AdminEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  const AdminEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      decoration: BoxDecoration(
        color: AdminColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AdminColors.cardBorder),
        boxShadow: AdminShadows.card,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AdminColors.primarySoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 28, color: AdminColors.primary),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: AppTypography.heading3.copyWith(
              color: AdminColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              subtitle,
              textAlign: TextAlign.center,
              style: AppTypography.bodyBase.copyWith(color: AdminColors.textMuted),
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 20),
            action!,
          ],
        ],
      ),
    );
  }
}

class AdminLoadingView extends StatelessWidget {
  final String label;

  const AdminLoadingView({
    super.key,
    this.label = 'Loading data...',
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                color: AdminColors.primary,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              label,
              style: AppTypography.bodyBase.copyWith(
                color: AdminColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminDashboardSkeleton extends StatelessWidget {
  const AdminDashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 1040
            ? 3
            : (constraints.maxWidth >= 660 ? 2 : 1);
        final cardWidth = (constraints.maxWidth - (16 * (cols - 1))) / cols;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AdminSkeletonBox(width: 240, height: 22),
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: List.generate(
                6,
                (_) => Container(
                  width: cardWidth,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AdminColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AdminColors.cardBorder),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AdminSkeletonBox(width: 40, height: 40, radius: 11),
                      SizedBox(height: 16),
                      AdminSkeletonBox(width: 110, height: 12),
                      SizedBox(height: 8),
                      AdminSkeletonBox(width: 80, height: 28),
                      SizedBox(height: 10),
                      AdminSkeletonBox(width: 150, height: 12),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
