import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_image_field.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../catalog_helpers.dart';

class ProductFormScreen extends StatefulWidget {
  final AdminSessionController session;
  final String? productId;

  const ProductFormScreen({
    super.key,
    required this.session,
    this.productId,
  });

  bool get isEdit => productId != null && productId!.isNotEmpty;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _skuCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _imageUrlCtrl = TextEditingController();
  final _basePriceCtrl = TextEditingController();
  final _baseQtyCtrl = TextEditingController(text: '1');
  final _unitCtrl = TextEditingController(text: 'BOWL');
  final _minQtyCtrl = TextEditingController(text: '1');
  final _maxQtyCtrl = TextEditingController();
  final _stepQtyCtrl = TextEditingController(text: '1');

  List<Map<String, dynamic>> _categories = [];
  String? _categoryId;
  String _productType = 'READY_SALAD';
  String _measurementType = 'FIXED_VARIANT';
  bool _isActive = true;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _skuCtrl.dispose();
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _imageUrlCtrl.dispose();
    _basePriceCtrl.dispose();
    _baseQtyCtrl.dispose();
    _unitCtrl.dispose();
    _minQtyCtrl.dispose();
    _maxQtyCtrl.dispose();
    _stepQtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final cats = await widget.session.apiClient.getAdminCategories();
      final catMaps = cats.cast<Map<String, dynamic>>();

      Map<String, dynamic>? existing;
      if (widget.isEdit) {
        existing = await widget.session.apiClient
            .getAdminProductDetail(widget.productId!);
      }

      if (!mounted) return;
      setState(() {
        _categories = catMaps;
        if (existing != null) {
          _categoryId = existing['categoryId']?.toString();
          _skuCtrl.text = existing['sku']?.toString() ?? '';
          _nameCtrl.text = existing['name']?.toString() ?? '';
          _descCtrl.text = existing['description']?.toString() ?? '';
          _imageUrlCtrl.text = existing['imageUrl']?.toString() ?? '';
          _productType = existing['productType']?.toString() ?? 'READY_SALAD';
          _measurementType =
              existing['measurementType']?.toString() ?? 'FIXED_VARIANT';
          _basePriceCtrl.text = formatCatalogNumber(existing['basePrice']);
          _baseQtyCtrl.text = formatCatalogNumber(existing['baseQuantity']);
          _unitCtrl.text = existing['unitOfMeasure']?.toString() ?? 'UNIT';
          _minQtyCtrl.text = formatCatalogNumber(existing['minQuantity']);
          _maxQtyCtrl.text = existing['maxQuantity'] != null
              ? formatCatalogNumber(existing['maxQuantity'])
              : '';
          _stepQtyCtrl.text = formatCatalogNumber(existing['quantityStep']);
          _isActive = existing['isActive'] == true;
        } else if (catMaps.isNotEmpty) {
          _categoryId = catMaps.first['id']?.toString();
        }
        _isLoading = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load form data: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_categoryId == null || _categoryId!.isEmpty) {
      setState(() => _error = 'Please select a category.');
      return;
    }

    final basePrice = double.parse(_basePriceCtrl.text.trim());
    final baseQty = double.parse(_baseQtyCtrl.text.trim());
    final minQty = double.parse(_minQtyCtrl.text.trim());
    final maxQty = _maxQtyCtrl.text.trim().isEmpty
        ? null
        : double.parse(_maxQtyCtrl.text.trim());
    final stepQty = double.parse(_stepQtyCtrl.text.trim());

    if (maxQty != null && maxQty < minQty) {
      setState(() => _error = 'Maximum quantity cannot be less than minimum quantity.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    final payload = <String, dynamic>{
      'categoryId': _categoryId,
      'sku': _skuCtrl.text.trim(),
      'name': _nameCtrl.text.trim(),
      'description': _descCtrl.text.trim(),
      'imageUrl': _imageUrlCtrl.text.trim(),
      'productType': _productType,
      'measurementType': _measurementType,
      'basePrice': basePrice,
      'baseQuantity': baseQty,
      'unitOfMeasure': _unitCtrl.text.trim(),
      'minQuantity': minQty,
      'maxQuantity': maxQty,
      'quantityStep': stepQty,
      'isActive': _isActive,
    };

    try {
      if (widget.isEdit) {
        await widget.session.apiClient
            .updateAdminProduct(widget.productId!, payload);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Product updated successfully.')),
        );
        context.go('/catalog/products/${widget.productId}');
      } else {
        final created =
            await widget.session.apiClient.createAdminProduct(payload);
        final newId = created['data']?['id']?.toString();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Product created successfully.')),
        );
        if (newId != null && newId.isNotEmpty) {
          context.go('/catalog/products/$newId');
        } else {
          context.go('/catalog/products');
        }
      }
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isSaving = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to save product: $e';
        _isSaving = false;
      });
    }
  }

  String? _positiveValidator(String? val, String label) {
    final parsed = double.tryParse(val?.trim() ?? '');
    if (parsed == null || parsed <= 0) {
      return '$label must be > 0';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const AdminLoadingView(label: 'Loading product editor...');
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () => context.go(
                  widget.isEdit
                      ? '/catalog/products/${widget.productId}'
                      : '/catalog/products',
                ),
                icon: const Icon(Icons.arrow_back, size: 16),
                label: const Text('Back'),
              ),
              const SizedBox(width: AppSpacing.space3),
              Text(
                widget.isEdit ? 'Edit Product' : 'Create Shared Product',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkCharcoal,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          if (_error != null) ...[
            AdminErrorBanner(message: _error!),
            const SizedBox(height: AppSpacing.space4),
          ],
          Form(
            key: _formKey,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.space5),
              decoration: BoxDecoration(
                color: AppColors.pureWhite,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _skuCtrl,
                          decoration: const InputDecoration(
                            labelText: 'SKU *',
                            hintText: 'e.g. SL-CAESAR-01',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'SKU is required'
                              : null,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.space4),
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Product Name *',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Name is required'
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.space4),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _categoryId,
                          decoration: const InputDecoration(
                            labelText: 'Category *',
                            border: OutlineInputBorder(),
                          ),
                          items: _categories
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c['id']?.toString(),
                                  child: Text(
                                    '${c['name']} (${c['code']})',
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) => setState(() => _categoryId = val),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.space4),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _productType,
                          decoration: const InputDecoration(
                            labelText: 'Product Type *',
                            border: OutlineInputBorder(),
                          ),
                          items: kProductTypes
                              .map(
                                (t) => DropdownMenuItem(
                                  value: t,
                                  child: Text(productTypeLabel(t)),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _productType = val);
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.space4),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _measurementType,
                          decoration: const InputDecoration(
                            labelText: 'Measurement Type *',
                            border: OutlineInputBorder(),
                          ),
                          items: kMeasurementTypes
                              .map(
                                (m) => DropdownMenuItem(
                                  value: m,
                                  child: Text(measurementTypeLabel(m)),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _measurementType = val);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.space4),
                  TextFormField(
                    controller: _descCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.space4),
                  AdminImageUploadField(
                    apiClient: widget.session.apiClient,
                    controller: _imageUrlCtrl,
                    folder: 'products',
                    label: 'Product Image',
                  ),
                  const SizedBox(height: AppSpacing.space4),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _basePriceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Base Price (₹) *',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) => _positiveValidator(v, 'Base price'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.space3),
                      Expanded(
                        child: TextFormField(
                          controller: _baseQtyCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Base Quantity *',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) =>
                              _positiveValidator(v, 'Base quantity'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.space3),
                      Expanded(
                        child: TextFormField(
                          controller: _unitCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Unit of Measure *',
                            hintText: 'BOWL / GRAM / BOTTLE / UNIT',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Unit is required'
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.space4),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _minQtyCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Min Quantity *',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) =>
                              _positiveValidator(v, 'Min quantity'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.space3),
                      Expanded(
                        child: TextFormField(
                          controller: _maxQtyCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Max Quantity (Optional)',
                            hintText: 'Leave blank for unlimited',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return null;
                            return _positiveValidator(v, 'Max quantity');
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.space3),
                      Expanded(
                        child: TextFormField(
                          controller: _stepQtyCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Quantity Step *',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) =>
                              _positiveValidator(v, 'Quantity step'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.space4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active in Customer Catalogue'),
                    subtitle: const Text(
                      'Inactive products remain preserved for historical orders and recipes.',
                    ),
                    value: _isActive,
                    onChanged: (val) => setState(() => _isActive = val),
                  ),
                  const SizedBox(height: AppSpacing.space4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: _isSaving
                            ? null
                            : () => context.go('/catalog/products'),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: AppSpacing.space3),
                      FilledButton(
                        onPressed: _isSaving ? null : _save,
                        child: Text(
                          _isSaving
                              ? 'Saving...'
                              : (widget.isEdit
                                  ? 'Save Changes'
                                  : 'Create Product'),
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
