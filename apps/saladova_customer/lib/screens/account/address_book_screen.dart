import 'package:flutter/material.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../services/customer_session_service.dart';
import '../subscription/address_map_picker_sheet.dart';

/// Complete Address Book backed by `/api/v1/delivery/addresses`.
/// Supports View, Add, Edit, Delete, Home/Work/Other tags, Default selection,
/// Manual entry, and reusing the OpenStreetMap Map Picker.
class AddressBookScreen extends StatefulWidget {
  final CustomerSessionManager sessionManager;
  final DeliveryConfig deliveryConfig;
  final String? selectedAddressId;
  final ValueChanged<List<Map<String, dynamic>>> onAddressesSynced;
  final ValueChanged<Map<String, dynamic>>? onSelectActiveAddress;

  const AddressBookScreen({
    super.key,
    required this.sessionManager,
    required this.deliveryConfig,
    this.selectedAddressId,
    required this.onAddressesSynced,
    this.onSelectActiveAddress,
  });

  @override
  State<AddressBookScreen> createState() => _AddressBookScreenState();
}

class _AddressBookScreenState extends State<AddressBookScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _addresses = [];
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.selectedAddressId;
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final rows = await widget.sessionManager.apiClient.getCustomerAddresses();
      final normalized = rows.map(_normalizeAddress).toList();
      if (!mounted) return;
      setState(() {
        _addresses = normalized;
        if (_selectedId == null && normalized.isNotEmpty) {
          final def = normalized.firstWhere(
            (a) => a['isDefault'] == true,
            orElse: () => normalized.first,
          );
          _selectedId = def['id']?.toString();
        }
        _isLoading = false;
      });
      widget.onAddressesSynced(normalized);
    } on SaladovaApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load saved addresses right now.';
      });
    }
  }

  Map<String, dynamic> _normalizeAddress(Map<String, dynamic> raw) {
    final street = (raw['streetLandmark'] ?? '').toString();
    final flat = (raw['flatHouse'] ?? '').toString();
    return {
      ...raw,
      'id': (raw['id'] ?? '').toString(),
      'label': (raw['label'] ?? 'Home').toString(),
      'title': street.isNotEmpty ? street : flat,
      'flatHouse': flat,
      'streetLandmark': street,
      'postalCode': (raw['postalCode'] ?? '').toString(),
      'latitude': double.tryParse(raw['latitude']?.toString() ?? '') ?? 13.0298,
      'longitude': double.tryParse(raw['longitude']?.toString() ?? '') ?? 77.6599,
      'contactPhone': (raw['contactPhone'] ??
              widget.sessionManager.profile?.phone ??
              '')
          .toString(),
      'isDefault': raw['isDefault'] == true,
    };
  }

  Future<void> _setAsDefault(Map<String, dynamic> address) async {
    final id = address['id']?.toString() ?? '';
    if (id.isEmpty) return;

    try {
      await widget.sessionManager.apiClient.updateCustomerAddress(id, {
        'isDefault': true,
      });
      if (!mounted) return;
      setState(() => _selectedId = id);
      await _loadAddresses();
      final updated = _addresses.firstWhere(
        (a) => a['id'] == id,
        orElse: () => address,
      );
      widget.onSelectActiveAddress?.call(updated);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.brandPurple,
          content: Text('${address['label']} set as default delivery address.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not set default address: $e')),
      );
    }
  }

  Future<void> _confirmAndDelete(Map<String, dynamic> address) async {
    final id = address['id']?.toString() ?? '';
    if (id.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.pureWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Delete Address?',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.darkCharcoal,
          ),
        ),
        content: Text(
          'Remove "${address['flatHouse']}, ${address['streetLandmark']}" from your saved addresses?',
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13.5,
            color: AppColors.textMuted,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.pureWhite,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await widget.sessionManager.apiClient.deleteCustomerAddress(id);
      if (!mounted) return;
      if (_selectedId == id) _selectedId = null;
      await _loadAddresses();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Address deleted successfully.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _openAddressEntryChooser({Map<String, dynamic>? existing}) async {
    if (existing != null) {
      await _openManualAddressDialog(existing: existing);
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Material(
        color: AppColors.pureWhite,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppColors.borderSubtle,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const Text(
                  'Add Delivery Address',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkCharcoal,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Choose how you would like to add your address.',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: AppColors.borderSubtle),
                  ),
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.lavenderLight,
                    child: Icon(
                      Icons.map_outlined,
                      color: AppColors.brandPurple,
                    ),
                  ),
                  title: const Text(
                    'Pick Location on Map',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: const Text(
                    'Search area or adjust delivery pin on OpenStreetMap',
                    style: TextStyle(fontFamily: 'Poppins', fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final picked = await showModalBottomSheet<MapAddressSelectionResult>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => AddressMapPickerSheet(
                        initialLatitude: 13.0298,
                        initialLongitude: 77.6599,
                        apiClient: widget.sessionManager.apiClient,
                        deliveryConfig: widget.deliveryConfig,
                      ),
                    );
                    if (picked != null && mounted) {
                      await _openManualAddressDialog(prefillFromMap: picked);
                    }
                  },
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: AppColors.borderSubtle),
                  ),
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.lavenderLight,
                    child: Icon(
                      Icons.edit_location_alt_outlined,
                      color: AppColors.brandPurple,
                    ),
                  ),
                  title: const Text(
                    'Enter Address Manually',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: const Text(
                    'Type flat, street/landmark, pincode, and phone',
                    style: TextStyle(fontFamily: 'Poppins', fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openManualAddressDialog();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openManualAddressDialog({
    Map<String, dynamic>? existing,
    MapAddressSelectionResult? prefillFromMap,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ManualAddressFormSheet(
        sessionManager: widget.sessionManager,
        deliveryConfig: widget.deliveryConfig,
        existing: existing,
        prefillFromMap: prefillFromMap,
        defaultIsDefault: existing?['isDefault'] == true || _addresses.isEmpty,
        onSaved: (saved) async {
          await _loadAddresses();
          if (saved['id'] != null) {
            widget.onSelectActiveAddress?.call(_normalizeAddress(saved));
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pureWhite,
      appBar: AppBar(
        backgroundColor: AppColors.pureWhite,
        surfaceTintColor: AppColors.pureWhite,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: IconButton(
            icon: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                size: 19,
                color: AppColors.darkCharcoal,
              ),
            ),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        title: const Text(
          'Address Book',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.darkCharcoal,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              onPressed: () => _openAddressEntryChooser(),
              icon: const Icon(
                Icons.add_rounded,
                size: 18,
                color: AppColors.brandPurple,
              ),
              label: const Text(
                'Add',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brandPurple,
                ),
              ),
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: _buildBody(),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.brandPurple),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.cloud_off_rounded,
                  color: AppColors.error,
                  size: 28,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Could Not Load Addresses',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkCharcoal,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 20),
              SaladovaPrimaryButton(
                label: 'Retry',
                icon: Icons.refresh_rounded,
                onPressed: _loadAddresses,
              ),
            ],
          ),
        ),
      );
    }

    if (_addresses.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxWidth: 460),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF8FC),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE9E2F2)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                    Icons.location_on_outlined,
                    size: 32,
                    color: AppColors.brandPurple,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'No Saved Addresses Yet',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkCharcoal,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Add your Home, Work, or preferred delivery address for faster checkout.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13.5,
                    height: 1.55,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 24),
                SaladovaPrimaryButton(
                  label: 'Add New Address',
                  icon: Icons.add_location_alt_outlined,
                  fullWidth: true,
                  onPressed: () => _openAddressEntryChooser(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadAddresses,
      color: AppColors.brandPurple,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ..._addresses.map(_buildAddressCard),
          const SizedBox(height: 8),
          SaladovaOutlineButton(
            label: 'Add New Address',
            icon: Icons.add_location_alt_outlined,
            fullWidth: true,
            onPressed: () => _openAddressEntryChooser(),
          ),
        ],
      ),
    );
  }

  Widget _buildAddressCard(Map<String, dynamic> addr) {
    final id = addr['id']?.toString() ?? '';
    final label = (addr['label'] ?? 'Home').toString();
    final isDefault = addr['isDefault'] == true;
    final isSelected = _selectedId == id || isDefault;

    final IconData tagIcon = label.toLowerCase() == 'work'
        ? Icons.work_outline_rounded
        : (label.toLowerCase() == 'home'
            ? Icons.home_outlined
            : Icons.place_outlined);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected ? AppColors.selectedBorder : AppColors.borderSubtle,
          width: isSelected ? 1.5 : 1.0,
        ),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.lavenderLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(tagIcon, color: AppColors.brandPurple, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkCharcoal,
                      ),
                    ),
                    if (isDefault) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.electricLime.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'DEFAULT',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit address',
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 19,
                  color: AppColors.brandPurple,
                ),
                onPressed: () => _openAddressEntryChooser(existing: addr),
              ),
              IconButton(
                tooltip: 'Delete address',
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: AppColors.error,
                ),
                onPressed: () => _confirmAndDelete(addr),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${addr['flatHouse']}, ${addr['streetLandmark']}',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: AppColors.darkCharcoal,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Pincode: ${addr['postalCode']}  •  Phone: ${addr['contactPhone']}',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              color: AppColors.textMuted,
            ),
          ),
          if (!isDefault) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  backgroundColor: AppColors.lavenderLight,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => _setAsDefault(addr),
                icon: const Icon(
                  Icons.check_circle_outline_rounded,
                  size: 16,
                  color: AppColors.brandPurple,
                ),
                label: const Text(
                  'Set as Default',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandPurple,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ManualAddressFormSheet extends StatefulWidget {
  final CustomerSessionManager sessionManager;
  final DeliveryConfig deliveryConfig;
  final Map<String, dynamic>? existing;
  final MapAddressSelectionResult? prefillFromMap;
  final bool defaultIsDefault;
  final Future<void> Function(Map<String, dynamic> saved) onSaved;

  const _ManualAddressFormSheet({
    required this.sessionManager,
    required this.deliveryConfig,
    this.existing,
    this.prefillFromMap,
    required this.defaultIsDefault,
    required this.onSaved,
  });

  @override
  State<_ManualAddressFormSheet> createState() =>
      _ManualAddressFormSheetState();
}

class _ManualAddressFormSheetState extends State<_ManualAddressFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _flatCtrl;
  late final TextEditingController _streetCtrl;
  late final TextEditingController _pinCtrl;
  late final TextEditingController _phoneCtrl;
  late String _label;
  late bool _isDefault;
  late double _lat;
  late double _lng;
  bool _isSubmitting = false;
  String? _formError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final prefill = widget.prefillFromMap;
    _flatCtrl = TextEditingController(
      text: existing?['flatHouse']?.toString() ?? '',
    );
    _streetCtrl = TextEditingController(
      text: existing?['streetLandmark']?.toString() ??
          (prefill != null
              ? '${prefill.streetLandmark}, ${prefill.area}'
              : ''),
    );
    _pinCtrl = TextEditingController(
      text: existing?['postalCode']?.toString() ??
          (prefill?.postalCode.isNotEmpty == true ? prefill!.postalCode : '560043'),
    );
    _phoneCtrl = TextEditingController(
      text: existing?['contactPhone']?.toString() ??
          widget.sessionManager.profile?.phone ??
          '',
    );

    final rawLabel = existing?['label']?.toString() ?? 'Home';
    _label = ['Home', 'Work', 'Other'].contains(rawLabel) ? rawLabel : 'Other';
    _isDefault = widget.defaultIsDefault;
    _lat = prefill?.latitude ??
        (existing?['latitude'] as num?)?.toDouble() ??
        13.0298;
    _lng = prefill?.longitude ??
        (existing?['longitude'] as num?)?.toDouble() ??
        77.6599;
  }

  @override
  void dispose() {
    _flatCtrl.dispose();
    _streetCtrl.dispose();
    _pinCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSubmitting = true;
      _formError = null;
    });

    final payload = {
      'label': _label,
      'flatHouse': _flatCtrl.text.trim(),
      'streetLandmark': _streetCtrl.text.trim(),
      'postalCode': _pinCtrl.text.trim(),
      'latitude': _lat,
      'longitude': _lng,
      'contactPhone': _phoneCtrl.text.trim(),
      'isDefault': _isDefault,
    };

    try {
      final saved = widget.existing != null
          ? await widget.sessionManager.apiClient.updateCustomerAddress(
              widget.existing!['id'].toString(),
              payload,
            )
          : await widget.sessionManager.apiClient
              .createCustomerAddress(payload);
      if (!mounted) return;
      Navigator.pop(context);
      await widget.onSaved(saved);
    } on SaladovaApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _formError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _formError = 'Unable to save address right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Material(
      color: AppColors.pureWhite,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 24),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      widget.existing != null
                          ? 'Edit Address'
                          : 'Save Delivery Address',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkCharcoal,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_formError != null) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _formError!,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: AppColors.error,
                      ),
                    ),
                  ),
                ],
                const Text(
                  'ADDRESS TAG',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: ['Home', 'Work', 'Other'].map((tag) {
                    final selected = _label == tag;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          tag,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: selected
                                ? AppColors.pureWhite
                                : AppColors.darkCharcoal,
                          ),
                        ),
                        selected: selected,
                        selectedColor: AppColors.brandPurple,
                        onSelected: (_) => setState(() => _label = tag),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _flatCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Flat / House / Building *',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _streetCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Street / Area / Landmark *',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _pinCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Pincode *',
                        ),
                        validator: (v) {
                          final c = (v ?? '').trim();
                          if (c.length < 5) return 'Invalid pincode';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Contact Phone *',
                        ),
                        validator: (v) {
                          final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                          if (digits.length < 10) return 'Invalid phone';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  icon: const Icon(
                    Icons.pin_drop_outlined,
                    size: 16,
                    color: AppColors.brandPurple,
                  ),
                  label: const Text(
                    'Adjust Pin on Map',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.brandPurple,
                    ),
                  ),
                  onPressed: () async {
                    final picked =
                        await showModalBottomSheet<MapAddressSelectionResult>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => AddressMapPickerSheet(
                        initialLatitude: _lat,
                        initialLongitude: _lng,
                        apiClient: widget.sessionManager.apiClient,
                        deliveryConfig: widget.deliveryConfig,
                      ),
                    );
                    if (picked != null && mounted) {
                      setState(() {
                        _lat = picked.latitude;
                        _lng = picked.longitude;
                        if (picked.postalCode.isNotEmpty) {
                          _pinCtrl.text = picked.postalCode;
                        }
                        if (_streetCtrl.text.trim().isEmpty) {
                          _streetCtrl.text =
                              '${picked.streetLandmark}, ${picked.area}';
                        }
                      });
                    }
                  },
                ),
                CheckboxListTile(
                  value: _isDefault,
                  contentPadding: EdgeInsets.zero,
                  activeColor: AppColors.brandPurple,
                  title: const Text(
                    'Set as default delivery address',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  onChanged: (val) =>
                      setState(() => _isDefault = val ?? false),
                ),
                const SizedBox(height: 12),
                SaladovaPrimaryButton(
                  label: _isSubmitting
                      ? 'Saving...'
                      : (widget.existing != null
                          ? 'Update Address'
                          : 'Save Address'),
                  isLoading: _isSubmitting,
                  fullWidth: true,
                  onPressed: _isSubmitting ? null : _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
