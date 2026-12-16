import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/subscription_draft.dart';
import '../../services/website_app_store.dart';
import '../../widgets/web/website_page_shell.dart';
import '../byos_stepper_sheet.dart';

/// Desktop-first Website Meal Subscriptions (`/subscriptions`).
/// Preserves the exact 6-stage mobile workflow, SubscriptionDraftController logic,
/// pricing, validation, and options while using compact website components.
class WebsiteSubscriptionsPage extends StatefulWidget {
  const WebsiteSubscriptionsPage({super.key});

  @override
  State<WebsiteSubscriptionsPage> createState() =>
      _WebsiteSubscriptionsPageState();
}

class _WebsiteSubscriptionsPageState extends State<WebsiteSubscriptionsPage> {
  late final SubscriptionDraftController _controller;
  List<SubscriptionDeliverySlot>? _dynamicSlots;
  late DateTime _calendarMonth;

  String _mealCategoryFilter = 'ALL'; // 'ALL' | 'SALAD_BAR' etc
  String? _couponError;
  bool _applyingCoupon = false;
  bool _submitting = false;
  String? _submitMessage;
  bool _submitSuccess = false;
  bool _showAddAddressForm = false;

  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _instructionsController;
  final TextEditingController _couponController = TextEditingController();
  final TextEditingController _addrFlatCtrl = TextEditingController();
  final TextEditingController _addrAreaCtrl = TextEditingController();
  final TextEditingController _addrCityCtrl =
      TextEditingController(text: 'Bengaluru');
  final TextEditingController _addrPinCtrl = TextEditingController();

  static const List<({String title, IconData icon})> _stages = [
    (title: 'Preferences', icon: Icons.tune_rounded),
    (title: 'Timings', icon: Icons.schedule_rounded),
    (title: 'Dates', icon: Icons.calendar_month_rounded),
    (title: 'Meals', icon: Icons.restaurant_menu_rounded),
    (title: 'Summary', icon: Icons.fact_check_rounded),
    (title: 'Checkout', icon: Icons.shopping_bag_rounded),
  ];

  static List<BoxShadow> get _cardShadow => [
        BoxShadow(
          color: AppColors.darkCharcoal.withValues(alpha: 0.05),
          blurRadius: 20,
          offset: const Offset(0, 6),
        ),
      ];

  ({IconData icon, Color bg, Color fg}) _preferenceStyle(
      SubscriptionPreference pref) {
    switch (pref) {
      case SubscriptionPreference.highProtein:
        return (
          icon: Icons.fitness_center_rounded,
          bg: AppColors.coralLight,
          fg: AppColors.coralDark,
        );
      case SubscriptionPreference.lowCalorie:
        return (
          icon: Icons.local_fire_department_rounded,
          bg: AppColors.limeLight,
          fg: const Color(0xFF5A7A00),
        );
      case SubscriptionPreference.highFibre:
        return (
          icon: Icons.eco_rounded,
          bg: AppColors.lavenderLight,
          fg: AppColors.brandPurple,
        );
      case SubscriptionPreference.customMenu:
        return (
          icon: Icons.dashboard_customize_rounded,
          bg: const Color(0xFFF3EFFE),
          fg: AppColors.digitalLavender,
        );
    }
  }

  ({IconData icon, Color bg, Color fg}) _periodStyle(MealPeriod period) {
    switch (period) {
      case MealPeriod.breakfast:
        return (
          icon: Icons.wb_sunny_rounded,
          bg: AppColors.coralLight,
          fg: AppColors.coralDark,
        );
      case MealPeriod.lunch:
        return (
          icon: Icons.lunch_dining_rounded,
          bg: AppColors.lavenderLight,
          fg: AppColors.brandPurple,
        );
      case MealPeriod.dinner:
        return (
          icon: Icons.nights_stay_rounded,
          bg: AppColors.limeLight,
          fg: const Color(0xFF5A7A00),
        );
    }
  }

  @override
  void initState() {
    super.initState();
    final store = WebsiteAppStore.instance;
    _controller = SubscriptionDraftController(
      initialAddress: store.selectedDeliveryAddress ??
          (store.savedAddresses.isNotEmpty ? store.savedAddresses.first : null),
      deliveryConfig: store.deliveryConfig,
    );
    _controller.addListener(_onDraftChanged);
    _calendarMonth = DateTime(
      _controller.startDate.year,
      _controller.startDate.month,
    );

    final profile = store.sessionManager.profile;
    _nameController = TextEditingController(
      text: profile?.fullName?.isNotEmpty == true
          ? profile!.fullName!
          : _controller.receiverName,
    );
    _phoneController = TextEditingController(
      text: profile?.phone.isNotEmpty == true
          ? profile!.phone
          : _controller.contactPhone,
    );
    _instructionsController = TextEditingController();
    _controller.updateReceiverDetails(
      name: _nameController.text,
      phone: _phoneController.text,
    );

    _loadDeliverySlots();
  }

  @override
  void dispose() {
    _controller.removeListener(_onDraftChanged);
    _controller.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _instructionsController.dispose();
    _couponController.dispose();
    _addrFlatCtrl.dispose();
    _addrAreaCtrl.dispose();
    _addrCityCtrl.dispose();
    _addrPinCtrl.dispose();
    super.dispose();
  }

  void _onDraftChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadDeliverySlots() async {
    try {
      final raw = await WebsiteAppStore.instance.apiClient.getDeliverySlots();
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
    } catch (_) {}
  }

  List<SubscriptionDeliverySlot> _slotsFor(MealPeriod period) {
    final dyn = (_dynamicSlots ?? const <SubscriptionDeliverySlot>[])
        .where((s) => s.period == period)
        .toList();
    if (dyn.isNotEmpty) return dyn;
    return SubscriptionDeliverySlot.defaultSlotsByPeriod[period] ?? const [];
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
      case 4:
        return _controller.assignedSlotCount > 0;
      default:
        return true;
    }
  }

  bool _canTapStage(int target) {
    if (target <= _controller.currentStage) return true;
    if (target == 1) return true;
    if (target == 2) return _controller.canProceedStage2;
    if (target == 3) {
      return _controller.canProceedStage2 && _controller.canProceedStage3;
    }
    if (target == 4 || target == 5) {
      return _controller.canProceedStage2 &&
          _controller.canProceedStage3 &&
          _controller.assignedSlotCount > 0;
    }
    return false;
  }

  Future<void> _applyCoupon() async {
    final code = _couponController.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _couponError = 'Enter a promo code.');
      return;
    }
    setState(() {
      _applyingCoupon = true;
      _couponError = null;
    });
    try {
      final res = await WebsiteAppStore.instance.apiClient.validateCoupon(
        code,
        _controller.itemTotal,
      );
      final data = res['data'] is Map<String, dynamic>
          ? res['data'] as Map<String, dynamic>
          : res;
      final valid = data['isValid'] == true || data['valid'] == true;
      final discount =
          (data['discountAmount'] as num?)?.toDouble() ?? 0.0;
      if (!mounted) return;
      if (valid && discount > 0) {
        _controller.applyCoupon(code, discount);
        setState(() {
          _applyingCoupon = false;
          _couponError = null;
        });
      } else {
        setState(() {
          _applyingCoupon = false;
          _couponError =
              (data['message'] ?? 'Promo code is not valid for this plan.')
                  .toString();
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _applyingCoupon = false;
        _couponError = 'Unable to validate promo code right now.';
      });
    }
  }

  Future<void> _submitSubscription() async {
    final store = WebsiteAppStore.instance;
    if (!store.isAuthenticated) {
      Navigator.of(context).pushNamed('/login');
      return;
    }
    final addressId = _controller.selectedAddress?['id']?.toString() ?? '';
    if (addressId.isEmpty) {
      setState(() {
        _submitSuccess = false;
        _submitMessage = 'Please select or add a delivery address.';
      });
      return;
    }
    if (_controller.assignedSlotCount == 0) {
      setState(() {
        _submitSuccess = false;
        _submitMessage = 'Please assign at least one meal to your schedule.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _submitMessage = null;
      _submitSuccess = false;
    });

    try {
      _controller.updateReceiverDetails(
        name: _nameController.text,
        phone: _phoneController.text,
        instructions: _instructionsController.text,
      );

      final plans = store.subscriptionPlans;
      final planId = plans.isNotEmpty
          ? plans.first.id
          : 'custom-${_controller.preference.name}';

      final slotsPayload = <Map<String, dynamic>>[];
      for (final date in _controller.activeNonSkippedDates) {
        final dateKey = SubscriptionDraftController.toDateKey(date);
        for (final period in _controller.selectedPeriods) {
          final items = _controller.itemsForSlot(dateKey, period);
          if (items.isEmpty) continue;
          slotsPayload.add({
            'date': dateKey,
            'period': period.name.toUpperCase(),
            'slotId': _controller.slotForPeriod(period)?.id,
            'items': items
                .map((it) => {
                      'productId': it.productId,
                      'name': it.name,
                      'quantity': it.quantity,
                      'unitPrice': it.unitPrice,
                      'isByos': it.isByos,
                      if (it.byosSummary != null)
                        'customConfiguration': it.byosSummary,
                    })
                .toList(),
          });
        }
      }

      await store.apiClient.createSubscription({
        'planId': planId,
        'deliveryAddressId': addressId,
        'startDate': SubscriptionDraftController.toDateKey(
            _controller.startDate),
        'durationWeeks': _controller.durationWeeks,
        'frequency': _controller.frequency.name,
        'preference': _controller.preference.name,
        'vegOnly': _controller.vegOnly,
        'receiverName': _controller.receiverName,
        'contactPhone': _controller.contactPhone,
        if (_controller.deliveryInstructions.isNotEmpty)
          'deliveryInstructions': _controller.deliveryInstructions,
        if (_controller.appliedCouponCode != null)
          'couponCode': _controller.appliedCouponCode,
        'scheduledSlots': slotsPayload,
        'grandTotal': double.parse(_controller.grandTotal.toStringAsFixed(2)),
      });

      await store.loadCustomerSubscriptions();
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitSuccess = true;
        _submitMessage =
            'Subscription confirmed! Your recurring meal schedule is now active.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitSuccess = false;
        _submitMessage = 'Could not create subscription: $e';
      });
    }
  }

  void _openByosForActiveSlot() {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720, maxHeight: 760),
          child: ByosStepperSheet(
            isFullPage: true,
            confirmButtonLabel: 'Add to Meal Slot',
            onAddByosToCart: (item) {
              _controller.addCustomByosToSlot(
                _controller.activeDateKey,
                _controller.activeMealPeriod,
                item,
              );
              Navigator.of(ctx).pop();
            },
          ),
        ),
      ),
    );
  }

  void _saveInlineAddress() {
    final flat = _addrFlatCtrl.text.trim();
    final area = _addrAreaCtrl.text.trim();
    if (flat.isEmpty && area.isEmpty) return;
    final addr = <String, dynamic>{
      'id': 'web-addr-${DateTime.now().millisecondsSinceEpoch}',
      'label': 'Home',
      'line1': flat.isNotEmpty ? flat : area,
      'area': area,
      'city': _addrCityCtrl.text.trim(),
      'pincode': _addrPinCtrl.text.trim(),
    };
    WebsiteAppStore.instance.addNewAddress(addr);
    _controller.selectAddress(addr);
    _addrFlatCtrl.clear();
    _addrAreaCtrl.clear();
    _addrPinCtrl.clear();
    setState(() => _showAddAddressForm = false);
  }

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1024;
    final horizontalPad = isDesktop ? 48.0 : (width >= 640 ? 28.0 : 16.0);

    return ListenableBuilder(
      listenable: Listenable.merge([store, store.sessionManager]),
      builder: (context, _) {
        return WebsitePageShell(
          scrollContent: false,
          includeFooter: false,
          breadcrumbs: const [
            WebsiteBreadcrumbItem(label: 'Meal Subscriptions'),
          ],
          child: Container(
            color: const Color(0xFFFAF9FC),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    isDesktop ? 22 : 14,
                    horizontalPad,
                    14,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1240),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildCompactTopHeader(store, isDesktop),
                          const SizedBox(height: 14),
                          _buildHorizontalStepperBar(),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1240),
                        child: (_controller.currentStage == 5 && isDesktop)
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 7,
                                    child: SingleChildScrollView(
                                      padding:
                                          const EdgeInsets.only(bottom: 24),
                                      child: _buildStageCard(store, isDesktop),
                                    ),
                                  ),
                                  const SizedBox(width: 28),
                                  Expanded(
                                    flex: 5,
                                    child: SingleChildScrollView(
                                      padding:
                                          const EdgeInsets.only(bottom: 24),
                                      child: _buildStickySummaryRail(),
                                    ),
                                  ),
                                ],
                              )
                            : SingleChildScrollView(
                                padding: const EdgeInsets.only(bottom: 24),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _buildStageCard(store, isDesktop),
                                    if (_controller.currentStage == 5) ...[
                                      const SizedBox(height: 18),
                                      _buildStickySummaryRail(),
                                    ],
                                  ],
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
                _buildBottomNavigationBar(horizontalPad),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompactTopHeader(WebsiteAppStore store, bool isDesktop) {
    final activeCount = store.activeSubscriptions
        .where((s) => !const {'EXPIRED', 'CANCELLED', 'COMPLETED'}
            .contains((s['status'] ?? '').toString().toUpperCase()))
        .length;

    return Wrap(
      spacing: 16,
      runSpacing: 10,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.coralLight,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.coral.withValues(alpha: 0.35),
                ),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome_rounded,
                      size: 13, color: AppColors.coralDark),
                  SizedBox(width: 5),
                  Text(
                    'RECURRING FRESH BOWLS',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: AppColors.coralDark,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Meal Subscription Builder',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: isDesktop ? 28 : 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: AppColors.brandPurple,
              ),
            ),
            const SizedBox(height: 3),
            const Text(
              'Configure your dietary goal, delivery windows, dates, and weekly bowls in six structured steps.',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13.5,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
        if (activeCount > 0)
          OutlinedButton.icon(
            onPressed: () =>
                Navigator.of(context).pushNamed('/account/subscriptions'),
            icon: const Icon(Icons.event_repeat_rounded, size: 16),
            label: Text('My Active Plans ($activeCount)'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.brandPurple,
              side: const BorderSide(color: AppColors.selectedBorder),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildHorizontalStepperBar() {
    final current = _controller.currentStage;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: _cardShadow,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List.generate(_stages.length, (i) {
            final stage = _stages[i];
            final isActive = i == current;
            final isDone = i < current;
            final canTap = _canTapStage(i);
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: isDone
                          ? AppColors.brandPurple
                          : AppColors.textMuted.withValues(alpha: 0.45),
                    ),
                  ),
                InkWell(
                  onTap: canTap ? () => _controller.goToStage(i) : null,
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 13, vertical: 8),
                    decoration: BoxDecoration(
                      color: isActive
                          ? AppColors.brandPurple
                          : (isDone
                              ? AppColors.limeLight
                              : const Color(0xFFFAF9FC)),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isActive
                            ? AppColors.brandPurple
                            : (isDone
                                ? AppColors.limeDark
                                : AppColors.borderSubtle),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isActive
                                ? AppColors.electricLime
                                : (isDone
                                    ? AppColors.brandPurple
                                    : AppColors.lavenderLight),
                          ),
                          child: Center(
                            child: isDone
                                ? const Icon(Icons.check_rounded,
                                    size: 12, color: AppColors.pureWhite)
                                : Icon(
                                    stage.icon,
                                    size: 12,
                                    color: isActive
                                        ? AppColors.brandPurple
                                        : AppColors.digitalLavender,
                                  ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${i + 1}. ${stage.title}',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                            fontWeight: isActive || isDone
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isActive
                                ? AppColors.pureWhite
                                : (canTap
                                    ? AppColors.darkCharcoal
                                    : AppColors.textMuted),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _buildStageCard(WebsiteAppStore store, bool isDesktop) {
    return Container(
      padding: EdgeInsets.all(isDesktop ? 28 : 18),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: _cardShadow,
      ),
      child: switch (_controller.currentStage) {
        0 => _buildStage1Preferences(isDesktop),
        1 => _buildStage2Timings(isDesktop),
        2 => _buildStage3Dates(isDesktop),
        3 => _buildStage4Meals(store, isDesktop),
        4 => _buildStage5Summary(),
        _ => _buildStage6Checkout(store, isDesktop),
      },
    );
  }

  // ---------------------------------------------------------------------------
  // STAGE 1: PREFERENCES
  // ---------------------------------------------------------------------------
  Widget _buildStage1Preferences(bool isDesktop) {
    const prefs = SubscriptionPreference.values;
    final vegOnlyCard = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.limeLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.limeDark.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: isDesktop ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.electricLime,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.spa_rounded,
                size: 17, color: AppColors.brandPurple),
          ),
          const SizedBox(width: 10),
          if (isDesktop)
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Vegetarian Only',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkCharcoal,
                  ),
                ),
                Text(
                  'Exclude poultry & egg dishes',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            )
          else
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Vegetarian Only',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                  Text(
                    'Exclude poultry & egg dishes from meal recommendations and auto-fill.',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(width: 10),
          Switch(
            value: _controller.vegOnly,
            activeThumbColor: AppColors.brandPurple,
            onChanged: _controller.setVegOnly,
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isDesktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: _stageTitle(
                  'Step 1 · Nutrition Preference',
                  'Select a curated nutrition focus or build a flexible custom menu.',
                  icon: Icons.tune_rounded,
                  iconBg: AppColors.lavenderLight,
                  iconFg: AppColors.brandPurple,
                ),
              ),
              const SizedBox(width: 16),
              vegOnlyCard,
            ],
          )
        else
          _stageTitle(
            'Step 1 · Nutrition Preference',
            'Select a curated nutrition focus or build a flexible custom menu.',
            icon: Icons.tune_rounded,
            iconBg: AppColors.lavenderLight,
            iconFg: AppColors.brandPurple,
          ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 600 ? 2 : 1;
            const gap = 14.0;
            final cardW = (constraints.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: prefs.map((pref) {
                final selected = _controller.preference == pref;
                final style = _preferenceStyle(pref);
                return SizedBox(
                  width: cardW,
                  child: InkWell(
                    onTap: () => _controller.setPreference(pref),
                    borderRadius: BorderRadius.circular(14),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.lavenderLight.withValues(alpha: 0.6)
                            : AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected
                              ? AppColors.brandPurple
                              : AppColors.borderSubtle,
                          width: selected ? 1.6 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: style.bg,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Icon(style.icon,
                                    size: 18, color: style.fg),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppColors.brandPurple
                                      : style.bg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  pref.badge,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: selected
                                        ? AppColors.electricLime
                                        : style.fg,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 20,
                                color: selected
                                    ? AppColors.brandPurple
                                    : AppColors.textMuted,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            pref.title,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkCharcoal,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            pref.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12,
                              color: AppColors.textMuted,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
        if (!isDesktop) ...[
          const SizedBox(height: 16),
          vegOnlyCard,
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // STAGE 2: TIMINGS
  // ---------------------------------------------------------------------------
  Widget _buildStage2Timings(bool isDesktop) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stageTitle(
          'Step 2 · Meal Periods & Delivery Windows',
          'Enable one or more daily meal periods and pick your preferred delivery slot.',
          icon: Icons.schedule_rounded,
          iconBg: AppColors.coralLight,
          iconFg: AppColors.coralDark,
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 700 ? 3 : 1;
            const gap = 14.0;
            final cardW = (constraints.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: MealPeriod.values.map((period) {
                final enabled = _controller.isPeriodSelected(period);
                final slots = _slotsFor(period);
                final activeSlot = _controller.slotForPeriod(period);
                final pStyle = _periodStyle(period);
                return SizedBox(
                  width: cardW,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: enabled
                          ? AppColors.lavenderLight.withValues(alpha: 0.45)
                          : AppColors.pureWhite,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: enabled
                            ? AppColors.brandPurple
                            : AppColors.borderSubtle,
                        width: enabled ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: () => _controller.toggleMealPeriod(period),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: pStyle.bg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(pStyle.icon,
                                    size: 17, color: pStyle.fg),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  period.title,
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.darkCharcoal,
                                  ),
                                ),
                              ),
                              Icon(
                                enabled
                                    ? Icons.check_box_rounded
                                    : Icons.check_box_outline_blank_rounded,
                                size: 20,
                                color: enabled
                                    ? AppColors.brandPurple
                                    : AppColors.textMuted,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          period.subtitle,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                        if (enabled) ...[
                          const SizedBox(height: 10),
                          const Divider(height: 1),
                          const SizedBox(height: 10),
                          for (final slot in slots) ...[
                            InkWell(
                              onTap: () =>
                                  _controller.selectSlotForPeriod(period, slot),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: activeSlot?.id == slot.id
                                      ? AppColors.brandPurple
                                      : AppColors.pureWhite,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: activeSlot?.id == slot.id
                                        ? AppColors.brandPurple
                                        : AppColors.borderSubtle,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      slot.label,
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: activeSlot?.id == slot.id
                                            ? AppColors.pureWhite
                                            : AppColors.darkCharcoal,
                                      ),
                                    ),
                                    Text(
                                      slot.window,
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 11,
                                        color: activeSlot?.id == slot.id
                                            ? AppColors.pureWhite
                                                .withValues(alpha: 0.85)
                                            : AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // STAGE 3: DATES
  // ---------------------------------------------------------------------------
  Widget _buildStage3Dates(bool isDesktop) {
    final durationChips = [1, 2, 4].map((weeks) {
      final selected = _controller.durationWeeks == weeks;
      return ChoiceChip(
        label: Text('$weeks Week${weeks > 1 ? 's' : ''}'),
        selected: selected,
        onSelected: (_) => _controller.setDurationWeeks(weeks),
      );
    }).toList();

    final durationCard = _buildDatesOptionCard(
      title: 'Plan Duration',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < durationChips.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            durationChips[i],
          ],
        ],
      ),
    );

    final frequencyChips = DeliveryFrequency.values.map((freq) {
      final selected = _controller.frequency == freq;
      return ChoiceChip(
        label: Text(
          '${freq.title} (${freq.shortSubtitle})',
          overflow: TextOverflow.ellipsis,
        ),
        selected: selected,
        onSelected: (_) => _controller.setFrequency(freq),
      );
    }).toList();

    final frequencyCard = _buildDatesOptionCard(
      title: 'Delivery Frequency',
      child: isDesktop
          ? Row(
              children: [
                for (var i = 0; i < frequencyChips.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Flexible(child: frequencyChips[i]),
                ],
              ],
            )
          : Wrap(
              spacing: 8,
              runSpacing: 8,
              children: frequencyChips,
            ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stageTitle(
          'Step 3 · Plan Duration & Delivery Dates',
          'Choose your subscription duration, delivery days, and start date.',
          icon: Icons.calendar_month_rounded,
          iconBg: AppColors.limeLight,
          iconFg: const Color(0xFF5A7A00),
        ),
        const SizedBox(height: 20),
        if (isDesktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IntrinsicWidth(child: durationCard),
              const SizedBox(width: 16),
              Expanded(child: frequencyCard),
            ],
          )
        else ...[
          durationCard,
          const SizedBox(height: 14),
          frequencyCard,
        ],
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Select Start Date',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.darkCharcoal,
              ),
            ),
            Text(
              'Starts ${SubscriptionDraftController.formatFullDate(_controller.startDate)}',
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.brandPurple,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _buildInlineCalendar(isDesktop: isDesktop),
      ],
    );
  }

  Widget _buildDatesOptionCard({
    required String title,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF9FC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.darkCharcoal,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _buildInlineCalendar({required bool isDesktop}) {
    final now = DateTime.now();
    final minDate =
        DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    final maxDate = minDate.add(const Duration(days: 90));

    final firstMonth = DateTime(_calendarMonth.year, _calendarMonth.month, 1);
    final secondMonth =
        DateTime(_calendarMonth.year, _calendarMonth.month + 1, 1);

    final scheduledKeys = _controller.deliveryDates
        .map(SubscriptionDraftController.toDateKey)
        .toSet();
    final startKey =
        SubscriptionDraftController.toDateKey(_controller.startDate);

    final canPrevMonth = _calendarMonth.year > minDate.year ||
        (_calendarMonth.year == minDate.year &&
            _calendarMonth.month > minDate.month);
    final canNextMonth = _calendarMonth.year < maxDate.year ||
        (_calendarMonth.year == maxDate.year &&
            _calendarMonth.month < maxDate.month);

    void goPrev() => setState(() {
          _calendarMonth =
              DateTime(_calendarMonth.year, _calendarMonth.month - 1);
        });
    void goNext() => setState(() {
          _calendarMonth =
              DateTime(_calendarMonth.year, _calendarMonth.month + 1);
        });

    Widget buildMonthPanel({
      required DateTime monthStart,
      required VoidCallback? onPrev,
      required VoidCallback? onNext,
    }) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFFFAF9FC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Column(
          children: [
            Row(
              children: [
                if (onPrev != null)
                  IconButton(
                    onPressed: onPrev,
                    icon: const Icon(Icons.chevron_left_rounded, size: 22),
                    visualDensity: VisualDensity.compact,
                    color: AppColors.brandPurple,
                  )
                else
                  const SizedBox(width: 36),
                Expanded(
                  child: Text(
                    SubscriptionDraftController.formatMonthYear(monthStart),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandPurple,
                    ),
                  ),
                ),
                if (onNext != null)
                  IconButton(
                    onPressed: onNext,
                    icon: const Icon(Icons.chevron_right_rounded, size: 22),
                    visualDensity: VisualDensity.compact,
                    color: AppColors.brandPurple,
                  )
                else
                  const SizedBox(width: 36),
              ],
            ),
            const SizedBox(height: 12),
            _buildMonthGrid(
              monthStart: monthStart,
              minDate: minDate,
              maxDate: maxDate,
              startKey: startKey,
              scheduledKeys: scheduledKeys,
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isDesktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: buildMonthPanel(
                  monthStart: firstMonth,
                  onPrev: canPrevMonth ? goPrev : null,
                  onNext: null,
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: buildMonthPanel(
                  monthStart: secondMonth,
                  onPrev: null,
                  onNext: canNextMonth ? goNext : null,
                ),
              ),
            ],
          )
        else
          buildMonthPanel(
            monthStart: firstMonth,
            onPrev: canPrevMonth ? goPrev : null,
            onNext: canNextMonth ? goNext : null,
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            _calendarLegendDot(AppColors.brandPurple, 'Start Date'),
            const SizedBox(width: 18),
            _calendarLegendDot(AppColors.limeDark, 'Delivery Date'),
          ],
        ),
      ],
    );
  }

  Widget _calendarLegendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 11,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildMonthGrid({
    required DateTime monthStart,
    required DateTime minDate,
    required DateTime maxDate,
    required String startKey,
    required Set<String> scheduledKeys,
  }) {
    final daysInMonth =
        DateTime(monthStart.year, monthStart.month + 1, 0).day;
    final leadingEmpty = monthStart.weekday - 1;
    final totalCells = leadingEmpty + daysInMonth;
    final rowCount = (totalCells / 7).ceil();
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return Column(
      children: [
        Row(
          children: [
            for (var c = 0; c < 7; c++) ...[
              if (c > 0) const SizedBox(width: 6),
              Expanded(
                child: Center(
                  child: Text(
                    weekdays[c],
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        for (var r = 0; r < rowCount; r++) ...[
          if (r > 0) const SizedBox(height: 6),
          Row(
            children: [
              for (var c = 0; c < 7; c++) ...[
                if (c > 0) const SizedBox(width: 6),
                Expanded(
                  child: Builder(
                    builder: (_) {
                      final idx = r * 7 + c;
                      if (idx < leadingEmpty || idx >= totalCells) {
                        return const SizedBox(height: 40);
                      }
                      final dayNum = idx - leadingEmpty + 1;
                      final date =
                          DateTime(monthStart.year, monthStart.month, dayNum);
                      final disabled =
                          date.isBefore(minDate) || date.isAfter(maxDate);
                      final key = SubscriptionDraftController.toDateKey(date);
                      final isStart = key == startKey;
                      final isScheduled = scheduledKeys.contains(key);

                      return InkWell(
                        onTap: disabled
                            ? null
                            : () => _controller.selectCalendarStartDate(date),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          height: 40,
                          decoration: BoxDecoration(
                            color: isStart
                                ? AppColors.brandPurple
                                : (isScheduled
                                    ? AppColors.limeLight
                                    : AppColors.pureWhite),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isStart
                                  ? AppColors.brandPurple
                                  : (isScheduled
                                      ? AppColors.limeDark
                                      : AppColors.borderSubtle
                                          .withValues(alpha: 0.6)),
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '$dayNum',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13.5,
                                fontWeight: isStart || isScheduled
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: disabled
                                    ? AppColors.textMuted
                                        .withValues(alpha: 0.35)
                                    : (isStart
                                        ? AppColors.pureWhite
                                        : AppColors.darkCharcoal),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildDatePreviewBox(List<DateTime> dates) {
    final byMonth = <String, List<DateTime>>{};
    for (final d in dates) {
      final label = SubscriptionDraftController.formatMonthYear(d);
      byMonth.putIfAbsent(label, () => []).add(d);
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF9FC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _summaryRow(
            'Start Date',
            SubscriptionDraftController.formatFullDate(_controller.startDate),
          ),
          _summaryRow(
            'End Date',
            SubscriptionDraftController.formatFullDate(_controller.endDate),
          ),
          _summaryRow(
            'Plan',
            '${_controller.durationWeeks} Week${_controller.durationWeeks > 1 ? 's' : ''} · ${_controller.frequency.shortSubtitle}',
          ),
          const Divider(height: 20),
          for (final entry in byMonth.entries) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                entry.key,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brandPurple,
                ),
              ),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: entry.value.map((d) {
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Text(
                    SubscriptionDraftController.formatShortDate(d),
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // STAGE 4: MEALS PLANNER
  // ---------------------------------------------------------------------------
  Widget _buildStage4Meals(WebsiteAppStore store, bool isDesktop) {
    final weekDates = _controller.datesForWeek(_controller.activeWeekIndex);
    final activeDateKey = _controller.activeDateKey;
    final activePeriod = _controller.activeMealPeriod;
    final slotItems = _controller.itemsForSlot(activeDateKey, activePeriod);

    final filteredCatalog = store.products.where((p) {
      if (_controller.vegOnly && !p.isVeg) return false;
      if (_mealCategoryFilter == 'SALADS') {
        return p.category == 'SALADS' || p.category == 'BOWLS';
      }
      if (_mealCategoryFilter == 'BEVERAGES') {
        return p.category == 'BEVERAGES';
      }
      if (_mealCategoryFilter == 'SANDWICHES') {
        return p.category == 'SANDWICHES';
      }
      return p.category == 'SALADS' ||
          p.category == 'BOWLS' ||
          p.category == 'BEVERAGES' ||
          p.category == 'SANDWICHES';
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _stageTitle(
              'Step 4 · Weekly Meal Planner',
              'Assign bowls, beverages, or custom BYOS salads to each delivery slot.',
              icon: Icons.restaurant_menu_rounded,
              iconBg: AppColors.lavenderLight,
              iconFg: AppColors.brandPurple,
            ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    _controller.autoFillSlots(
                      catalog: store.products,
                      currentWeekOnly: true,
                    );
                  },
                  icon: const Icon(Icons.auto_fix_high_rounded, size: 15),
                  label: const Text('Auto-Fill Week'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.brandPurple,
                    side: const BorderSide(color: AppColors.selectedBorder),
                  ),
                ),
                FilledButton.icon(
                  onPressed: _openByosForActiveSlot,
                  icon: const Icon(Icons.tune_rounded, size: 15),
                  label: const Text('Custom BYOS'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.coralDark,
                    foregroundColor: AppColors.pureWhite,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Week tabs
        if (_controller.totalWeeks > 1) ...[
          Wrap(
            spacing: 8,
            children: List.generate(_controller.totalWeeks, (w) {
              return ChoiceChip(
                label: Text('Week ${w + 1}'),
                selected: _controller.activeWeekIndex == w,
                onSelected: (_) => _controller.setActiveCursor(weekIndex: w),
              );
            }),
          ),
          const SizedBox(height: 10),
        ],
        // Day chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: weekDates.map((d) {
              final key = SubscriptionDraftController.toDateKey(d);
              final selected = key == activeDateKey;
              final skipped = _controller.isDateSkipped(key);
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(
                    skipped
                        ? '${SubscriptionDraftController.formatShortDate(d)} (Skipped)'
                        : SubscriptionDraftController.formatShortDate(d),
                  ),
                  selected: selected,
                  onSelected: (_) => _controller.setActiveCursor(dateKey: key),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        // Period pills + skip date toggle
        Row(
          children: [
            Wrap(
              spacing: 6,
              children: _controller.selectedPeriods.map((p) {
                return ChoiceChip(
                  label: Text(p.title),
                  selected: p == activePeriod,
                  onSelected: (_) => _controller.setActiveCursor(period: p),
                );
              }).toList(),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () => _controller.toggleSkipDate(activeDateKey),
              icon: Icon(
                _controller.isDateSkipped(activeDateKey)
                    ? Icons.restore_rounded
                    : Icons.event_busy_rounded,
                size: 16,
              ),
              label: Text(
                _controller.isDateSkipped(activeDateKey)
                    ? 'Restore Day'
                    : 'Skip Day',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Assigned items in active slot
        if (slotItems.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.lavenderLight.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.selectedBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Assigned to ${activePeriod.title} ($activeDateKey)',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandPurple,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: slotItems.map((it) {
                    return Chip(
                      label: Text('${it.quantity}× ${it.name} · ₹${it.lineTotal.toStringAsFixed(0)}'),
                      deleteIcon: const Icon(Icons.remove_circle_outline, size: 16),
                      onDeleted: () => _controller.decrementOrRemoveSlotItem(
                        activeDateKey,
                        activePeriod,
                        it.itemId,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        // Category filter
        Wrap(
          spacing: 8,
          children: [
            for (final entry in const [
              ('ALL', 'All Menu'),
              ('SALADS', 'Salads'),
              ('BEVERAGES', 'Beverages'),
              ('SANDWICHES', 'Sandwiches'),
            ])
              ChoiceChip(
                label: Text(entry.$2),
                selected: _mealCategoryFilter == entry.$1,
                onSelected: (_) =>
                    setState(() => _mealCategoryFilter = entry.$1),
              ),
          ],
        ),
        const SizedBox(height: 12),
        // Compact catalog grid
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 700
                ? 3
                : (constraints.maxWidth >= 460 ? 2 : 1);
            const gap = 10.0;
            final cardW = (constraints.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: filteredCatalog.map((prod) {
                return SizedBox(
                  width: cardW,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 52,
                            height: 52,
                            child: prod.imagePath.isNotEmpty
                                ? SaladovaImage.asset(
                                    prod.imagePath,
                                    fit: BoxFit.cover,
                                  )
                                : const Icon(Icons.eco_outlined,
                                    color: AppColors.textMuted),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                prod.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.darkCharcoal,
                                ),
                              ),
                              Text(
                                '₹${prod.price.toStringAsFixed(0)} · ${prod.calories} kcal',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Add to slot',
                          onPressed: () => _controller.addProductToSlot(
                            activeDateKey,
                            activePeriod,
                            prod,
                          ),
                          icon: const Icon(
                            Icons.add_circle_rounded,
                            color: AppColors.brandPurple,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // STAGE 5: SUMMARY
  // ---------------------------------------------------------------------------
  Widget _buildStage5Summary() {
    final dates = _controller.deliveryDates;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stageTitle(
          'Step 5 · Schedule Review',
          'Review every scheduled delivery day and edit any meal slot before checkout.',
          icon: Icons.fact_check_rounded,
          iconBg: AppColors.limeLight,
          iconFg: const Color(0xFF5A7A00),
        ),
        const SizedBox(height: 18),
        for (final d in dates) ...[
          Builder(
            builder: (context) {
              final dateKey = SubscriptionDraftController.toDateKey(d);
              final skipped = _controller.isDateSkipped(dateKey);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: skipped ? const Color(0xFFF7F7F8) : AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          SubscriptionDraftController.formatFullDate(d),
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: skipped
                                ? AppColors.textMuted
                                : AppColors.darkCharcoal,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => _controller.toggleSkipDate(dateKey),
                          child: Text(skipped ? 'Restore' : 'Skip Day'),
                        ),
                      ],
                    ),
                    if (!skipped)
                      for (final period in _controller.selectedPeriods) ...[
                        const Divider(height: 10),
                        Row(
                          children: [
                            SizedBox(
                              width: 90,
                              child: Text(
                                period.title,
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Builder(
                                builder: (_) {
                                  final items =
                                      _controller.itemsForSlot(dateKey, period);
                                  if (items.isEmpty) {
                                    return const Text(
                                      'No meal assigned',
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 12,
                                        color: AppColors.textMuted,
                                      ),
                                    );
                                  }
                                  return Text(
                                    items
                                        .map((i) => '${i.quantity}× ${i.name}')
                                        .join(', '),
                                    style: const TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.darkCharcoal,
                                    ),
                                  );
                                },
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  _controller.editSlotInPlanner(d, period),
                              child: const Text('Edit'),
                            ),
                          ],
                        ),
                      ],
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // STAGE 6: CHECKOUT
  // ---------------------------------------------------------------------------
  Widget _buildStage6Checkout(WebsiteAppStore store, bool isDesktop) {
    final addresses = store.savedAddresses;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stageTitle(
          'Step 6 · Delivery & Confirmation',
          'Confirm your delivery address, contact details, and promo code.',
          icon: Icons.shopping_bag_rounded,
          iconBg: AppColors.coralLight,
          iconFg: AppColors.coralDark,
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Delivery Address',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.darkCharcoal,
              ),
            ),
            TextButton.icon(
              onPressed: () =>
                  setState(() => _showAddAddressForm = !_showAddAddressForm),
              icon: Icon(
                _showAddAddressForm
                    ? Icons.close_rounded
                    : Icons.add_location_alt_outlined,
                size: 16,
              ),
              label: Text(
                _showAddAddressForm ? 'Cancel' : 'Add New Address',
              ),
            ),
          ],
        ),
        if (_showAddAddressForm) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF9FC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.selectedBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _addrFlatCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Flat / House / Building',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _addrAreaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Street / Locality',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _addrCityCtrl,
                        decoration: const InputDecoration(
                          labelText: 'City',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _addrPinCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Pincode',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _saveInlineAddress,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.brandPurple,
                    ),
                    child: const Text('Save Address'),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        if (addresses.isEmpty)
          const Text(
            'No saved addresses yet. Add a delivery address to continue.',
            style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          )
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: addresses.map((addr) {
              final selected = _controller.selectedAddress?['id'] == addr['id'];
              final line = [addr['line1'], addr['area'], addr['city']]
                  .where((v) => v != null && v.toString().trim().isNotEmpty)
                  .join(', ');
              return InkWell(
                onTap: () => _controller.selectAddress(addr),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: isDesktop ? 320 : double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.lavenderLight
                        : AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected
                          ? AppColors.brandPurple
                          : AppColors.borderSubtle,
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (addr['label'] ?? 'Address').toString(),
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        line,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Receiver Name',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Contact Phone',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _instructionsController,
          decoration: const InputDecoration(
            labelText: 'Delivery Instructions (Optional)',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _couponController,
                decoration: InputDecoration(
                  labelText: 'Promo Code',
                  errorText: _couponError,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton(
              onPressed: _applyingCoupon ? null : _applyCoupon,
              child: Text(_applyingCoupon ? 'Applying...' : 'Apply'),
            ),
          ],
        ),
        if (_submitMessage != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _submitSuccess
                  ? const Color(0xFFEAF7EE)
                  : const Color(0xFFFDECEC),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _submitMessage!,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _submitSuccess
                    ? const Color(0xFF1F6E3D)
                    : AppColors.coral,
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // STICKY SUMMARY RAIL
  // ---------------------------------------------------------------------------
  Widget _buildStickySummaryRail() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: _cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.lavenderLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              children: [
                Icon(Icons.receipt_long_rounded,
                    size: 18, color: AppColors.brandPurple),
                SizedBox(width: 8),
                Text(
                  'Plan Summary',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandPurple,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _summaryRow('Preference', _controller.preference.title),
          _summaryRow(
            'Meal Periods',
            _controller.selectedPeriods.map((p) => p.title).join(', '),
          ),
          _summaryRow(
            'Duration',
            '${_controller.durationWeeks} Week${_controller.durationWeeks > 1 ? 's' : ''} (${_controller.frequency.shortSubtitle})',
          ),
          _summaryRow(
            'Dates',
            '${SubscriptionDraftController.formatShortDate(_controller.startDate)} – ${SubscriptionDraftController.formatShortDate(_controller.endDate)}',
          ),
          _summaryRow(
            'Assigned Meals',
            '${_controller.assignedSlotCount} slot(s) · ${_controller.totalMealItemUnits} item(s)',
          ),
          const SizedBox(height: 10),
          _buildDatePreviewBox(_controller.deliveryDates),
          const Divider(height: 22),
          _summaryRow(
              'Items Subtotal', '₹${_controller.itemTotal.toStringAsFixed(2)}'),
          _summaryRow('Packaging (₹15/day)',
              '₹${_controller.packagingCharges.toStringAsFixed(2)}'),
          _summaryRow('Delivery',
              '₹${_controller.deliveryCharges.toStringAsFixed(2)}'),
          if (_controller.couponDiscount > 0)
            _summaryRow(
              'Promo (${_controller.appliedCouponCode})',
              '-₹${_controller.couponDiscount.toStringAsFixed(2)}',
            ),
          _summaryRow(
              'GST (5%)', '₹${_controller.taxAmount.toStringAsFixed(2)}'),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Payable',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkCharcoal,
                ),
              ),
              Text(
                '₹${_controller.grandTotal.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandPurple,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavigationBar(double horizontalPad) {
    final stage = _controller.currentStage;
    final isCheckout = stage == 5;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: horizontalPad, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        border: const Border(top: BorderSide(color: AppColors.borderSubtle)),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkCharcoal.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Row(
            children: [
              if (stage > 0)
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: () => _controller.goToStage(stage - 1),
                    icon: const Icon(Icons.arrow_back_rounded, size: 17),
                    label: const Text(
                      'Back',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                )
              else
                Text(
                  'Step 1 of ${_stages.length} · ${_stages[stage].title}',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
              const Spacer(),
              SizedBox(
                height: 48,
                width: 240,
                child: FilledButton(
                  onPressed: isCheckout
                      ? (_submitting ? null : _submitSubscription)
                      : (_canProceedCurrentStage
                          ? () => _controller.goToStage(stage + 1)
                          : null),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.brandPurple,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    isCheckout
                        ? (_submitting
                            ? 'Confirming...'
                            : 'Confirm Subscription')
                        : (stage >= 3 ? 'Continue →' : 'Next →'),
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12.5,
                color: AppColors.textMuted,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.darkCharcoal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stageTitle(
    String title,
    String subtitle, {
    IconData icon = Icons.spa_rounded,
    Color iconBg = AppColors.lavenderLight,
    Color iconFg = AppColors.brandPurple,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: iconFg),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 17.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkCharcoal,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12.5,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
