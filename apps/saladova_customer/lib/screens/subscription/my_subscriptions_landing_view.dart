import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

/// Entry landing screen: "My Subscriptions"
/// Data-driven landing handling Loading, API Error + Retry, Empty ("No Subscriptions Yet"),
/// Active subscriptions, and Past Subscription History without fabricated data.
class MySubscriptionsLandingView extends StatelessWidget {
  final List<Map<String, dynamic>> activeSubscriptions;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final VoidCallback onGetSubscription;
  final ValueChanged<String> onManageSubscription;
  final bool isDesktop;

  const MySubscriptionsLandingView({
    super.key,
    required this.activeSubscriptions,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
    required this.onGetSubscription,
    required this.onManageSubscription,
    this.isDesktop = false,
  });

  bool _isPastStatus(String status) {
    final upper = status.toUpperCase();
    return upper == 'EXPIRED' || upper == 'CANCELLED' || upper == 'COMPLETED';
  }

  double? _extractExistingBalance(List<Map<String, dynamic>> subs) {
    for (final sub in subs) {
      final raw = sub['walletBalance'] ?? sub['balance'] ?? sub['creditBalance'];
      if (raw is num) return raw.toDouble();
    }
    return null;
  }

  int? _extractTotalEntitlement(List<Map<String, dynamic>> subs) {
    int sum = 0;
    bool found = false;
    for (final sub in subs) {
      final totalRaw = sub['totalEntitlement'];
      final consumedRaw = sub['consumedDeliveries'];
      if (totalRaw is num) {
        final consumed = consumedRaw is num ? consumedRaw.toInt() : 0;
        sum += (totalRaw.toInt() - consumed).clamp(0, totalRaw.toInt());
        found = true;
      } else {
        final rem = sub['remainingEntitlement'] ?? sub['remainingMeals'];
        if (rem is num) {
          sum += rem.toInt();
          found = true;
        }
      }
    }
    return found ? sum : null;
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.of(context).padding.bottom;
    final bottomPadding = isDesktop ? 40.0 : safeBottom + 104.0;

    final currentSubs = activeSubscriptions
        .where((s) => !_isPastStatus((s['status'] ?? 'ACTIVE').toString()))
        .toList();
    final pastSubs = activeSubscriptions
        .where((s) => _isPastStatus((s['status'] ?? '').toString()))
        .toList();

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isDesktop ? 40 : 16,
        20,
        isDesktop ? 40 : 16,
        bottomPadding,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'My Subscriptions',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkCharcoal,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Manage your recurring healthy meal plans and schedules.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13.5,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 20),

              if (isLoading && activeSubscriptions.isEmpty)
                _buildLoadingCard()
              else if (errorMessage != null && activeSubscriptions.isEmpty)
                _buildErrorCard()
              else if (activeSubscriptions.isEmpty)
                _buildEmptyStateCard()
              else ...[
                if (currentSubs.isNotEmpty) ...[
                  _buildBalanceSummaryCard(
                    currentSubs,
                    _extractExistingBalance(currentSubs),
                    _extractTotalEntitlement(currentSubs),
                  ),
                  const SizedBox(height: 16),
                  SaladovaPrimaryButton(
                    label: 'Get Subscription',
                    icon: Icons.add_circle_outline_rounded,
                    fullWidth: true,
                    onPressed: onGetSubscription,
                  ),
                  const SizedBox(height: 26),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Active Subscriptions',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkCharcoal,
                          letterSpacing: -0.2,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lavenderLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${currentSubs.length} Active',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.brandPurple,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Column(
                    children: currentSubs
                        .map((sub) => _buildSubscriptionCard(sub))
                        .toList(),
                  ),
                ] else ...[
                  _buildNoActiveStatusBanner(),
                ],

                if (pastSubs.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const Text(
                    'Subscription History',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Column(
                    children: pastSubs
                        .map((sub) => _buildSubscriptionCard(sub, isPast: true))
                        .toList(),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF8FC),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE9E2F2)),
      ),
      child: const Column(
        children: [
          CircularProgressIndicator(color: AppColors.brandPurple),
          SizedBox(height: 14),
          Text(
            'Loading your subscriptions...',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13.5,
              color: AppColors.textMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8F7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.cloud_off_rounded,
              color: AppColors.error,
              size: 26,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Unable to Load Subscriptions',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: AppColors.darkCharcoal,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            errorMessage ?? 'Please check your connection and try again.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              color: AppColors.textMuted,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 18),
            SaladovaPrimaryButton(
              label: 'Retry',
              icon: Icons.refresh_rounded,
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNoActiveStatusBanner() {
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
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.lavenderLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'NO ACTIVE SUBSCRIPTION',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandPurple,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Your previous subscription has ended. Start a new fresh meal routine anytime.',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13.5,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 16),
          SaladovaPrimaryButton(
            label: 'Explore Subscriptions',
            icon: Icons.explore_outlined,
            fullWidth: true,
            onPressed: onGetSubscription,
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceSummaryCard(
    List<Map<String, dynamic>> currentSubs,
    double? existingBalance,
    int? existingEntitlement,
  ) {
    final headlineValue = existingBalance != null
        ? '₹${existingBalance.toStringAsFixed(0)}'
        : (existingEntitlement != null ? '$existingEntitlement Meals' : '${currentSubs.length} Plan');

    final subtitleText = existingBalance != null
        ? 'Available subscription balance'
        : (existingEntitlement != null
            ? 'Remaining meal entitlement across active plans'
            : '${currentSubs.length} active plan scheduled');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF500073),
            Color(0xFF6B1E91),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandPurple.withValues(alpha: 0.16),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.calendar_month_outlined,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SUBSCRIPTION OVERVIEW',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.8),
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  headlineValue,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitleText,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyStateCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF8FC),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE9E2F2)),
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.lavenderLight,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.selectedBorder, width: 1.5),
            ),
            child: const Icon(
              Icons.calendar_today_outlined,
              color: AppColors.brandPurple,
              size: 32,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'No Subscriptions Yet',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.darkCharcoal,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "You haven't subscribed to a meal plan yet. Explore our subscription options and enjoy fresh meals planned around your routine.",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13.5,
              height: 1.55,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 24),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: SaladovaPrimaryButton(
              label: 'Explore Subscriptions',
              icon: Icons.explore_outlined,
              fullWidth: true,
              onPressed: onGetSubscription,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionCard(Map<String, dynamic> sub, {bool isPast = false}) {
    final id = sub['id']?.toString() ?? '';
    final planName = (sub['plan'] is Map
            ? sub['plan']['name']
            : sub['planName'])
        ?.toString() ??
        'SALADOVA Meal Plan';
    final subNumber = sub['subscriptionNumber']?.toString() ?? '';
    final status = (sub['status']?.toString() ?? 'ACTIVE').toUpperCase();
    final entitlement = sub['totalEntitlement']?.toString();
    final rawExpiry = sub['expiryDate']?.toString();
    String? expiryFormatted;
    if (rawExpiry != null && rawExpiry.isNotEmpty) {
      final parsed = DateTime.tryParse(rawExpiry);
      if (parsed != null) {
        const months = [
          'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
          'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
        ];
        expiryFormatted =
            '${parsed.day} ${months[parsed.month - 1]} ${parsed.year}';
      }
    }

    final isPaused = status == 'PAUSED';
    final isPending = status == 'PENDING_PAYMENT';
    final badgeColor = isPast
        ? AppColors.textMuted
        : (isPaused || isPending ? AppColors.coral : const Color(0xFF0F8A43));

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPast ? AppColors.borderSubtle : AppColors.selectedBorder,
          width: isPast ? 1.0 : 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF272139).withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      planName,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkCharcoal,
                      ),
                    ),
                    if (subNumber.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Plan ID: $subNumber',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  status.replaceAll('_', ' '),
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
          if (entitlement != null || expiryFormatted != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                if (entitlement != null)
                  _metaChip(
                    Icons.restaurant_menu_rounded,
                    '$entitlement Meals',
                  ),
                if (expiryFormatted != null)
                  _metaChip(
                    Icons.event_available_rounded,
                    isPast
                        ? 'Ended $expiryFormatted'
                        : 'Valid until $expiryFormatted',
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          SaladovaOutlineButton(
            label: isPast ? 'View Subscription Details' : 'Manage Schedule',
            icon: Icons.calendar_month_rounded,
            fullWidth: true,
            onPressed: () => onManageSubscription(id),
          ),
        ],
      ),
    );
  }

  Widget _metaChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.lavenderLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.brandPurple),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.darkCharcoal,
            ),
          ),
        ],
      ),
    );
  }
}
