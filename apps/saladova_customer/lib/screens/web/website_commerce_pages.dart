import 'package:flutter/material.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../services/website_app_store.dart';
import '../../widgets/web/website_cart_drawer.dart';
import '../../widgets/web/website_page_shell.dart';

/// Dedicated Website Cart Page (`/cart`).
/// Reuses the Mobile-App-synced SALADOVA Cart presentation (`WebsiteMobileSyncedCartView`)
/// scaled cleanly inside a spacious centered card container.
class WebsiteCartPage extends StatelessWidget {
  const WebsiteCartPage({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 680;
    final horizontalPad = width >= 960 ? 64.0 : (width >= 640 ? 32.0 : 16.0);

    return WebsitePageShell(
      breadcrumbs: const [WebsiteBreadcrumbItem(label: 'Your Fresh Bag')],
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPad,
          vertical: isDesktop ? 44 : 24,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.pureWhite,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFECE7F4)),
                boxShadow: AppShadows.sm,
              ),
              clipBehavior: Clip.antiAlias,
              child: WebsiteMobileSyncedCartView(
                isDesktop: isDesktop,
                embedInScrollPage: true,
                onContinueShopping: () =>
                    Navigator.of(context).pushNamed('/salads'),
                onExploreMenu: () =>
                    Navigator.of(context).pushNamed('/salads'),
                onProceedToCheckout: () =>
                    Navigator.of(context).pushNamed('/checkout'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _SummaryLine(this.label, this.value, {this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              color: AppColors.textMuted,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: highlight
                  ? const Color(0xFF0F8A43)
                  : AppColors.darkCharcoal,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dedicated Website Checkout Page (`/checkout`).
/// Uses existing address validation, delivery slot/deliver-now rules, payment options,
/// and backend `/orders/create` submission without fabricating success.
class WebsiteCheckoutPage extends StatefulWidget {
  const WebsiteCheckoutPage({super.key});

  @override
  State<WebsiteCheckoutPage> createState() => _WebsiteCheckoutPageState();
}

class _WebsiteCheckoutPageState extends State<WebsiteCheckoutPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _instructionsController = TextEditingController();

  String _deliveryPreference = 'DELIVER_NOW';
  String _selectedPayment = 'UPI';
  bool _isLoadingDelivery = true;
  bool _deliverNowAvailable = false;
  String? _deliverNowReason;
  String _deliverNowDate = '';
  Map<String, dynamic>? _earliestSlot;
  List<Map<String, dynamic>> _availableDates = [];
  String? _selectedScheduleDate;
  List<Map<String, dynamic>> _scheduledSlots = [];
  String? _selectedScheduleSlotId;

  bool _isSubmitting = false;
  String? _errorBanner;
  Map<String, dynamic>? _placedOrder;
  bool _fieldsInitialized = false;

  @override
  void initState() {
    super.initState();
    _loadDeliveryOptions();
  }

  void _syncCustomerFields(WebsiteAppStore store) {
    if (_fieldsInitialized) return;
    final profile = store.sessionManager.profile;
    final addr = store.selectedDeliveryAddress;
    if (profile != null || addr != null) {
      _fieldsInitialized = true;
      _nameController.text =
          (addr?['receiverName']?.toString().trim().isNotEmpty == true)
              ? addr!['receiverName'].toString()
              : (profile?.fullName ?? '');
      _phoneController.text =
          (addr?['contactPhone']?.toString().trim().isNotEmpty == true)
              ? addr!['contactPhone'].toString()
              : (profile?.phone ?? '');
    }
  }

  Future<void> _loadDeliveryOptions({String? targetDate}) async {
    setState(() => _isLoadingDelivery = true);
    final api = WebsiteAppStore.instance.apiClient;
    try {
      final options = await api.getOrderDeliveryOptions(date: targetDate);
      if (!mounted) return;
      final deliverNow = (options['deliverNow'] as Map<String, dynamic>?) ?? {};
      final scheduled =
          (options['scheduledDelivery'] as Map<String, dynamic>?) ?? {};
      final availNow = deliverNow['isAvailable'] == true &&
          deliverNow['earliestSlot'] is Map<String, dynamic>;
      final rawDates = (scheduled['availableDates'] as List<dynamic>?) ?? [];
      final parsedDates = rawDates.whereType<Map<String, dynamic>>().toList();
      final selDate = scheduled['selectedDate']?.toString() ??
          (parsedDates.isNotEmpty
              ? parsedDates.first['date']?.toString()
              : null);
      final rawSlots = (scheduled['slots'] as List<dynamic>?) ?? [];
      final parsedSlots = rawSlots.whereType<Map<String, dynamic>>().toList();
      String? nextSlotId = _selectedScheduleSlotId;
      if (!parsedSlots.any(
          (s) => s['id']?.toString() == nextSlotId && s['isSelectable'] == true)) {
        nextSlotId = parsedSlots
            .firstWhere((s) => s['isSelectable'] == true,
                orElse: () => <String, dynamic>{})['id']
            ?.toString();
      }
      setState(() {
        _isLoadingDelivery = false;
        _deliverNowAvailable = availNow;
        _deliverNowReason = deliverNow['reason']?.toString();
        _deliverNowDate = deliverNow['deliveryDate']?.toString() ?? '';
        _earliestSlot = deliverNow['earliestSlot'] as Map<String, dynamic>?;
        _availableDates = parsedDates;
        _selectedScheduleDate = selDate;
        _scheduledSlots = parsedSlots;
        _selectedScheduleSlotId = nextSlotId;
        if (!availNow && _deliveryPreference == 'DELIVER_NOW') {
          _deliveryPreference = 'SCHEDULED';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingDelivery = false;
        _deliverNowAvailable = false;
        _deliverNowReason =
            'Unable to verify live delivery slots. Please retry.';
      });
    }
  }

  bool get _hasValidSlot {
    if (_isLoadingDelivery) return false;
    if (_deliveryPreference == 'DELIVER_NOW') {
      return _deliverNowAvailable &&
          _earliestSlot != null &&
          _deliverNowDate.isNotEmpty;
    }
    return _selectedScheduleDate != null &&
        _selectedScheduleSlotId != null &&
        _scheduledSlots.any((s) =>
            s['id']?.toString() == _selectedScheduleSlotId &&
            s['isSelectable'] == true);
  }

  Future<void> _submitOrder(WebsiteAppStore store) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final addr = store.selectedDeliveryAddress;
    if (addr == null) {
      setState(() => _errorBanner = 'Please add or select a delivery address.');
      return;
    }
    if (!store.isDeliveryEligible) {
      setState(() => _errorBanner = store.deliveryEligibilityMessage);
      return;
    }
    if (!_hasValidSlot) {
      setState(() => _errorBanner = 'Please select an available delivery slot.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorBanner = null;
    });

    final deliveryDate = _deliveryPreference == 'DELIVER_NOW'
        ? _deliverNowDate
        : _selectedScheduleDate;
    final deliverySlotId = _deliveryPreference == 'DELIVER_NOW'
        ? _earliestSlot!['id'].toString()
        : _selectedScheduleSlotId!;

    final addrLine = [
      addr['flatHouse'],
      addr['streetLandmark'],
      addr['area'],
      addr['city'],
    ].where((s) => s != null && s.toString().trim().isNotEmpty).join(', ');

    try {
      final payload = {
        'customerName': _nameController.text.trim(),
        'customerPhone': _phoneController.text.trim(),
        'customerAddress': addrLine,
        'pincode': (addr['postalCode'] ?? '').toString(),
        'latitude': (addr['latitude'] as num?)?.toDouble() ?? 13.0298,
        'longitude': (addr['longitude'] as num?)?.toDouble() ?? 77.6599,
        'deliveryPreference': _deliveryPreference,
        'deliveryDate': deliveryDate,
        'deliverySlotId': deliverySlotId,
        if (_instructionsController.text.trim().isNotEmpty)
          'deliveryInstructions': _instructionsController.text.trim(),
        'paymentMethod': _selectedPayment,
        'couponCode': store.appliedCouponCode,
        'idempotencyKey': 'WEB-${DateTime.now().millisecondsSinceEpoch}',
        'items': store.cartItems
            .map((it) => {
                  if (!it.isByos) 'productId': it.id,
                  'name': it.name,
                  'quantity': it.quantity,
                  'unitPrice': it.price,
                  if (it.isByos && it.byosSummary != null)
                    'customConfiguration': it.byosSummary
                  else if (!it.isByos &&
                      it.subtitle != null &&
                      it.subtitle!.trim().isNotEmpty)
                    'customConfiguration': {
                      'packSizeLabel': it.subtitle!.trim(),
                    },
                })
            .toList(),
      };

      final response = await store.apiClient.createOrder(payload);
      if (!mounted) return;
      if (response['success'] == true && response['order'] != null) {
        final order = response['order'] as Map<String, dynamic>;
        store.clearCart();
        setState(() {
          _isSubmitting = false;
          _placedOrder = order;
        });
      } else {
        setState(() {
          _isSubmitting = false;
          _errorBanner = response['message']?.toString() ??
              'Order could not be placed. Please verify your selection.';
        });
      }
    } on SaladovaApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorBanner = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorBanner = 'Unable to complete checkout: $e';
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _instructionsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([store, store.sessionManager]),
      builder: (ctx, _) {
        _syncCustomerFields(store);
        final width = MediaQuery.sizeOf(ctx).width;
        final isDesktop = width >= 960;
        final horizontalPad = isDesktop ? 64.0 : (width >= 640 ? 32.0 : 20.0);

        return WebsitePageShell(
          breadcrumbs: const [
            WebsiteBreadcrumbItem(label: 'Your Fresh Bag', route: '/cart'),
            WebsiteBreadcrumbItem(label: 'Checkout'),
          ],
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: isDesktop ? 48 : 28,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1240),
                child: _buildBody(ctx, store, isDesktop),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(
      BuildContext context, WebsiteAppStore store, bool isDesktop) {
    if (!store.sessionRestored) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 80),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.brandPurple),
        ),
      );
    }

    if (_placedOrder != null) {
      final ord = _placedOrder!;
      final ordId = (ord['id'] ?? '').toString();
      final ordNum = (ord['orderNumber'] ?? ordId).toString();
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 52),
        decoration: BoxDecoration(
          color: const Color(0xFFFAF8FC),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.selectedBorder),
        ),
        child: Column(
          children: [
            const Icon(Icons.check_circle_rounded,
                size: 64, color: Color(0xFF0F8A43)),
            const SizedBox(height: 18),
            const Text(
              'Order Placed Successfully!',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.darkCharcoal,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Order Reference: $ordNum',
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.brandPurple,
              ),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 14,
              children: [
                if (ordId.isNotEmpty)
                  ElevatedButton(
                    onPressed: () =>
                        Navigator.of(context).pushNamed('/orders/$ordId'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.coral,
                      foregroundColor: AppColors.pureWhite,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'View Order Details →',
                      style: TextStyle(
                          fontFamily: 'Poppins', fontWeight: FontWeight.w700),
                    ),
                  ),
                OutlinedButton(
                  onPressed: () => Navigator.of(context)
                      .pushNamedAndRemoveUntil('/', (r) => false),
                  child: const Text('Return to Home'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (store.cartItems.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 64),
          child: Column(
            children: [
              const Text(
                'Your bag is empty.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkCharcoal,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pushNamed('/salads'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.coral,
                  foregroundColor: AppColors.pureWhite,
                  elevation: 0,
                ),
                child: const Text('Browse Salads'),
              ),
            ],
          ),
        ),
      );
    }

    if (!store.isAuthenticated) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: const Color(0xFFFAF8FC),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Column(
          children: [
            const Icon(Icons.lock_outline_rounded,
                size: 48, color: AppColors.brandPurple),
            const SizedBox(height: 14),
            const Text(
              'Sign In to Complete Checkout',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.darkCharcoal,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Please verify your mobile number via OTP to place your order and manage delivery addresses.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: () =>
                  Navigator.of(context).pushNamed('/login?redirect=/checkout'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.coral,
                foregroundColor: AppColors.pureWhite,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Continue with Phone OTP →',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Form(
      key: _formKey,
      child: isDesktop
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    flex: 7, child: _buildLeftCheckoutForm(context, store)),
                const SizedBox(width: 36),
                Expanded(flex: 5, child: _buildRightSummary(store)),
              ],
            )
          : Column(
              children: [
                _buildLeftCheckoutForm(context, store),
                const SizedBox(height: 24),
                _buildRightSummary(store),
              ],
            ),
    );
  }

  Widget _buildLeftCheckoutForm(BuildContext context, WebsiteAppStore store) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_errorBanner != null)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
            ),
            child: Text(
              _errorBanner!,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13.5,
                color: AppColors.error,
              ),
            ),
          ),

        // 1. Customer Information
        _CheckoutCard(
          title: '1. Customer Details',
          child: Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _nameController,
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: TextFormField(
                  controller: _phoneController,
                  validator: (v) =>
                      (v == null || v.trim().length < 10) ? 'Valid phone required' : null,
                  decoration: const InputDecoration(
                    labelText: 'Mobile Number',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 2. Delivery Address
        _CheckoutCard(
          title: '2. Delivery Address & Eligibility',
          trailing: TextButton(
            onPressed: () =>
                Navigator.of(context).pushNamed('/account/addresses'),
            child: const Text('Manage Addresses →'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (store.savedAddresses.isEmpty)
                const Text(
                  'No saved addresses found. Add an address in your Address Book.',
                  style: TextStyle(color: AppColors.textMuted),
                )
              else
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: store.savedAddresses.map((addr) {
                    final selected =
                        addr['id'] == store.selectedDeliveryAddress?['id'];
                    return InkWell(
                      onTap: () => store.selectDeliveryAddress(addr),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: 280,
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
                            Text(
                              (addr['label'] ?? 'Address').toString(),
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w700,
                                color: AppColors.darkCharcoal,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${addr['flatHouse'] ?? ''}, ${addr['streetLandmark'] ?? ''}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 12),
              Text(
                '${store.kitchenName} • ${store.deliveryEligibilityMessage}',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: store.isDeliveryEligible
                      ? const Color(0xFF0F8A43)
                      : AppColors.error,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 3. Delivery Slots
        _CheckoutCard(
          title: '3. Delivery Timing & Slot',
          child: _isLoadingDelivery
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(color: AppColors.brandPurple),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: Text(
                              _deliverNowAvailable && _earliestSlot != null
                                  ? 'Deliver Now (${_earliestSlot!['startTime']}–${_earliestSlot!['endTime']})'
                                  : 'Deliver Now (${_deliverNowReason ?? 'Unavailable'})',
                            ),
                            selected: _deliveryPreference == 'DELIVER_NOW',
                            onSelected: _deliverNowAvailable
                                ? (_) => setState(
                                    () => _deliveryPreference = 'DELIVER_NOW')
                                : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('Schedule Delivery'),
                            selected: _deliveryPreference == 'SCHEDULED',
                            onSelected: (_) => setState(
                                () => _deliveryPreference = 'SCHEDULED'),
                          ),
                        ),
                      ],
                    ),
                    if (_deliveryPreference == 'SCHEDULED') ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _availableDates.map((d) {
                          final dateStr = d['date'].toString();
                          final selected = dateStr == _selectedScheduleDate;
                          return ChoiceChip(
                            label: Text(dateStr),
                            selected: selected,
                            onSelected: (_) {
                              setState(() => _selectedScheduleDate = dateStr);
                              _loadDeliveryOptions(targetDate: dateStr);
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _scheduledSlots.map((slot) {
                          final id = slot['id'].toString();
                          final ok = slot['isSelectable'] == true;
                          return ChoiceChip(
                            label: Text(
                                '${slot['name']} (${slot['startTime']}–${slot['endTime']})'),
                            selected: id == _selectedScheduleSlotId,
                            onSelected: ok
                                ? (_) => setState(
                                    () => _selectedScheduleSlotId = id)
                                : null,
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: 20),

        // 4. Instructions & Payment Method
        _CheckoutCard(
          title: '4. Payment & Instructions',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final (code, label) in const [
                    ('UPI', 'UPI / Instant Pay'),
                    ('CARD', 'Credit / Debit Card'),
                    ('COD', 'Cash on Delivery'),
                  ])
                    ChoiceChip(
                      label: Text(label),
                      selected: _selectedPayment == code,
                      onSelected: (_) =>
                          setState(() => _selectedPayment = code),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _instructionsController,
                decoration: const InputDecoration(
                  labelText: 'Delivery Instructions (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRightSummary(WebsiteAppStore store) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF9FC),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Order Summary',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.darkCharcoal,
            ),
          ),
          const SizedBox(height: 14),
          for (final item in store.cartItems)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${item.quantity}× ${item.name}',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13.5,
                        color: AppColors.darkCharcoal,
                      ),
                    ),
                  ),
                  Text(
                    '₹${item.total.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: 20, color: AppColors.borderSubtle),
          _SummaryLine('Subtotal', '₹${store.subtotal.toStringAsFixed(2)}'),
          if (store.isPromoApplied)
            _SummaryLine(
              'Discount',
              '-₹${store.effectiveDiscount.toStringAsFixed(2)}',
              highlight: true,
            ),
          _SummaryLine(
            'Delivery',
            store.deliveryFee == 0
                ? 'FREE'
                : '₹${store.deliveryFee.toStringAsFixed(2)}',
            highlight: store.deliveryFee == 0,
          ),
          _SummaryLine('GST (5%)', '₹${store.gst.toStringAsFixed(2)}'),
          const Divider(height: 22, color: AppColors.borderSubtle),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Payable',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '₹${store.grandTotal.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandPurple,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : () => _submitOrder(store),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.coral,
                foregroundColor: AppColors.pureWhite,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: AppColors.pureWhite,
                        strokeWidth: 2.5,
                      ),
                    )
                  : Text(
                      'Place Order • ₹${store.grandTotal.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15.5,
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

class _CheckoutCard extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Widget child;

  const _CheckoutCard({
    required this.title,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkCharcoal,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

/// Dedicated Website Order Details Page (`/orders/:id`).
class WebsiteOrderDetailsPage extends StatefulWidget {
  final String orderId;

  const WebsiteOrderDetailsPage({super.key, required this.orderId});

  @override
  State<WebsiteOrderDetailsPage> createState() =>
      _WebsiteOrderDetailsPageState();
}

class _WebsiteOrderDetailsPageState extends State<WebsiteOrderDetailsPage> {
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _order;
  bool _requestedOnce = false;

  Future<void> _fetchOrder() async {
    if (!WebsiteAppStore.instance.isAuthenticated) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final res = await WebsiteAppStore.instance.apiClient
          .getCustomerOrderById(widget.orderId);
      if (!mounted) return;
      setState(() {
        _order = res;
        _isLoading = false;
      });
    } on SaladovaApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Unable to load order details.';
      });
    }
  }

  double _toDouble(dynamic val) => double.tryParse(val?.toString() ?? '') ?? 0.0;

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([store, store.sessionManager]),
      builder: (ctx, _) {
        if (store.sessionRestored && store.isAuthenticated && !_requestedOnce) {
          _requestedOnce = true;
          WidgetsBinding.instance.addPostFrameCallback((_) => _fetchOrder());
        }

        final width = MediaQuery.sizeOf(ctx).width;
        final isDesktop = width >= 960;
        final horizontalPad = isDesktop ? 64.0 : (width >= 640 ? 32.0 : 20.0);

        return WebsitePageShell(
          breadcrumbs: [
            const WebsiteBreadcrumbItem(
                label: 'Order History', route: '/account/orders'),
            WebsiteBreadcrumbItem(
              label: _order?['orderNumber']?.toString() ?? widget.orderId,
            ),
          ],
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: isDesktop ? 48 : 28,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: !store.sessionRestored
                    ? const Center(
                        child: CircularProgressIndicator(
                            color: AppColors.brandPurple),
                      )
                    : !store.isAuthenticated
                        ? _buildAuthGate(ctx)
                        : _buildOrderContent(ctx),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAuthGate(BuildContext context) {
    return Center(
      child: ElevatedButton(
        onPressed: () => Navigator.of(context)
            .pushNamed('/login?redirect=/orders/${widget.orderId}'),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.coral,
          foregroundColor: AppColors.pureWhite,
          elevation: 0,
        ),
        child: const Text('Sign In to View Order'),
      ),
    );
  }

  Widget _buildOrderContent(BuildContext context) {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 80),
        child: Center(
            child: CircularProgressIndicator(color: AppColors.brandPurple)),
      );
    }
    if (_error != null || _order == null) {
      return Column(
        children: [
          Text(_error ?? 'Order not found.'),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: _fetchOrder, child: const Text('Retry')),
        ],
      );
    }

    final ord = _order!;
    final items = (ord['items'] as List<dynamic>?) ?? const [];
    final addr = ord['deliveryAddress'] as Map<String, dynamic>?;
    final slot = ord['deliverySlot'] as Map<String, dynamic>?;
    final status = (ord['status'] ?? 'RECEIVED').toString().toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Order ${ord['orderNumber'] ?? widget.orderId}',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: AppColors.brandPurple,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.lavenderLight,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                status.replaceAll('_', ' '),
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brandPurple,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _CheckoutCard(
          title: 'Items Ordered',
          child: Column(
            children: [
              for (final it in items.whereType<Map<String, dynamic>>())
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${(_toDouble(it['quantity']).toInt()).clamp(1, 999)}× ${it['itemNameSnapshot'] ?? 'Product'}',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        '₹${_toDouble(it['totalPriceSnapshot']).toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 20, color: AppColors.borderSubtle),
              _SummaryLine('Subtotal',
                  '₹${_toDouble(ord['subtotalAmount']).toStringAsFixed(2)}'),
              if (_toDouble(ord['discountAmount']) > 0)
                _SummaryLine('Discount',
                    '-₹${_toDouble(ord['discountAmount']).toStringAsFixed(2)}',
                    highlight: true),
              _SummaryLine('Delivery Fee',
                  '₹${_toDouble(ord['deliveryFee']).toStringAsFixed(2)}'),
              _SummaryLine('Total Paid',
                  '₹${_toDouble(ord['totalAmount']).toStringAsFixed(2)}'),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (addr != null || slot != null)
          _CheckoutCard(
            title: 'Delivery & Payment Information',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (addr != null)
                  Text(
                    'Address: ${addr['flatHouse'] ?? ''}, ${addr['streetLandmark'] ?? ''} (${addr['postalCode'] ?? ''})',
                    style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                  ),
                if (slot != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Slot: ${slot['name']} (${slot['startTime']} - ${slot['endTime']})',
                    style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  'Payment: ${ord['paymentStatus'] ?? 'PENDING'} (${ord['paymentMethod'] ?? '—'})',
                  style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                ),
              ],
            ),
          ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pushNamed('/account/orders'),
          icon: const Icon(Icons.arrow_back_rounded, size: 18),
          label: const Text('Back to Order History'),
        ),
      ],
    );
  }
}
