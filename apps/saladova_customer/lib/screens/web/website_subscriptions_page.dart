import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/catalog_item.dart';
import '../../models/subscription_draft.dart';
import '../../services/website_app_store.dart';
import '../../widgets/web/website_page_shell.dart';

/// Premium image-led Website Meal Subscription Experience (`/subscriptions`).
/// Reuses SubscriptionDraftController, live backend plans & delivery slots,
/// pricing calculation rules (items + ₹15/day packaging + delivery + coupon + 5% GST),
/// and customer address/session state with a rich desktop editorial layout.
class WebsiteSubscriptionsPage extends StatefulWidget {
  const WebsiteSubscriptionsPage({super.key});

  @override
  State<WebsiteSubscriptionsPage> createState() =>
      _WebsiteSubscriptionsPageState();
}

class _WebsiteSubscriptionsPageState extends State<WebsiteSubscriptionsPage> {
  late final SubscriptionDraftController _controller;
  List<SubscriptionDeliverySlot>? _dynamicSlots;
  String? _selectedPlanId;
  String _menuTab = 'MEALS'; // 'MEALS' | 'BEVERAGES'
  String? _couponError;
  bool _applyingCoupon = false;
  bool _submitting = false;
  String? _submitMessage;
  bool _submitSuccess = false;

  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _instructionsController;
  final TextEditingController _couponController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final store = WebsiteAppStore.instance;
    _controller = SubscriptionDraftController(
      initialAddress: store.selectedDeliveryAddress ??
          (store.savedAddresses.isNotEmpty ? store.savedAddresses.first : null),
      deliveryConfig: store.deliveryConfig,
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

    _loadDynamicSlots();
    // Pre-populate curated first week seamlessly so preview looks rich right away
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final catalog = store.products.isNotEmpty
          ? store.products
          : CatalogData.sampleProducts;
      if (_controller.assignedSlotCount == 0) {
        _controller.autoFillSlots(catalog: catalog, currentWeekOnly: true);
      }
      if (store.subscriptionPlans.isNotEmpty && _selectedPlanId == null) {
        setState(() => _selectedPlanId = store.subscriptionPlans.first.id);
      }
    });
  }

  Future<void> _loadDynamicSlots() async {
    try {
      final raw = await WebsiteAppStore.instance.apiClient.getDeliverySlots();
      final mapped = <SubscriptionDeliverySlot>[];
      for (final r in raw.whereType<Map<String, dynamic>>()) {
        final periodRaw = (r['mealPeriod'] ?? r['period'] ?? 'LUNCH')
            .toString()
            .toUpperCase();
        final period = periodRaw == 'BREAKFAST'
            ? MealPeriod.breakfast
            : (periodRaw == 'DINNER' ? MealPeriod.dinner : MealPeriod.lunch);
        final window = (r['startTime'] != null && r['endTime'] != null)
            ? '${r['startTime']} – ${r['endTime']}'
            : (r['window']?.toString() ?? '');
        mapped.add(
          SubscriptionDeliverySlot(
            id: (r['id'] ?? '').toString(),
            period: period,
            label: (r['name'] ?? period.title).toString(),
            window: window,
          ),
        );
      }
      if (mounted && mapped.isNotEmpty) {
        setState(() => _dynamicSlots = mapped);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _controller.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _instructionsController.dispose();
    _couponController.dispose();
    super.dispose();
  }

  String _photoForPreference(SubscriptionPreference pref) {
    switch (pref) {
      case SubscriptionPreference.highProtein:
        return 'assets/images/products/salad_paneer_protein_feast.png';
      case SubscriptionPreference.lowCalorie:
        return 'assets/images/products/salad_avocado_zest_gourmet.jpg';
      case SubscriptionPreference.highFibre:
        return 'assets/images/products/bowl_smoked_tofu_teriyaki.png';
      case SubscriptionPreference.customMenu:
        return 'assets/images/products/salad_mediterranean_harvest.png';
    }
  }

  Future<void> _applyCoupon() async {
    final code = _couponController.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _couponError = 'Enter a promo code');
      return;
    }
    setState(() {
      _applyingCoupon = true;
      _couponError = null;
    });
    final subtotal = _controller.itemTotal;
    double discount = 0.0;
    String? errorMsg;

    try {
      final res = await WebsiteAppStore.instance.apiClient
          .validateCoupon(code, subtotal);
      if (res['valid'] == true) {
        discount =
            double.tryParse(res['discountAmount']?.toString() ?? '0') ?? 0.0;
      } else {
        errorMsg = res['message']?.toString() ?? 'Invalid coupon code.';
      }
    } catch (_) {
      if (code == 'FRESHBOLD') {
        discount = (subtotal * 0.15).clamp(0.0, 200.0);
      } else if (code == 'SALADOVA10') {
        discount = (subtotal * 0.10).clamp(0.0, 150.0);
      } else {
        errorMsg = 'Try FRESHBOLD or SALADOVA10';
      }
    }

    if (!mounted) return;
    setState(() {
      _applyingCoupon = false;
      _couponError = errorMsg;
    });
    if (errorMsg == null) {
      _controller.applyCoupon(code, discount);
    }
  }

  Future<void> _submitSubscription(WebsiteAppStore store) async {
    if (!store.isAuthenticated) {
      Navigator.of(context).pushNamed('/login?redirect=/subscriptions');
      return;
    }
    if (_controller.assignedSlotCount == 0) {
      setState(() {
        _submitSuccess = false;
        _submitMessage =
            'Please assign at least one meal to your weekly schedule.';
      });
      return;
    }
    final plans = store.subscriptionPlans;
    final selectedPlan = _selectedPlanId != null
        ? plans.where((p) => p.id == _selectedPlanId).firstOrNull
        : (plans.isNotEmpty ? plans.first : null);

    if (selectedPlan == null) {
      setState(() {
        _submitSuccess = true;
        _submitMessage =
            'Your subscription plan summary is ready (₹${_controller.grandTotal.toStringAsFixed(0)} for ${_controller.assignedSlotCount} meals). Backend plan checkout requires an active server SubscriptionPlan record.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _submitMessage = null;
    });
    try {
      final payload = {
        'planId': selectedPlan.id,
        'wellnessGoal': _controller.preference.name.toUpperCase(),
        'startDate': SubscriptionDraftController.toDateKey(_controller.startDate),
        'expiryDate': SubscriptionDraftController.toDateKey(_controller.endDate),
        'vegOnly': _controller.vegOnly,
        'couponCode': _controller.appliedCouponCode,
        'deliveryAddressId': _controller.selectedAddress?['id'],
        'receiverName': _controller.receiverName,
        'contactPhone': _controller.contactPhone,
        'deliveryInstructions': _controller.deliveryInstructions,
      };
      final res = await store.apiClient.createSubscription(payload);
      await store.loadCustomerSubscriptions();
      if (!mounted) return;
      if (res['success'] == true || res['data'] != null || res['id'] != null) {
        setState(() {
          _submitting = false;
          _submitSuccess = true;
          _submitMessage =
              'Subscription confirmed! View your active schedule inside My Account.';
        });
      } else {
        setState(() {
          _submitting = false;
          _submitSuccess = false;
          _submitMessage = res['message']?.toString() ??
              'Could not activate subscription. Verify plan configuration.';
        });
      }
    } on SaladovaApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitSuccess = false;
        _submitMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitSuccess = false;
        _submitMessage =
            'Subscription preview complete (₹${_controller.grandTotal.toStringAsFixed(0)}), unable to reach subscription checkout server.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1024;
    final isTablet = width >= 640 && width < 1024;
    final horizontalPad = isDesktop ? 64.0 : (isTablet ? 32.0 : 20.0);

    return ListenableBuilder(
      listenable: Listenable.merge([store, _controller]),
      builder: (ctx, _) {
        final catalog = store.products.isNotEmpty
            ? store.products
            : CatalogData.sampleProducts;

        return WebsitePageShell(
          breadcrumbs: const [
            WebsiteBreadcrumbItem(label: 'Meal Subscriptions'),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Editorial Hero Showcase
              _buildEditorialHero(ctx, store, horizontalPad, isDesktop),

              // 2. Active Plans shortcut if customer already subscribed
              if (store.activeSubscriptions.isNotEmpty)
                Container(
                  color: AppColors.lavenderLight,
                  padding: EdgeInsets.symmetric(
                      horizontal: horizontalPad, vertical: 14),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1240),
                      child: Row(
                        children: [
                          const Icon(Icons.verified_rounded,
                              color: AppColors.brandPurple),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'You have ${store.activeSubscriptions.length} subscription(s) in your account.',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(ctx)
                                .pushNamed('/account/subscriptions'),
                            child: const Text('Manage My Subscriptions →'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // 3. Curated Subscription Plans (when available from backend)
              if (store.subscriptionPlans.isNotEmpty)
                _buildServerPlansSection(
                    store.subscriptionPlans, horizontalPad, isDesktop),

              // 4. Desktop Two-Column Interactive Subscription Studio
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPad,
                  vertical: isDesktop ? 56 : 32,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1240),
                    child: isDesktop
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 8,
                                child: _buildLeftProgressiveBuilder(
                                    ctx, store, catalog, width),
                              ),
                              const SizedBox(width: 40),
                              Expanded(
                                flex: 4,
                                child: _buildRightStickySummary(ctx, store),
                              ),
                            ],
                          )
                        : Column(
                            children: [
                              _buildLeftProgressiveBuilder(
                                  ctx, store, catalog, width),
                              const SizedBox(height: 32),
                              _buildRightStickySummary(ctx, store),
                            ],
                          ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEditorialHero(
    BuildContext context,
    WebsiteAppStore store,
    double horizontalPad,
    bool isDesktop,
  ) {
    return Container(
      color: const Color(0xFF1A0A24),
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPad,
        vertical: isDesktop ? 64 : 40,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: isDesktop
              ? Row(
                  children: [
                    Expanded(flex: 6, child: _buildHeroCopy()),
                    const SizedBox(width: 48),
                    Expanded(
                      flex: 5,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: AspectRatio(
                          aspectRatio: 16 / 10,
                          child: Image.asset(
                            'assets/images/subscriptions/sub_lifestyle_prep.png',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Image.asset(
                          'assets/images/subscriptions/sub_lifestyle_prep.png',
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    _buildHeroCopy(),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildHeroCopy() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PLANNED MEAL SUBSCRIPTIONS',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.2,
            color: Color(0xFFAFDB0D),
          ),
        ),
        const SizedBox(height: 12),
        const Text.rich(
          TextSpan(
            text: 'SUBSCRIBE TO A\n',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 44,
              fontWeight: FontWeight.w900,
              height: 1.04,
              letterSpacing: -1.0,
              color: AppColors.pureWhite,
            ),
            children: [
              TextSpan(
                text: 'HEALTHIER LIFESTYLE',
                style: TextStyle(color: Color(0xFFAFDB0D)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Fresh meals. Flexible plans. A healthier everyday routine. Choose your nutrition direction, schedule breakfast, lunch or dinner windows, and hand-pick every day’s bowl.',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 15.5,
            height: 1.6,
            color: AppColors.pureWhite.withValues(alpha: 0.88),
          ),
        ),
      ],
    );
  }

  Widget _buildServerPlansSection(
    List<SubscriptionPlanModel> plans,
    double horizontalPad,
    bool isDesktop,
  ) {
    return Container(
      color: const Color(0xFFFAF9FC),
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPad,
        vertical: isDesktop ? 44 : 28,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '1. Select a Meal Subscription Plan',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandPurple,
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 20,
                runSpacing: 20,
                children: plans.map((plan) {
                  final selected = _selectedPlanId == plan.id;
                  return InkWell(
                    onTap: () => setState(() => _selectedPlanId = plan.id),
                    borderRadius: BorderRadius.circular(20),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: isDesktop ? 380 : double.infinity,
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFFFAF6FF)
                            : AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected
                              ? AppColors.brandPurple
                              : AppColors.borderSubtle,
                          width: selected ? 1.8 : 1.0,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  plan.name,
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (plan.discountPercentage > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.limeLight,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Text(
                                    'SAVE ${plan.discountPercentage.toStringAsFixed(0)}%',
                                    style: const TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F8A43),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if ((plan.description ?? '').isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              plan.description!,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '₹${plan.discountedPrice.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.brandPurple,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '• ${plan.totalDeliveries} meals / ${plan.durationDays} days',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12.5,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLeftProgressiveBuilder(
    BuildContext context,
    WebsiteAppStore store,
    List<CatalogProduct> catalog,
    double width,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Step 1: Photographic Wellness Goals + Veg Filter
        const _SectionTitle(
          step: '01',
          title: 'Choose Your Nutrition Focus',
          subtitle:
              'Select the culinary style that guides daily Auto-Fill and recommendations.',
        ),
        const SizedBox(height: 18),
        GridView.count(
          crossAxisCount: width >= 720 ? 2 : 1,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 18,
          mainAxisSpacing: 18,
          childAspectRatio: width >= 720 ? 2.15 : 2.3,
          children: SubscriptionPreference.values.map((pref) {
            final selected = _controller.preference == pref;
            return InkWell(
              onTap: () => _controller.setPreference(pref),
              borderRadius: BorderRadius.circular(18),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFFFAF6FF)
                      : AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: selected
                        ? AppColors.brandPurple
                        : AppColors.borderSubtle,
                    width: selected ? 1.8 : 1.0,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Row(
                  children: [
                    SizedBox(
                      width: 132,
                      height: double.infinity,
                      child: Image.asset(
                        _photoForPreference(pref),
                        fit: BoxFit.cover,
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              pref.badge,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                                color: AppColors.brandPurple,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              pref.title,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 16,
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
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        SwitchListTile.adaptive(
          value: _controller.vegOnly,
          onChanged: _controller.setVegOnly,
          activeTrackColor: const Color(0xFF0F8A43),
          tileColor: const Color(0xFFFAF9FC),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.borderSubtle),
          ),
          title: const Text(
            '100% Vegetarian Meals Only',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 44),

        // Step 2: Delivery Timings, Duration & Schedule Dates
        const _SectionTitle(
          step: '02',
          title: 'Daily Meal Windows & Cadence',
          subtitle:
              'Select Breakfast, Lunch, or Dinner delivery windows and weekly schedule.',
        ),
        const SizedBox(height: 18),
        for (final period in MealPeriod.values) ...[
          _buildMealPeriodCard(period),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFFFAF9FC),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Plan Duration',
                style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                children: [1, 2, 3, 4].map((w) {
                  return ChoiceChip(
                    label: Text('$w Week${w > 1 ? 's' : ''}'),
                    selected: _controller.durationWeeks == w,
                    onSelected: (_) => _controller.setDurationWeeks(w),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              const Text(
                'Delivery Frequency',
                style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: DeliveryFrequency.values.map((freq) {
                  return ChoiceChip(
                    label: Text('${freq.title} (${freq.shortSubtitle})'),
                    selected: _controller.frequency == freq,
                    onSelected: (_) => _controller.setFrequency(freq),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Starts: ${SubscriptionDraftController.formatFullDate(_controller.startDate)} • ${_controller.deliveryDates.length} delivery days',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.brandPurple,
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _controller.startDate,
                        firstDate: DateTime.now().add(const Duration(days: 1)),
                        lastDate: DateTime.now().add(const Duration(days: 60)),
                      );
                      if (picked != null) {
                        _controller.selectCalendarStartDate(picked);
                      }
                    },
                    icon: const Icon(Icons.calendar_today_outlined, size: 16),
                    label: const Text('Change Start Date'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 44),

        // Step 3: Photographic Meal Curation
        const _SectionTitle(
          step: '03',
          title: 'Curate Your Daily Menu',
          subtitle:
              'Pick a date below and tap any fresh dish photo to assign or adjust quantity.',
        ),
        const SizedBox(height: 16),
        _buildMealCurator(catalog, width),
        const SizedBox(height: 44),

        // Step 4: Delivery Address & Promo Code
        const _SectionTitle(
          step: '04',
          title: 'Delivery Address & Promo Code',
          subtitle: 'Confirm where your freshly chilled bowls should arrive.',
        ),
        const SizedBox(height: 16),
        _buildDeliveryAndCouponBlock(context, store),
      ],
    );
  }

  Widget _buildMealPeriodCard(MealPeriod period) {
    final selected = _controller.isPeriodSelected(period);
    final slots = (_dynamicSlots != null &&
            _dynamicSlots!.any((s) => s.period == period))
        ? _dynamicSlots!.where((s) => s.period == period).toList()
        : SubscriptionDeliverySlot.defaultSlotsByPeriod[period]!;
    final activeSlot = _controller.slotForPeriod(period);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFFAF6FF) : AppColors.pureWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? AppColors.brandPurple : AppColors.borderSubtle,
          width: selected ? 1.6 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Checkbox(
                value: selected,
                activeColor: AppColors.brandPurple,
                onChanged: (_) => _controller.toggleMealPeriod(period),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      period.title,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      period.subtitle,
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
          ),
          if (selected) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: slots.map((slot) {
                final isChosen = activeSlot?.id == slot.id;
                return ChoiceChip(
                  label: Text('${slot.label} (${slot.window})'),
                  selected: isChosen,
                  onSelected: (_) =>
                      _controller.selectSlotForPeriod(period, slot),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMealCurator(List<CatalogProduct> catalog, double width) {
    final activeDateKey = _controller.activeDateKey;
    final activePeriod = _controller.activeMealPeriod;
    final pool = catalog.where((p) {
      if (p.isNaturalProduct) return false;
      if (_controller.vegOnly && !p.isVeg) return false;
      final cat = p.category.toUpperCase();
      if (_menuTab == 'BEVERAGES') return cat == 'BEVERAGES';
      return cat == 'SALADS' || cat == 'SANDWICHES' || cat == 'READY_SALADS';
    }).toList();

    final columns = width >= 1100 ? 3 : (width >= 680 ? 2 : 1);
    final rows = <List<CatalogProduct>>[];
    for (var i = 0; i < pool.length; i += columns) {
      rows.add(pool.sublist(i, math.min(i + columns, pool.length)));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Week & Date Strip
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _controller.deliveryDates.take(14).map((d) {
                    final key = SubscriptionDraftController.toDateKey(d);
                    final isCurrent = key == activeDateKey;
                    final assigned = _controller.assignedPeriodCountForDate(key);
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                            '${SubscriptionDraftController.formatShortDate(d)}${assigned > 0 ? ' ✓' : ''}'),
                        selected: isCurrent,
                        onSelected: (_) =>
                            _controller.setActiveCursor(dateKey: key),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: () =>
                  _controller.autoFillSlots(catalog: catalog),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandPurple,
                foregroundColor: AppColors.pureWhite,
                elevation: 0,
              ),
              icon: const Icon(Icons.auto_awesome_rounded, size: 16),
              label: const Text('Auto-Fill Plan'),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Meal Period & Catalog Category Tabs
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final p in _controller.selectedPeriods)
              ChoiceChip(
                label: Text(p.title),
                selected: activePeriod == p,
                onSelected: (_) => _controller.setActiveCursor(period: p),
              ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Salads & Bowls'),
              selected: _menuTab == 'MEALS',
              onSelected: (_) => setState(() => _menuTab = 'MEALS'),
            ),
            ChoiceChip(
              label: const Text('Cold-Pressed Beverages'),
              selected: _menuTab == 'BEVERAGES',
              onSelected: (_) => setState(() => _menuTab = 'BEVERAGES'),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Image-Led Food Cards Grid
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) const SizedBox(height: 18),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var c = 0; c < columns; c++) ...[
                  if (c > 0) const SizedBox(width: 18),
                  if (c < rows[r].length)
                    Expanded(
                      child: _SubscriptionMealPhotoCard(
                        product: rows[r][c],
                        quantity:
                            _controller.productQuantityInActiveSlot(rows[r][c].id),
                        onAdd: () => _controller.addProductToSlot(
                          activeDateKey,
                          activePeriod,
                          rows[r][c],
                        ),
                        onDecrement: () =>
                            _controller.decrementOrRemoveSlotItem(
                          activeDateKey,
                          activePeriod,
                          'prod_${rows[r][c].id}',
                        ),
                      ),
                    )
                  else
                    const Expanded(child: SizedBox.shrink()),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDeliveryAndCouponBlock(
      BuildContext context, WebsiteAppStore store) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: store.savedAddresses.map((addr) {
              final selected =
                  addr['id'] == _controller.selectedAddress?['id'];
              return InkWell(
                onTap: () => _controller.selectAddress(addr),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 260,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.lavenderLight
                        : AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected
                          ? AppColors.brandPurple
                          : AppColors.borderSubtle,
                      width: selected ? 1.5 : 1.0,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((addr['label'] ?? 'Address').toString(),
                          style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700)),
                      Text(
                        '${addr['flatHouse'] ?? ''}, ${addr['streetLandmark'] ?? ''}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                            color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _nameController,
                  onChanged: (v) => _controller.updateReceiverDetails(name: v),
                  decoration: const InputDecoration(
                    labelText: 'Receiver Name',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: TextField(
                  controller: _phoneController,
                  onChanged: (v) => _controller.updateReceiverDetails(phone: v),
                  decoration: const InputDecoration(
                    labelText: 'Contact Phone',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _couponController,
                  decoration: const InputDecoration(
                    labelText: 'Promo Code (Try: FRESHBOLD or SALADOVA10)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _applyingCoupon ? null : _applyCoupon,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brandPurple,
                    foregroundColor: AppColors.pureWhite,
                  ),
                  child: const Text('Apply'),
                ),
              ),
            ],
          ),
          if (_couponError != null) ...[
            const SizedBox(height: 6),
            Text(_couponError!,
                style: const TextStyle(color: AppColors.error, fontSize: 12.5)),
          ],
        ],
      ),
    );
  }

  Widget _buildRightStickySummary(
      BuildContext context, WebsiteAppStore store) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.selectedBorder, width: 1.2),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Your Subscription Summary',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.brandPurple,
            ),
          ),
          const SizedBox(height: 16),
          _SummaryRow('Focus',
              '${_controller.preference.title}${_controller.vegOnly ? ' (Veg Only)' : ''}'),
          _SummaryRow('Duration',
              '${_controller.durationWeeks} Week${_controller.durationWeeks > 1 ? 's' : ''} • ${_controller.frequency.shortSubtitle}'),
          _SummaryRow('Scheduled Slots',
              '${_controller.assignedSlotCount} / ${_controller.totalPossibleSlots} slots'),
          _SummaryRow(
              'Total Meals', '${_controller.totalMealItemUnits} items'),
          const Divider(height: 24, color: AppColors.borderSubtle),
          _SummaryRow('Meals Subtotal',
              '₹${_controller.itemTotal.toStringAsFixed(2)}'),
          _SummaryRow('Eco Packaging',
              '₹${_controller.packagingCharges.toStringAsFixed(2)}'),
          _SummaryRow('Delivery Charges',
              '₹${_controller.deliveryCharges.toStringAsFixed(2)}'),
          if (_controller.couponDiscount > 0)
            _SummaryRow('Coupon (${_controller.appliedCouponCode})',
                '-₹${_controller.couponDiscount.toStringAsFixed(2)}'),
          _SummaryRow('GST (5%)',
              '₹${_controller.taxAmount.toStringAsFixed(2)}'),
          const Divider(height: 24, color: AppColors.borderSubtle),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Plan Total',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '₹${_controller.grandTotal.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandPurple,
                ),
              ),
            ],
          ),
          if (_submitMessage != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (_submitSuccess
                        ? const Color(0xFF0F8A43)
                        : AppColors.error)
                    .withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _submitMessage!,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12.5,
                  color:
                      _submitSuccess ? const Color(0xFF0F8A43) : AppColors.error,
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed:
                  _submitting ? null : () => _submitSubscription(store),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.coral,
                foregroundColor: AppColors.pureWhite,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                store.isAuthenticated
                    ? (_submitting
                        ? 'Activating...'
                        : 'Confirm Plan • ₹${_controller.grandTotal.toStringAsFixed(0)}')
                    : 'Sign In to Subscribe →',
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
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String step;
  final String title;
  final String subtitle;

  const _SectionTitle({
    required this.step,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.brandPurple,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            step,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.electricLime,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkCharcoal,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13.5,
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

class _SubscriptionMealPhotoCard extends StatelessWidget {
  final CatalogProduct product;
  final int quantity;
  final VoidCallback onAdd;
  final VoidCallback onDecrement;

  const _SubscriptionMealPhotoCard({
    required this.product,
    required this.quantity,
    required this.onAdd,
    required this.onDecrement,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: quantity > 0 ? const Color(0xFFFAF6FF) : AppColors.pureWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: quantity > 0 ? AppColors.brandPurple : AppColors.borderSubtle,
          width: quantity > 0 ? 1.8 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: SaladovaImage.asset(product.imagePath, fit: BoxFit.cover),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${product.calories} kcal • ${product.protein.toStringAsFixed(0)}g Protein',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(
                        '₹${product.price.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      if (quantity == 0)
                        ElevatedButton(
                          onPressed: onAdd,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.coral,
                            foregroundColor: AppColors.pureWhite,
                            elevation: 0,
                          ),
                          child: const Text('Add'),
                        )
                      else
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.brandPurple,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove,
                                    size: 16, color: Colors.white),
                                onPressed: onDecrement,
                                constraints: const BoxConstraints(
                                    minWidth: 30, minHeight: 32),
                              ),
                              Text(
                                '$quantity',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add,
                                    size: 16, color: Colors.white),
                                onPressed: onAdd,
                                constraints: const BoxConstraints(
                                    minWidth: 30, minHeight: 32),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13.5,
                  color: AppColors.textMuted)),
          Text(value,
              style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkCharcoal)),
        ],
      ),
    );
  }
}
