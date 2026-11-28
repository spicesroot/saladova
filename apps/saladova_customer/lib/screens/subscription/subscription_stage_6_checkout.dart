import 'package:flutter/material.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/subscription_draft.dart';
import '../../widgets/checkout_shared_widgets.dart';
import 'address_map_picker_sheet.dart';

/// Stage 6: Subscription Checkout (FINAL STAGE — STOP HERE, NO PAYMENT SCREEN)
class SubscriptionStage6Checkout extends StatefulWidget {
  final SubscriptionDraftController controller;
  final List<Map<String, dynamic>> savedAddresses;
  final ValueChanged<Map<String, dynamic>> onAddNewAddress;
  final SaladovaApiClient? apiClient;

  const SubscriptionStage6Checkout({
    super.key,
    required this.controller,
    required this.savedAddresses,
    required this.onAddNewAddress,
    this.apiClient,
  });

  @override
  State<SubscriptionStage6Checkout> createState() =>
      _SubscriptionStage6CheckoutState();
}

class _SubscriptionStage6CheckoutState
    extends State<SubscriptionStage6Checkout> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _instructionsController;
  final TextEditingController _couponController = TextEditingController();

  bool _isApplyingCoupon = false;
  String? _couponError;

  @override
  void initState() {
    super.initState();
    final c = widget.controller;
    if (c.selectedAddress == null && widget.savedAddresses.isNotEmpty) {
      c.selectAddress(widget.savedAddresses.first);
    }
    _nameController = TextEditingController(text: c.receiverName);
    _phoneController = TextEditingController(text: c.contactPhone);
    _instructionsController = TextEditingController(text: c.deliveryInstructions);
    if (c.appliedCouponCode != null) {
      _couponController.text = c.appliedCouponCode!;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _instructionsController.dispose();
    _couponController.dispose();
    super.dispose();
  }

  Future<void> _applyCoupon() async {
    final code = _couponController.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _couponError = 'Enter a promo code');
      return;
    }

    setState(() {
      _isApplyingCoupon = true;
      _couponError = null;
    });

    final subtotal = widget.controller.itemTotal;
    double discount = 0.0;
    String? errorMsg;

    if (widget.apiClient != null) {
      try {
        final res = await widget.apiClient!.validateCoupon(code, subtotal);
        if (res['success'] == true && res['data'] != null) {
          discount = (res['data']['discount'] as num?)?.toDouble() ?? 0.0;
        } else {
          errorMsg = res['message']?.toString() ?? 'Invalid coupon code';
        }
      } catch (_) {
        // Offline / local fallback promo rules
        final local = _validateLocalCoupon(code, subtotal);
        if (local != null) {
          discount = local;
        } else {
          errorMsg = 'Try FRESHBOLD or SALADOVA10';
        }
      }
    } else {
      final local = _validateLocalCoupon(code, subtotal);
      if (local != null) {
        discount = local;
      } else {
        errorMsg = 'Try FRESHBOLD or SALADOVA10';
      }
    }

    if (!mounted) return;
    setState(() {
      _isApplyingCoupon = false;
      _couponError = errorMsg;
    });

    if (errorMsg == null) {
      widget.controller.applyCoupon(code, discount);
    }
  }

  double? _validateLocalCoupon(String code, double subtotal) {
    if (code == 'FRESHBOLD') {
      return (subtotal * 0.15).clamp(0.0, 200.0);
    }
    if (code == 'SALADOVA10') {
      return (subtotal * 0.10).clamp(0.0, 150.0);
    }
    return null;
  }

  void _openAddNewAddressModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (choiceCtx) {
        final safeBottom = MediaQuery.of(choiceCtx).padding.bottom;
        return Container(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + safeBottom),
          decoration: const BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCD7E6),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add New Delivery Address',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Choose how you would like to add your address',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(choiceCtx),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildMethodOptionCard(
                icon: Icons.edit_note_rounded,
                title: 'Enter Address Manually',
                subtitle:
                    'Type flat/building, street, landmark, city, postal code & receiver details',
                onTap: () {
                  Navigator.pop(choiceCtx);
                  _openAddressFormModal();
                },
              ),
              const SizedBox(height: 12),
              _buildMethodOptionCard(
                icon: Icons.map_outlined,
                title: 'Select on Map',
                subtitle:
                    'Search a location or move the map pin and auto-fill address details',
                isHighlighted: true,
                onTap: () {
                  Navigator.pop(choiceCtx);
                  _openSelectOnMap();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMethodOptionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool isHighlighted = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: isHighlighted
              ? AppColors.brandPurple.withValues(alpha: 0.04)
              : AppColors.pureWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isHighlighted
                ? AppColors.selectedBorder
                : AppColors.borderSubtle,
            width: isHighlighted ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isHighlighted
                    ? AppColors.brandPurple
                    : AppColors.lavenderLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: isHighlighted ? Colors.white : AppColors.brandPurple,
                size: 22,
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
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.brandPurple,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSelectOnMap() async {
    final current = widget.controller.selectedAddress ??
        (widget.savedAddresses.isNotEmpty ? widget.savedAddresses.first : null);
    final initLat = (current?['latitude'] as num?)?.toDouble() ?? 13.0298;
    final initLng = (current?['longitude'] as num?)?.toDouble() ?? 77.6599;

    final result = await showModalBottomSheet<MapAddressSelectionResult>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => AddressMapPickerSheet(
        initialLatitude: initLat,
        initialLongitude: initLng,
        apiClient: widget.apiClient,
        deliveryConfig: widget.controller.deliveryConfig,
      ),
    );

    if (result != null && mounted) {
      _openAddressFormModal(prefill: result);
    }
  }

  void _openAddressFormModal({MapAddressSelectionResult? prefill}) {
    final locationCtrl = TextEditingController(text: prefill?.area ?? '');
    final flatCtrl = TextEditingController();
    final streetCtrl =
        TextEditingController(text: prefill?.streetLandmark ?? '');
    final cityCtrl = TextEditingController(
      text: (prefill?.city.isNotEmpty ?? false) ? prefill!.city : 'Bengaluru',
    );
    final pinCtrl = TextEditingController(
      text: (prefill?.postalCode.isNotEmpty ?? false)
          ? prefill!.postalCode
          : '560043',
    );
    final recNameCtrl = TextEditingController(text: _nameController.text);
    final recPhoneCtrl = TextEditingController(text: _phoneController.text);
    String selectedTag = 'Home';
    String? formError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            return Container(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
              decoration: const BoxDecoration(
                color: AppColors.pureWhite,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCD7E6),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Add New Delivery Address',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(sheetCtx),
                        ),
                      ],
                    ),
                    if (prefill != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: AppColors.lavenderLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.selectedBorder),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.pin_drop_rounded,
                              size: 16,
                              color: AppColors.brandPurple,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Location pinned on map. Review details and enter Flat / House No.',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.darkCharcoal,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                Navigator.pop(sheetCtx);
                                _openSelectOnMap();
                              },
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Change Pin',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.brandPurple,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    const Text(
                      'ADDRESS TAG',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: ['Home', 'Work', 'Other'].map((tag) {
                        final active = selectedTag == tag;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(tag),
                            selected: active,
                            onSelected: (_) =>
                                setModalState(() => selectedTag = tag),
                            selectedColor: AppColors.brandPurple,
                            backgroundColor: AppColors.pureWhite,
                            labelStyle: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: active ? Colors.white : AppColors.darkCharcoal,
                            ),
                            side: BorderSide(
                              color: active
                                  ? AppColors.brandPurple
                                  : AppColors.borderSubtle,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    CheckoutFormField(
                      controller: locationCtrl,
                      label: 'Area / Location *',
                      hint: 'e.g. Koramangala 4th Block',
                    ),
                    const SizedBox(height: 10),
                    CheckoutFormField(
                      controller: flatCtrl,
                      label: 'Flat / House / Building *',
                      hint: 'e.g. Apt 402, Palm Meadows',
                    ),
                    const SizedBox(height: 10),
                    CheckoutFormField(
                      controller: streetCtrl,
                      label: 'Street / Landmark',
                      hint: 'e.g. Near Sony World Signal',
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: CheckoutFormField(
                            controller: cityCtrl,
                            label: 'City',
                            hint: 'Bengaluru',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: CheckoutFormField(
                            controller: pinCtrl,
                            label: 'Postal Code',
                            hint: '560034',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: CheckoutFormField(
                            controller: recNameCtrl,
                            label: 'Receiver Name *',
                            hint: 'Full name',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: CheckoutFormField(
                            controller: recPhoneCtrl,
                            label: 'Phone *',
                            hint: '+91 ...',
                            keyboardType: TextInputType.phone,
                          ),
                        ),
                      ],
                    ),
                    if (formError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        formError!,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.coral,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SaladovaPrimaryButton(
                      label: 'Save Address',
                      fullWidth: true,
                      onPressed: () {
                          final area = locationCtrl.text.trim();
                          final flat = flatCtrl.text.trim();
                          final rec = recNameCtrl.text.trim();
                          final ph = recPhoneCtrl.text.trim();

                          if (area.isEmpty || flat.isEmpty || rec.isEmpty || ph.isEmpty) {
                            setModalState(() {
                              formError =
                                  'Please fill in Area, Flat/House, Receiver Name, and Phone.';
                            });
                            return;
                          }

                          final city = cityCtrl.text.trim().isEmpty
                              ? 'Bengaluru'
                              : cityCtrl.text.trim();
                          final newAddr = <String, dynamic>{
                            'id': 'addr-${DateTime.now().millisecondsSinceEpoch}',
                            'label': selectedTag,
                            'title': '$area, $city',
                            'flatHouse': flat,
                            'streetLandmark': streetCtrl.text.trim(),
                            'area': area,
                            'city': city,
                            'state': prefill?.state ?? 'Karnataka',
                            'postalCode': pinCtrl.text.trim(),
                            'latitude': prefill?.latitude ?? 13.0350,
                            'longitude': prefill?.longitude ?? 77.6620,
                            'isDefault': false,
                            'isEligible': prefill?.isEligible ?? true,
                            'distanceKm': prefill?.distanceKm ?? 1.8,
                            'receiverName': rec,
                            'contactPhone': ph,
                          };

                          widget.onAddNewAddress(newAddr);
                          widget.controller.selectAddress(newAddr);
                          _nameController.text = rec;
                          _phoneController.text = ph;
                          Navigator.pop(sheetCtx);
                        },
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      locationCtrl.dispose();
      flatCtrl.dispose();
      streetCtrl.dispose();
      cityCtrl.dispose();
      pinCtrl.dispose();
      recNameCtrl.dispose();
      recPhoneCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final addresses = widget.savedAddresses;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Stage 6 of 6 • Final Checkout Review',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.brandPurple,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Subscription Checkout',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.darkCharcoal,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 18),

        // 1. Delivery Address Selector + Add New Address
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'DELIVERY ADDRESS',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.brandPurple,
                letterSpacing: 0.5,
              ),
            ),
            TextButton.icon(
              onPressed: _openAddNewAddressModal,
              icon: const Icon(Icons.add_location_alt_outlined,
                  size: 16, color: AppColors.brandPurple),
              label: const Text(
                '+ Add New Address',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brandPurple,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...addresses.map((addr) {
          final isSelected = c.selectedAddress?['id'] == addr['id'];
          final subtitle = [
            addr['flatHouse'],
            addr['streetLandmark'],
            addr['area'],
            addr['city'],
          ].where((s) => s != null && s.toString().trim().isNotEmpty).join(', ');

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CheckoutSelectionCard(
              isSelected: isSelected,
              onTap: () {
                c.selectAddress(addr);
                setState(() {
                  _nameController.text = c.receiverName;
                  _phoneController.text = c.contactPhone;
                });
              },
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
                          (addr['label'] ?? 'Home').toString().toUpperCase(),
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
                    subtitle,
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
        const SizedBox(height: 14),

        // 2. Receiver & Delivery Instructions
        CheckoutSectionCard(
          title: 'RECEIVER & DELIVERY INSTRUCTIONS',
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: CheckoutFormField(
                      controller: _nameController,
                      label: 'Receiver Name',
                      hint: 'Full name',
                      onChanged: (v) => c.updateReceiverDetails(name: v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CheckoutFormField(
                      controller: _phoneController,
                      label: 'Contact Phone',
                      hint: '+91 98765 43210',
                      keyboardType: TextInputType.phone,
                      onChanged: (v) => c.updateReceiverDetails(phone: v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              CheckoutFormField(
                controller: _instructionsController,
                label: 'Delivery Instructions (Optional)',
                hint: 'Leave at security gate, ring doorbell once...',
                maxLines: 2,
                onChanged: (v) => c.updateReceiverDetails(instructions: v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. Subscription Plan Summary Overview
        CheckoutSectionCard(
          title: 'SUBSCRIPTION OVERVIEW',
          child: Column(
            children: [
              _detailRow(
                'Preference',
                '${c.preference.title}${c.vegOnly ? ' (Veg Only)' : ''}',
              ),
              _detailRow(
                'Duration & Frequency',
                '${c.durationWeeks} Week${c.durationWeeks > 1 ? 's' : ''} • ${c.frequency.title}',
              ),
              _detailRow(
                'Delivery Dates',
                '${SubscriptionDraftController.formatShortDate(c.startDate)} → ${SubscriptionDraftController.formatShortDate(c.endDate)} (${c.activeNonSkippedDates.length} active days)',
              ),
              _detailRow(
                'Timings',
                c.selectedPeriods
                    .map((p) =>
                        '${p.title} (${c.slotForPeriod(p)?.window ?? ''})')
                    .join('\n'),
              ),
              _detailRow(
                'Meals Scheduled',
                '${c.assignedSlotCount}/${c.totalPossibleSlots} slots • ${c.totalMealItemUnits} items',
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 4. Coupon Input & Billing Breakdown
        CheckoutSectionCard(
          title: 'COUPON & BILLING SUMMARY',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _couponController,
                      textCapitalization: TextCapitalization.characters,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Promo code (e.g. FRESHBOLD)',
                        hintStyle: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 11),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: AppColors.borderSubtle),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (c.appliedCouponCode != null)
                    OutlinedButton(
                      onPressed: () {
                        _couponController.clear();
                        c.clearCoupon();
                      },
                      child: const Text('Remove'),
                    )
                  else
                    ElevatedButton(
                      onPressed: _isApplyingCoupon ? null : _applyCoupon,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.brandPurple,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: _isApplyingCoupon
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Apply',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                ],
              ),
              if (_couponError != null) ...[
                const SizedBox(height: 6),
                Text(
                  _couponError!,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11.5,
                    color: AppColors.coral,
                  ),
                ),
              ],
              if (c.appliedCouponCode != null) ...[
                const SizedBox(height: 6),
                Text(
                  'Coupon ${c.appliedCouponCode} applied (-₹${c.couponDiscount.toStringAsFixed(0)})',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F8A43),
                  ),
                ),
              ],
              const Divider(height: 24, color: Color(0xFFECE7F4)),
              CheckoutPriceRow(
                label: 'Item Total',
                value: '₹${c.itemTotal.toStringAsFixed(2)}',
              ),
              CheckoutPriceRow(
                label:
                    'Packaging Charges (${c.scheduledDeliveryDaysWithMeals} days × ₹15)',
                value: '₹${c.packagingCharges.toStringAsFixed(2)}',
              ),
              CheckoutPriceRow(
                label: 'Delivery Charges',
                value: c.deliveryCharges == 0
                    ? 'FREE'
                    : '₹${c.deliveryCharges.toStringAsFixed(2)}',
              ),
              if (c.couponDiscount > 0)
                CheckoutPriceRow(
                  label: 'Coupon Discount',
                  value: '-₹${c.couponDiscount.toStringAsFixed(2)}',
                  valueColor: const Color(0xFF0F8A43),
                ),
              CheckoutPriceRow(
                label: 'Tax (5% GST)',
                value: '₹${c.taxAmount.toStringAsFixed(2)}',
              ),
              const Divider(height: 20, color: Color(0xFFECE7F4)),
              CheckoutGrandTotalRow(
                value: '₹${c.grandTotal.toStringAsFixed(2)}',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 135,
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: AppColors.textMuted,
              ),
            ),
          ),
          Expanded(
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
}
