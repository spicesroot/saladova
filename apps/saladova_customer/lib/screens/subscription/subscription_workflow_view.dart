import 'package:flutter/material.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/catalog_item.dart';
import '../../models/subscription_draft.dart';
import 'subscription_stage_4_planner.dart';
import 'subscription_stage_5_summary.dart';
import 'subscription_stage_6_checkout.dart';
import 'subscription_stages_1_to_3.dart';

/// Unified 6-Stage SALADOVA Customer Subscription Workflow
/// Replaces all legacy subscription selection screens & sheets.
class SubscriptionWorkflowView extends StatefulWidget {
  final List<CatalogProduct> catalogProducts;
  final List<Map<String, dynamic>> savedAddresses;
  final Map<String, dynamic>? selectedAddress;
  final ValueChanged<Map<String, dynamic>> onAddNewAddress;
  final Map<String, dynamic>? activeSubscription;
  final VoidCallback? onManageActiveSubscription;
  final VoidCallback onBackToLanding;
  final SaladovaApiClient? apiClient;
  final DeliveryConfig deliveryConfig;
  final bool isDesktop;

  const SubscriptionWorkflowView({
    super.key,
    required this.catalogProducts,
    required this.savedAddresses,
    required this.selectedAddress,
    required this.onAddNewAddress,
    required this.onBackToLanding,
    this.activeSubscription,
    this.onManageActiveSubscription,
    this.apiClient,
    this.deliveryConfig = const DeliveryConfig(),
    this.isDesktop = false,
  });

  @override
  State<SubscriptionWorkflowView> createState() =>
      _SubscriptionWorkflowViewState();
}

class _SubscriptionWorkflowViewState extends State<SubscriptionWorkflowView> {
  late final SubscriptionDraftController _controller;
  final ScrollController _scrollController = ScrollController();
  List<SubscriptionDeliverySlot>? _dynamicSlots;

  static const List<String> _stageTitles = [
    'Preferences',
    'Timings',
    'Dates',
    'Meals',
    'Summary',
    'Checkout',
  ];

  @override
  void initState() {
    super.initState();
    _controller = SubscriptionDraftController(
      initialAddress: widget.selectedAddress ??
          (widget.savedAddresses.isNotEmpty ? widget.savedAddresses.first : null),
      deliveryConfig: widget.deliveryConfig,
    );
    _controller.addListener(_onDraftChanged);
    _loadDeliverySlots();
  }

  @override
  void didUpdateWidget(covariant SubscriptionWorkflowView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deliveryConfig.deliveryChargeAmount !=
            widget.deliveryConfig.deliveryChargeAmount ||
        oldWidget.deliveryConfig.deliveryRadiusEnabled !=
            widget.deliveryConfig.deliveryRadiusEnabled ||
        oldWidget.deliveryConfig.deliveryRadiusKm !=
            widget.deliveryConfig.deliveryRadiusKm) {
      _controller.updateDeliveryConfig(widget.deliveryConfig);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onDraftChanged);
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onDraftChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadDeliverySlots() async {
    final client = widget.apiClient;
    if (client == null) return;
    try {
      final raw = await client.getDeliverySlots();
      final mapped = <SubscriptionDeliverySlot>[];
      for (final row in raw) {
        if (row is! Map) continue;
        final id = row['id']?.toString() ?? '';
        final name = row['name']?.toString() ?? 'Delivery Window';
        final startTime = row['startTime']?.toString() ?? '';
        final endTime = row['endTime']?.toString() ?? '';
        if (id.isEmpty || startTime.isEmpty || endTime.isEmpty) continue;

        final lower = name.toLowerCase();
        MealPeriod period = MealPeriod.lunch;
        if (lower.contains('breakfast') ||
            lower.contains('morning') ||
            startTime.startsWith('06') ||
            startTime.startsWith('07') ||
            startTime.startsWith('08') ||
            startTime.startsWith('09')) {
          period = MealPeriod.breakfast;
        } else if (lower.contains('dinner') ||
            lower.contains('evening') ||
            lower.contains('night') ||
            startTime.startsWith('18') ||
            startTime.startsWith('19') ||
            startTime.startsWith('20') ||
            startTime.startsWith('21')) {
          period = MealPeriod.dinner;
        }
        mapped.add(
          SubscriptionDeliverySlot(
            id: id,
            period: period,
            label: name,
            window: '$startTime – $endTime',
          ),
        );
      }
      if (mapped.isNotEmpty && mounted) {
        setState(() => _dynamicSlots = mapped);
      }
    } catch (_) {
      // Retain SubscriptionDeliverySlot.defaultSlotsByPeriod offline cleanly
    }
  }

  void _jumpToStage(int target) {
    _controller.goToStage(target);
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  bool get _canProceedCurrentStage {
    switch (_controller.currentStage) {
      case 0:
        return true;
      case 1:
        return _controller.canProceedStage2;
      case 2:
        return _controller.canProceedStage3;
      case 3:
        return _controller.assignedSlotCount > 0;
      case 4:
        return _controller.assignedSlotCount > 0;
      default:
        return true;
    }
  }

  String get _nextButtonLabel {
    switch (_controller.currentStage) {
      case 0:
      case 1:
      case 2:
        return 'Next';
      case 3:
      case 4:
        return 'Continue';
      default:
        return 'Continue';
    }
  }

  void _handleBackPressed() {
    if (_controller.currentStage == 0) {
      widget.onBackToLanding();
    } else {
      _jumpToStage(_controller.currentStage - 1);
    }
  }

  void _handleNextPressed() {
    final stage = _controller.currentStage;
    if (stage < 5) {
      _jumpToStage(stage + 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewBottom = MediaQuery.viewPaddingOf(context).bottom;
    final padBottom = MediaQuery.paddingOf(context).bottom;
    final safeBottom = viewBottom > padBottom ? viewBottom : padBottom;
    final footerBottomPadding = widget.isDesktop
        ? 16.0
        : (safeBottom > 0 ? safeBottom + 10.0 : 14.0);
    final isCheckoutStage = _controller.currentStage == 5;

    return Column(
      children: [
        // Active Subscription shortcut bar (preserves SubscriptionDetailSheet access)
        if (widget.activeSubscription != null &&
            widget.onManageActiveSubscription != null)
          _buildActiveSubscriptionBanner(),

        // Compact 6-Stage Progress Header
        _buildStageStepperHeader(),

        // Main Scrollable Stage Content (bounded above fixed bottom controls)
        Expanded(
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: EdgeInsets.symmetric(
              horizontal: widget.isDesktop ? 40 : 16,
              vertical: 20,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildCurrentStageBody(),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Consistent Fixed Bottom Navigation Bar across all 6 stages
        Container(
          padding: EdgeInsets.fromLTRB(
            widget.isDesktop ? 40 : 16,
            12,
            widget.isDesktop ? 40 : 16,
            footerBottomPadding,
          ),
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            border: const Border(top: BorderSide(color: Color(0xFFECE7F4))),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF272139).withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Row(
                children: [
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _handleBackPressed,
                      icon: const Icon(Icons.arrow_back_rounded, size: 17),
                      label: const Text(
                        'Back',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.darkCharcoal,
                        side: const BorderSide(color: AppColors.borderSubtle),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (!isCheckoutStage)
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: SaladovaPrimaryButton(
                          label: _nextButtonLabel,
                          fullWidth: true,
                          onPressed:
                              _canProceedCurrentStage ? _handleNextPressed : null,
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: AppColors.lavenderLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.selectedBorder),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Checkout Total',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textMuted,
                              ),
                            ),
                            Text(
                              '₹${_controller.grandTotal.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.brandPurple,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActiveSubscriptionBanner() {
    final active = widget.activeSubscription!;
    final planName = (active['plan'] is Map
            ? active['plan']['name']
            : active['planName'])
        ?.toString() ??
        'Active Meal Plan';
    final status = active['status']?.toString() ?? 'ACTIVE';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: AppColors.lavenderLight,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Row(
            children: [
              const Icon(Icons.verified_rounded,
                  size: 18, color: AppColors.brandPurple),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Active Plan: $planName ($status)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkCharcoal,
                  ),
                ),
              ),
              TextButton(
                onPressed: widget.onManageActiveSubscription,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Manage Schedule →',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandPurple,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStageStepperHeader() {
    final current = _controller.currentStage;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: AppColors.pureWhite,
        border: Border(bottom: BorderSide(color: Color(0xFFECE7F4))),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(_stageTitles.length, (i) {
                final isActive = i == current;
                final isCompleted = i < current;
                final canTap = i <= current ||
                    (i == 1 && true) ||
                    (i == 2 && _controller.canProceedStage2) ||
                    (i == 3 &&
                        _controller.canProceedStage2 &&
                        _controller.canProceedStage3) ||
                    ((i == 4 || i == 5) && _controller.assignedSlotCount > 0);

                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    onTap: canTap ? () => _jumpToStage(i) : null,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: isActive
                            ? AppColors.brandPurple
                            : (isCompleted
                                ? AppColors.lavenderLight
                                : const Color(0xFFF7F5FA)),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isActive
                              ? AppColors.brandPurple
                              : (isCompleted
                                  ? AppColors.selectedBorder
                                  : Colors.transparent),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isActive
                                  ? Colors.white
                                  : (isCompleted
                                      ? AppColors.brandPurple
                                      : const Color(0xFFD7D0E4)),
                            ),
                            child: Center(
                              child: isCompleted
                                  ? const Icon(Icons.check_rounded,
                                      size: 11, color: Colors.white)
                                  : Text(
                                      '${i + 1}',
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: isActive
                                            ? AppColors.brandPurple
                                            : AppColors.darkCharcoal,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _stageTitles[i],
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11.5,
                              fontWeight: isActive || isCompleted
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isActive
                                  ? Colors.white
                                  : (canTap
                                      ? AppColors.darkCharcoal
                                      : AppColors.textMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentStageBody() {
    switch (_controller.currentStage) {
      case 0:
        return SubscriptionStage1Preferences(controller: _controller);
      case 1:
        return SubscriptionStage2Timings(
          controller: _controller,
          dynamicSlots: _dynamicSlots,
        );
      case 2:
        return SubscriptionStage3Dates(controller: _controller);
      case 3:
        return SubscriptionStage4Planner(
          controller: _controller,
          catalogProducts: widget.catalogProducts,
          onDoneToSummary: () => _jumpToStage(4),
        );
      case 4:
        return SubscriptionStage5Summary(controller: _controller);
      case 5:
      default:
        return SubscriptionStage6Checkout(
          controller: _controller,
          savedAddresses: widget.savedAddresses,
          onAddNewAddress: widget.onAddNewAddress,
          apiClient: widget.apiClient,
        );
    }
  }
}
