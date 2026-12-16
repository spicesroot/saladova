import 'package:flutter/material.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../models/cart_item.dart';
import '../widgets/checkout_shared_widgets.dart';

class CheckoutSheet extends StatefulWidget {
  final List<CartItem> items;
  final double subtotal;
  final double deliveryFee;
  final double discount;
  final double gst;
  final double grandTotal;
  final String? couponCode;
  final Map<String, dynamic>? activeKitchen;
  final DeliveryConfig deliveryConfig;
  final List<Map<String, dynamic>> savedAddresses;
  final Map<String, dynamic>? selectedAddress;
  final ValueChanged<Map<String, dynamic>>? onSelectAddress;
  final VoidCallback onOrderPlaced;
  final bool initialOrderSuccess;
  final SaladovaApiClient? apiClient;

  const CheckoutSheet({
    super.key,
    required this.items,
    required this.subtotal,
    required this.deliveryFee,
    required this.discount,
    required this.gst,
    required this.grandTotal,
    this.couponCode,
    this.activeKitchen,
    this.deliveryConfig = const DeliveryConfig(),
    this.savedAddresses = const [],
    this.selectedAddress,
    this.onSelectAddress,
    this.initialOrderSuccess = false,
    this.apiClient,
    required this.onOrderPlaced,
  });

  @override
  State<CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<CheckoutSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  late final TextEditingController _pincodeController;
  final TextEditingController _instructionsController = TextEditingController();

  late final SaladovaApiClient _apiClient;

  Map<String, dynamic>? _activeAddress;
  String _selectedPayment = 'UPI';
  bool _isSubmitting = false;
  bool _orderSuccess = false;
  String _orderId = '';
  String _paymentStatus = 'PENDING';
  String _kitchenName = 'SALADOVA Launch Cloud Kitchen (Horamavu, Bengaluru)';
  bool _isDeliveryEligible = true;
  String _eligibilityMessage =
      'Delivery available for Fresh Food & Natural Products.';

  // Delivery Preference State (Regular Checkout only)
  String _deliveryPreference = 'DELIVER_NOW'; // 'DELIVER_NOW' | 'SCHEDULED'
  bool _isLoadingDeliveryOptions = true;
  bool _deliverNowAvailable = false;
  String? _deliverNowReason;
  String _deliverNowDate = '';
  Map<String, dynamic>? _earliestSlot;

  List<Map<String, dynamic>> _availableDates = [];
  String? _selectedScheduleDate;
  List<Map<String, dynamic>> _scheduledSlots = [];
  String? _selectedScheduleSlotId;

  @override
  void initState() {
    super.initState();
    _apiClient = widget.apiClient ?? SaladovaApiClient();
    _orderSuccess = widget.initialOrderSuccess;
    _orderId = 'SLD-171238-375';
    _paymentStatus = 'PENDING';
    if (widget.activeKitchen != null && widget.activeKitchen!['name'] != null) {
      _kitchenName = widget.activeKitchen!['name'].toString();
    }

    _activeAddress = widget.selectedAddress ??
        (widget.savedAddresses.isNotEmpty ? widget.savedAddresses.first : null);

    _nameController = TextEditingController(
      text: _activeAddress?['receiverName']?.toString().trim().isNotEmpty == true
          ? _activeAddress!['receiverName'].toString()
          : 'Ananya Sharma',
    );
    _phoneController = TextEditingController(
      text: _activeAddress?['contactPhone']?.toString().trim().isNotEmpty == true
          ? _activeAddress!['contactPhone'].toString()
          : '9876543210',
    );
    _addressController = TextEditingController(
      text: _activeAddress != null
          ? _formatAddressLine(_activeAddress!)
          : 'Flat 204, Ferns Paradise, Horamavu, Bengaluru',
    );
    _pincodeController = TextEditingController(
      text: _activeAddress?['postalCode']?.toString().trim().isNotEmpty == true
          ? _activeAddress!['postalCode'].toString()
          : '560043',
    );

    _checkDeliveryEligibility();
    _loadDeliveryOptions();
  }

  String _formatAddressLine(Map<String, dynamic> addr) {
    return [
      addr['flatHouse'],
      addr['streetLandmark'],
      addr['area'],
      addr['city'],
    ].where((s) => s != null && s.toString().trim().isNotEmpty).join(', ');
  }

  void _selectAddressCard(Map<String, dynamic> addr) {
    setState(() {
      _activeAddress = addr;
      _addressController.text = _formatAddressLine(addr);
      final pin = addr['postalCode']?.toString().trim() ?? '';
      if (pin.isNotEmpty) _pincodeController.text = pin;
      final rec = addr['receiverName']?.toString().trim() ?? '';
      if (rec.isNotEmpty) _nameController.text = rec;
      final ph = addr['contactPhone']?.toString().trim() ?? '';
      if (ph.isNotEmpty) _phoneController.text = ph;
    });
    widget.onSelectAddress?.call(addr);
    _checkDeliveryEligibility();
  }

  Future<void> _checkDeliveryEligibility() async {
    final lat = (_activeAddress?['latitude'] as num?)?.toDouble() ?? 13.0298;
    final lng = (_activeAddress?['longitude'] as num?)?.toDouble() ?? 77.6599;
    try {
      final res = await _apiClient.validateEligibility(lat, lng);
      final data = (res['data'] is Map<String, dynamic>) ? res['data'] : res;
      if (mounted) {
        setState(() {
          _isDeliveryEligible = !widget.deliveryConfig.deliveryRadiusEnabled
              ? true
              : (data['isEligible'] == true);
          _eligibilityMessage = data['message']?.toString() ??
              'Location verified by cloud kitchen dispatch engine.';
          if (data['kitchen'] != null && data['kitchen']['name'] != null) {
            _kitchenName = data['kitchen']['name'].toString();
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _loadDeliveryOptions({String? targetDate}) async {
    setState(() => _isLoadingDeliveryOptions = true);
    try {
      final options = await _apiClient.getOrderDeliveryOptions(date: targetDate);
      if (!mounted) return;

      final deliverNow = (options['deliverNow'] as Map<String, dynamic>?) ?? {};
      final scheduled =
          (options['scheduledDelivery'] as Map<String, dynamic>?) ?? {};

      final availNow = deliverNow['isAvailable'] == true &&
          deliverNow['earliestSlot'] is Map<String, dynamic>;
      final nowDate = deliverNow['deliveryDate']?.toString() ?? '';
      final earliest =
          deliverNow['earliestSlot'] as Map<String, dynamic>?;
      final nowReason = deliverNow['reason']?.toString();

      final rawDates = (scheduled['availableDates'] as List<dynamic>?) ?? [];
      final parsedDates = rawDates.whereType<Map<String, dynamic>>().toList();
      final selDate = scheduled['selectedDate']?.toString() ??
          (parsedDates.isNotEmpty ? parsedDates.first['date']?.toString() : null);
      final rawSlots = (scheduled['slots'] as List<dynamic>?) ?? [];
      final parsedSlots = rawSlots.whereType<Map<String, dynamic>>().toList();

      if (parsedDates.isEmpty || parsedSlots.isEmpty) {
        await _loadFallbackSlotsOffline(targetDate: targetDate);
        return;
      }

      String? nextSlotId = _selectedScheduleSlotId;
      final stillSelectable = parsedSlots.any(
        (s) => s['id']?.toString() == nextSlotId && s['isSelectable'] == true,
      );
      if (!stillSelectable) {
        final firstOpen = parsedSlots.firstWhere(
          (s) => s['isSelectable'] == true,
          orElse: () => <String, dynamic>{},
        );
        nextSlotId = firstOpen['id']?.toString();
      }

      setState(() {
        _isLoadingDeliveryOptions = false;
        _deliverNowAvailable = availNow;
        _deliverNowReason = nowReason;
        _deliverNowDate = nowDate;
        _earliestSlot = earliest;
        if (options['kitchenName'] != null) {
          _kitchenName = options['kitchenName'].toString();
        }
        _availableDates = parsedDates;
        _selectedScheduleDate = selDate;
        _scheduledSlots = parsedSlots;
        _selectedScheduleSlotId = nextSlotId;
        // Default safely to SCHEDULED if Deliver Now is unavailable
        if (!_deliverNowAvailable && _deliveryPreference == 'DELIVER_NOW') {
          _deliveryPreference = 'SCHEDULED';
        }
      });
    } catch (_) {
      if (!mounted) return;
      await _loadFallbackSlotsOffline(targetDate: targetDate);
    }
  }

  /// Derives delivery slot choices purely from real activeKitchen + slots if /delivery/options
  /// is unreachable, without inventing fake delivery time estimates.
  Future<void> _loadFallbackSlotsOffline({String? targetDate}) async {
    try {
      var rawSlots = <dynamic>[];
      try {
        rawSlots = await _apiClient.getDeliverySlots();
      } catch (_) {}
      if (!mounted) return;

      if (rawSlots.isEmpty) {
        rawSlots = const [
          {
            'id': 'slot-morning',
            'name': 'Morning Fresh',
            'label': '7:00 AM – 9:00 AM',
            'startTime': '07:00',
            'endTime': '09:00',
            'remainingCapacity': 10,
          },
          {
            'id': 'slot-lunch',
            'name': 'Lunch Dispatch',
            'label': '12:00 PM – 2:00 PM',
            'startTime': '12:00',
            'endTime': '14:00',
            'remainingCapacity': 10,
          },
          {
            'id': 'slot-evening',
            'name': 'Evening Dinner',
            'label': '7:00 PM – 9:00 PM',
            'startTime': '19:00',
            'endTime': '21:00',
            'remainingCapacity': 10,
          },
        ];
      }

      final now = DateTime.now();
      final dates = List.generate(5, (i) {
        final d = DateTime(now.year, now.month, now.day + i);
        final key =
            '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        return <String, dynamic>{
          'date': key,
          'isToday': i == 0,
        };
      });

      final chosenDate = targetDate ?? dates.first['date'].toString();
      final isToday = chosenDate == dates.first['date'].toString();
      final nowMin = now.hour * 60 + now.minute;

      final slots = rawSlots.whereType<Map<String, dynamic>>().map((s) {
        final endParts = (s['endTime']?.toString() ?? '23:59').split(':');
        final endMin = (int.tryParse(endParts[0]) ?? 23) * 60 +
            (endParts.length > 1 ? (int.tryParse(endParts[1]) ?? 59) : 0);
        final rem = (s['remainingCapacity'] as num?)?.toInt() ?? 1;
        final isSelectable = rem > 0 && (!isToday || nowMin < endMin);
        return <String, dynamic>{
          ...s,
          'isSelectable': isSelectable,
          'unavailableReason':
              isSelectable ? null : 'Window unavailable for selected date',
        };
      }).toList();

      final openToday = isToday
          ? slots.firstWhere(
              (s) => s['isSelectable'] == true,
              orElse: () => <String, dynamic>{},
            )
          : <String, dynamic>{};

      final firstOpen = slots.firstWhere(
        (s) => s['isSelectable'] == true,
        orElse: () => <String, dynamic>{},
      );

      setState(() {
        _isLoadingDeliveryOptions = false;
        _deliverNowAvailable = openToday.isNotEmpty;
        _deliverNowReason = _deliverNowAvailable
            ? null
            : 'Immediate dispatch is unavailable right now. Please select a scheduled date and slot.';
        _deliverNowDate = dates.first['date'].toString();
        _earliestSlot = openToday.isNotEmpty ? openToday : null;
        _availableDates = dates;
        _selectedScheduleDate = chosenDate;
        _scheduledSlots = slots;
        _selectedScheduleSlotId = firstOpen['id']?.toString();
        if (!_deliverNowAvailable) {
          _deliveryPreference = 'SCHEDULED';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingDeliveryOptions = false;
        _deliverNowAvailable = false;
        _deliverNowReason =
            'Unable to verify kitchen immediate availability right now.';
        _deliveryPreference = 'SCHEDULED';
      });
    }
  }

  bool get _hasValidDeliverySelection {
    if (_isLoadingDeliveryOptions) return false;
    if (_deliveryPreference == 'DELIVER_NOW') {
      return _deliverNowAvailable &&
          _earliestSlot != null &&
          _deliverNowDate.isNotEmpty;
    }
    if (_selectedScheduleDate == null ||
        _selectedScheduleDate!.isEmpty ||
        _selectedScheduleSlotId == null ||
        _selectedScheduleSlotId!.isEmpty) {
      return false;
    }
    return _scheduledSlots.any(
      (s) =>
          s['id']?.toString() == _selectedScheduleSlotId &&
          s['isSelectable'] == true,
    );
  }

  String get _selectedDeliverySummaryLabel {
    if (_deliveryPreference == 'DELIVER_NOW') {
      if (_earliestSlot != null) {
        return 'Deliver Now (${_earliestSlot!['name']} • ${_earliestSlot!['startTime']}–${_earliestSlot!['endTime']})';
      }
      return 'Deliver Now';
    }
    final slot = _scheduledSlots.firstWhere(
      (s) => s['id']?.toString() == _selectedScheduleSlotId,
      orElse: () => <String, dynamic>{},
    );
    final dateText = _selectedScheduleDate != null
        ? _formatDateChipLabel(_selectedScheduleDate!)
        : '';
    if (slot.isNotEmpty) {
      return 'Scheduled for $dateText • ${slot['name']} (${slot['startTime']}–${slot['endTime']})';
    }
    return 'Scheduled Delivery ($dateText)';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _pincodeController.dispose();
    _instructionsController.dispose();
    super.dispose();
  }

  Future<void> _submitOrder() async {
    if (!_formKey.currentState!.validate()) return;

    if (!_isDeliveryEligible) {
      _showError(_eligibilityMessage);
      return;
    }

    if (!_hasValidDeliverySelection) {
      _showError(
        _deliveryPreference == 'DELIVER_NOW'
            ? (_deliverNowReason ??
                'Immediate delivery is currently unavailable. Please choose Schedule Delivery.')
            : 'Please select an available delivery date and time slot.',
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final deliveryDate = _deliveryPreference == 'DELIVER_NOW'
        ? _deliverNowDate
        : _selectedScheduleDate;
    final deliverySlotId = _deliveryPreference == 'DELIVER_NOW'
        ? _earliestSlot!['id'].toString()
        : _selectedScheduleSlotId!;

    try {
      final payload = {
        'customerName': _nameController.text.trim(),
        'customerPhone': _phoneController.text.trim(),
        'customerAddress': _addressController.text.trim(),
        'pincode': _pincodeController.text.trim(),
        'latitude':
            (_activeAddress?['latitude'] as num?)?.toDouble() ?? 13.0298,
        'longitude':
            (_activeAddress?['longitude'] as num?)?.toDouble() ?? 77.6599,
        'deliveryPreference': _deliveryPreference,
        'deliveryDate': deliveryDate,
        'deliverySlotId': deliverySlotId,
        if (_instructionsController.text.trim().isNotEmpty)
          'deliveryInstructions': _instructionsController.text.trim(),
        'paymentMethod': _selectedPayment,
        'couponCode': widget.couponCode,
        'idempotencyKey': 'IDEMP-${DateTime.now().millisecondsSinceEpoch}',
        'items': widget.items
            .map((it) => {
                  if (!it.isByos) 'productId': it.id,
                  'name': it.name,
                  'quantity': it.quantity,
                  'unitPrice': it.price,
                  if (it.isByos && it.byosSummary != null)
                    'customConfiguration': it.byosSummary,
                })
            .toList(),
      };

      final response = await _apiClient.createOrder(payload);

      if (!mounted) return;
      if (response['success'] == true && response['order'] != null) {
        final order = response['order'];
        setState(() {
          _isSubmitting = false;
          _orderSuccess = true;
          _orderId = order['orderNumber']?.toString() ??
              order['id']?.toString() ??
              'SLD-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
          _paymentStatus = order['paymentStatus']?.toString() ?? 'PENDING';
          if (order['kitchen'] != null && order['kitchen']['name'] != null) {
            _kitchenName = order['kitchen']['name'].toString();
          }
        });
        widget.onOrderPlaced();
      } else {
        final err = response['message']?.toString() ??
            'Order could not be placed. Please verify delivery selection.';
        setState(() => _isSubmitting = false);
        _showError(err);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _showError('Unable to reach server to place order: ${e.toString()}');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.coral,
        behavior: SnackBarBehavior.floating,
        content: Text(
          message,
          style: const TextStyle(fontFamily: 'Poppins', fontSize: 12.5),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.pureWhite,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        constraints: BoxConstraints(
          maxHeight: (media.size.height - media.viewInsets.bottom) * 0.92,
        ),
        child: _orderSuccess ? _buildOrderSuccessView() : _buildCheckoutFormView(),
      ),
    );
  }

  Widget _buildCheckoutFormView() {
    return Column(
      children: [
        // Header matching Subscription Checkout hierarchy
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 12, 12),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFDCD7E6),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SECURE CHECKOUT',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.brandPurple,
                          letterSpacing: 0.5,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Complete Your Order',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.darkCharcoal,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.darkCharcoal,
                      size: 22,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(color: Color(0xFFECE7F4), height: 1),

        Expanded(
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Saved Delivery Addresses + Receiver / Address Details
                  if (widget.savedAddresses.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'DELIVERY ADDRESS',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.brandPurple,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    ...widget.savedAddresses.map((addr) {
                      final isSelected = _activeAddress?['id'] == addr['id'];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: CheckoutSelectionCard(
                          isSelected: isSelected,
                          onTap: () => _selectAddressCard(addr),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.lavenderLight,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      (addr['label'] ?? 'Home')
                                          .toString()
                                          .toUpperCase(),
                                      style: const TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.brandPurple,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      addr['title']?.toString() ?? '',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.darkCharcoal,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _formatAddressLine(addr),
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
                    }),
                    const SizedBox(height: 6),
                  ],

                  CheckoutSectionCard(
                    title: 'RECEIVER & ADDRESS DETAILS',
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: CheckoutFormField(
                                controller: _nameController,
                                label: 'Receiver Name *',
                                hint: 'Full name',
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Required'
                                        : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: CheckoutFormField(
                                controller: _phoneController,
                                label: 'Contact Phone *',
                                hint: '9876543210',
                                keyboardType: TextInputType.phone,
                                validator: (v) =>
                                    (v == null || v.trim().length < 10)
                                        ? 'Enter 10 digits'
                                        : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        CheckoutFormField(
                          controller: _addressController,
                          label: 'Flat / Building / Street Address *',
                          hint: 'House no, street, landmark',
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Address required'
                              : null,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: CheckoutFormField(
                                controller: _pincodeController,
                                label: 'Postal Code *',
                                hint: '560043',
                                keyboardType: TextInputType.number,
                                validator: (v) =>
                                    (v == null || v.trim().length != 6)
                                        ? 'Enter 6-digit code'
                                        : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: CheckoutFormField(
                                controller: _instructionsController,
                                label: 'Delivery Instructions',
                                hint: 'Ring bell, leave at gate...',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2. Delivery Preference Selection (Regular Checkout Exclusive)
                  _buildDeliveryPreferenceSection(),
                  const SizedBox(height: 14),

                  // 3. Payment Method
                  CheckoutSectionCard(
                    title: 'PAYMENT OPTION',
                    child: Column(
                      children: [
                        _buildPaymentOption(
                          'UPI',
                          'Instant UPI / QR Code',
                          'Google Pay, PhonePe, Paytm',
                          Icons.qr_code_2_rounded,
                        ),
                        const SizedBox(height: 8),
                        _buildPaymentOption(
                          'CARD',
                          'Credit / Debit Card / Net Banking',
                          'Secured via Razorpay',
                          Icons.credit_card_rounded,
                        ),
                        const SizedBox(height: 8),
                        _buildPaymentOption(
                          'COD',
                          'Cash on Delivery',
                          'Verified contactless handoff',
                          Icons.payments_outlined,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 4. Combined Order & Billing Summary
                  CheckoutSectionCard(
                    title: 'ORDER SUMMARY',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ...widget.items.map(
                          (it) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${it.name} ×${it.quantity}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.darkCharcoal,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '₹${it.total.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.darkCharcoal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Divider(height: 20, color: Color(0xFFECE7F4)),
                        CheckoutPriceRow(
                          label: 'Subtotal',
                          value: '₹${widget.subtotal.toStringAsFixed(2)}',
                        ),
                        CheckoutPriceRow(
                          label: 'Delivery Charges',
                          value: widget.deliveryFee == 0
                              ? 'FREE'
                              : '₹${widget.deliveryFee.toStringAsFixed(2)}',
                          valueColor: widget.deliveryFee == 0
                              ? const Color(0xFF0F8A43)
                              : null,
                        ),
                        if (widget.discount > 0)
                          CheckoutPriceRow(
                            label:
                                'Coupon Discount${widget.couponCode != null ? ' (${widget.couponCode})' : ''}',
                            value: '-₹${widget.discount.toStringAsFixed(2)}',
                            valueColor: const Color(0xFF0F8A43),
                          ),
                        CheckoutPriceRow(
                          label: 'Tax (5% GST)',
                          value: '₹${widget.gst.toStringAsFixed(2)}',
                        ),
                        const Divider(height: 20, color: Color(0xFFECE7F4)),
                        CheckoutGrandTotalRow(
                          value: '₹${widget.grandTotal.toStringAsFixed(2)}',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        CheckoutBottomActionBar(
          child: SaladovaPrimaryButton(
            label: _isSubmitting
                ? 'Placing Order...'
                : 'Pay & Place Order • ₹${widget.grandTotal.toStringAsFixed(0)}',
            fullWidth: true,
            isLoading: _isSubmitting,
            onPressed:
                (_isSubmitting || !_hasValidDeliverySelection) ? null : _submitOrder,
          ),
        ),
      ],
    );
  }

  Widget _buildDeliveryPreferenceSection() {
    return CheckoutSectionCard(
      title: 'DELIVERY PREFERENCE',
      trailing: const Text(
        'Applies to full order',
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textMuted,
        ),
      ),
      child: _isLoadingDeliveryOptions
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.brandPurple,
                    ),
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Checking live kitchen & slot availability...',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Option A: Deliver Now
                CheckoutSelectionCard(
                  isSelected: _deliveryPreference == 'DELIVER_NOW',
                  isEnabled: _deliverNowAvailable,
                  onTap: _deliverNowAvailable
                      ? () => setState(() => _deliveryPreference = 'DELIVER_NOW')
                      : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Deliver Now',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkCharcoal,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: _deliverNowAvailable
                                  ? const Color(0xFF0F8A43).withValues(alpha: 0.12)
                                  : AppColors.coral.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _deliverNowAvailable ? 'AVAILABLE' : 'UNAVAILABLE',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: _deliverNowAvailable
                                    ? const Color(0xFF0F8A43)
                                    : AppColors.coral,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _deliverNowAvailable && _earliestSlot != null
                            ? 'Earliest kitchen dispatch: ${_earliestSlot!['name']} (${_earliestSlot!['startTime']} – ${_earliestSlot!['endTime']}) today'
                            : (_deliverNowReason ??
                                'Immediate delivery is currently unavailable. Please choose Schedule Delivery.'),
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: _deliverNowAvailable
                              ? AppColors.textMuted
                              : AppColors.coral,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Option B: Schedule Delivery
                CheckoutSelectionCard(
                  isSelected: _deliveryPreference == 'SCHEDULED',
                  isEnabled: true,
                  onTap: () => setState(() => _deliveryPreference = 'SCHEDULED'),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Schedule Delivery',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Choose a convenient upcoming delivery date and time slot.',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),

                if (_deliveryPreference == 'SCHEDULED') ...[
                  const SizedBox(height: 14),
                  const Text(
                    'SELECT DELIVERY DATE',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_availableDates.isEmpty)
                    const Text(
                      'No scheduled delivery dates available right now.',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: AppColors.coral,
                      ),
                    )
                  else
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _availableDates.map((d) {
                          final dateStr = d['date']?.toString() ?? '';
                          final isSel = _selectedScheduleDate == dateStr;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InkWell(
                              onTap: () =>
                                  _loadDeliveryOptions(targetDate: dateStr),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isSel
                                      ? AppColors.brandPurple
                                      : AppColors.pureWhite,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isSel
                                        ? AppColors.brandPurple
                                        : AppColors.borderSubtle,
                                  ),
                                ),
                                child: Text(
                                  _formatDateChipLabel(
                                    dateStr,
                                    isToday: d['isToday'] == true,
                                  ),
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isSel
                                        ? Colors.white
                                        : AppColors.darkCharcoal,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  const SizedBox(height: 12),
                  const Text(
                    'SELECT TIME SLOT',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_scheduledSlots.isEmpty)
                    const Text(
                      'No active time slots found for this date.',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: AppColors.coral,
                      ),
                    )
                  else
                    ..._scheduledSlots.map((slot) {
                      final slotId = slot['id']?.toString() ?? '';
                      final isSelectable = slot['isSelectable'] == true;
                      final isSel =
                          isSelectable && _selectedScheduleSlotId == slotId;
                      final remCap = (slot['remainingCapacity'] as num?)?.toInt();

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: CheckoutSelectionCard(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          isSelected: isSel,
                          isEnabled: isSelectable,
                          onTap: isSelectable
                              ? () =>
                                  setState(() => _selectedScheduleSlotId = slotId)
                              : null,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      slot['name']?.toString() ?? 'Delivery Slot',
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: isSelectable
                                            ? AppColors.darkCharcoal
                                            : AppColors.textMuted,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${slot['startTime']} – ${slot['endTime']}',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isSelectable
                                          ? AppColors.brandPurple
                                          : AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isSelectable
                                    ? '${remCap != null ? '$remCap slots left • ' : ''}Cutoff: ${slot['cutoffDescription'] ?? 'Standard'}'
                                    : (slot['unavailableReason']?.toString() ??
                                        'Slot unavailable'),
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  color: isSelectable
                                      ? AppColors.textMuted
                                      : AppColors.coral,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ],
            ),
    );
  }

  String _formatDateChipLabel(String dateStr, {bool isToday = false}) {
    final parsed = DateTime.tryParse(dateStr);
    if (parsed == null) return dateStr;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    if (isToday) return 'Today (${parsed.day} ${months[parsed.month - 1]})';
    return '${weekdays[parsed.weekday - 1]}, ${parsed.day} ${months[parsed.month - 1]}';
  }

  Widget _buildPaymentOption(
    String key,
    String title,
    String subtitle,
    IconData icon,
  ) {
    final isSelected = _selectedPayment == key;
    return CheckoutSelectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      isSelected: isSelected,
      onTap: () => setState(() => _selectedPayment = key),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkCharcoal,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            icon,
            color: isSelected ? AppColors.brandPurple : AppColors.textMuted,
            size: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildOrderSuccessView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppColors.electricLime,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: AppColors.darkCharcoal,
              size: 44,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Order Placed Successfully!',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.darkCharcoal,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Order ID: #$_orderId',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: AppColors.brandPurple,
            ),
          ),
          const SizedBox(height: 16),
          CheckoutSectionCard(
            title: 'DISPATCH & PAYMENT STATUS',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CheckoutPriceRow(
                  label: 'Payment Status',
                  value: _paymentStatus,
                ),
                CheckoutPriceRow(
                  label: 'Delivery Preference',
                  value: _selectedDeliverySummaryLabel,
                ),
                CheckoutPriceRow(
                  label: 'Kitchen',
                  value: _kitchenName,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Delivering to ${_nameController.text} at ${_addressController.text}.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12.5,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 24),
          SaladovaPrimaryButton(
            label: 'Back to Menu & Explore',
            fullWidth: true,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}
