import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../catalog_helpers.dart';

class ProductDetailScreen extends StatefulWidget {
  final AdminSessionController session;
  final String productId;
  final int refreshToken;

  const ProductDetailScreen({
    super.key,
    required this.session,
    required this.productId,
    this.refreshToken = 0,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  Map<String, dynamic>? _product;
  bool _isLoading = true;
  bool _isMutating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ProductDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken ||
        oldWidget.productId != widget.productId) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data =
          await widget.session.apiClient.getAdminProductDetail(widget.productId);
      if (!mounted) return;
      setState(() {
        _product = data;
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
        _error = 'Failed to load product: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleStatus() async {
    final p = _product;
    if (p == null) return;
    final nextActive = !(p['isActive'] == true);
    setState(() => _isMutating = true);
    try {
      await widget.session.apiClient
          .updateAdminProductStatus(widget.productId, nextActive);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextActive ? 'Product activated.' : 'Product archived/deactivated.',
          ),
        ),
      );
      await _load();
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _openTierModal([Map<String, dynamic>? existing]) async {
    final isEdit = existing != null;
    final minCtrl = TextEditingController(
      text: existing != null ? '${parseCatalogInt(existing['minQty'], 1)}' : '',
    );
    final maxCtrl = TextEditingController(
      text: existing?['maxQty'] != null
          ? '${parseCatalogInt(existing!['maxQty'])}'
          : '',
    );
    final priceCtrl = TextEditingController(
      text: existing != null ? formatCatalogNumber(existing['unitPrice']) : '',
    );
    final formKey = GlobalKey<FormState>();
    String? modalError;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(isEdit ? 'Edit Pricing Tier' : 'Add Quantity Pricing Tier'),
          content: SizedBox(
            width: 400,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (modalError != null) ...[
                    AdminErrorBanner(message: modalError!),
                    const SizedBox(height: AppSpacing.space3),
                  ],
                  TextFormField(
                    controller: minCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Min Quantity *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final parsed = int.tryParse(v?.trim() ?? '');
                      return (parsed == null || parsed < 1)
                          ? 'Enter an integer >= 1'
                          : null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.space3),
                  TextFormField(
                    controller: maxCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Max Quantity (Optional)',
                      hintText: 'Leave blank for open-ended tier',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      final parsed = int.tryParse(v.trim());
                      return (parsed == null || parsed < 1)
                          ? 'Enter a valid integer >= 1'
                          : null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.space3),
                  TextFormField(
                    controller: priceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Unit Price (₹) *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final parsed = double.tryParse(v?.trim() ?? '');
                      return (parsed == null || parsed <= 0)
                          ? 'Enter a positive price'
                          : null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      final minQty = int.parse(minCtrl.text.trim());
                      final maxQty = maxCtrl.text.trim().isEmpty
                          ? null
                          : int.parse(maxCtrl.text.trim());
                      final unitPrice = double.parse(priceCtrl.text.trim());

                      if (maxQty != null && maxQty < minQty) {
                        setModalState(() {
                          modalError = 'Max quantity cannot be less than Min quantity.';
                        });
                        return;
                      }

                      setModalState(() {
                        saving = true;
                        modalError = null;
                      });
                      try {
                        if (isEdit) {
                          await widget.session.apiClient.updatePricingTier(
                            existing['id'].toString(),
                            minQty: minQty,
                            maxQty: maxQty,
                            unitPrice: unitPrice,
                          );
                        } else {
                          await widget.session.apiClient.createPricingTier(
                            widget.productId,
                            minQty: minQty,
                            maxQty: maxQty,
                            unitPrice: unitPrice,
                          );
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) _load();
                      } on AdminApiException catch (e) {
                        setModalState(() {
                          modalError = e.message;
                          saving = false;
                        });
                      } catch (e) {
                        setModalState(() {
                          modalError = 'Failed to save tier: $e';
                          saving = false;
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Tier'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteTier(Map<String, dynamic> tier) async {
    setState(() => _isMutating = true);
    try {
      await widget.session.apiClient
          .deletePricingTier(tier['id'].toString());
      if (!mounted) return;
      await _load();
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const AdminLoadingView(label: 'Loading product details...');
    }
    if (_error != null) {
      return AdminErrorBanner(message: _error!, onRetry: _load);
    }
    final p = _product;
    if (p == null) {
      return const AdminEmptyState(
        icon: Icons.error_outline,
        title: 'Product not found',
        subtitle: 'The requested product could not be loaded.',
      );
    }

    final isActive = p['isActive'] == true;
    final tiers =
        (p['pricingTiers'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
    final orderCount = (p['_count']?['orderItems'] as num?)?.toInt() ?? 0;
    final recipeCount = (p['_count']?['recipes'] as num?)?.toInt() ?? 0;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.space3,
            runSpacing: AppSpacing.space3,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => context.go('/catalog/products'),
                    icon: const Icon(Icons.arrow_back, size: 16),
                    label: const Text('All Products'),
                  ),
                  const SizedBox(width: AppSpacing.space3),
                  Text(
                    p['name']?.toString() ?? '',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.space2),
                  CatalogStatusBadge(isActive: isActive),
                ],
              ),
              Wrap(
                spacing: AppSpacing.space2,
                children: [
                  OutlinedButton.icon(
                    onPressed: () =>
                        context.go('/catalog/products/${widget.productId}/edit'),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit Product'),
                  ),
                  OutlinedButton(
                    onPressed: _isMutating ? null : _toggleStatus,
                    child: Text(isActive ? 'Deactivate' : 'Activate'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          Container(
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
                Wrap(
                  spacing: 24,
                  runSpacing: 12,
                  children: [
                    _SpecItem('SKU', p['sku']?.toString() ?? ''),
                    _SpecItem(
                      'Category',
                      '${p['category']?['name'] ?? '-'} (${p['category']?['code'] ?? '-'})',
                    ),
                    _SpecItem(
                      'Product Type',
                      productTypeLabel(p['productType']?.toString()),
                    ),
                    _SpecItem(
                      'Measurement',
                      measurementTypeLabel(p['measurementType']?.toString()),
                    ),
                    _SpecItem('Base Price', formatCatalogPrice(p['basePrice'])),
                    _SpecItem(
                      'Base Unit',
                      '${formatCatalogNumber(p['baseQuantity'])} ${p['unitOfMeasure'] ?? 'UNIT'}',
                    ),
                    _SpecItem(
                      'Min / Max / Step',
                      '${formatCatalogNumber(p['minQuantity'])} / ${p['maxQuantity'] != null ? formatCatalogNumber(p['maxQuantity']) : '∞'} / ${formatCatalogNumber(p['quantityStep'])}',
                    ),
                    _SpecItem(
                      'References',
                      '$orderCount orders · $recipeCount recipes',
                    ),
                  ],
                ),
                if ((p['description']?.toString() ?? '').isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.space4),
                  const Text(
                    'Description',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    p['description'].toString(),
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                ],
                if ((p['imageUrl']?.toString() ?? '').isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.space3),
                  Text(
                    'Image reference: ${p['imageUrl']}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.space5),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Quantity-Based Pricing Tiers',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Configure volume pricing breaks (minQty–maxQty). Overlapping ranges are rejected automatically.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                  ),
                ],
              ),
              FilledButton.icon(
                onPressed: _isMutating ? null : () => _openTierModal(),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add Tier'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space3),
          if (tiers.isEmpty)
            const AdminEmptyState(
              icon: Icons.sell_outlined,
              title: 'No quantity tiers configured',
              subtitle:
                  'Orders use the product base price unless quantity-based pricing tiers are added.',
            )
          else
            ...tiers.map((tier) {
              final minQ = parseCatalogInt(tier['minQty']);
              final maxQ = tier['maxQty'] != null
                  ? '${parseCatalogInt(tier['maxQty'])}'
                  : '∞';
              return Container(
                margin: const EdgeInsets.only(bottom: AppSpacing.space2),
                padding: const EdgeInsets.all(AppSpacing.space3),
                decoration: BoxDecoration(
                  color: AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Qty $minQ – $maxQ ${p['unitOfMeasure'] ?? 'UNIT'}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                    ),
                    Text(
                      '${formatCatalogPrice(tier['unitPrice'])} / unit',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkCharcoal,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.space3),
                    IconButton(
                      tooltip: 'Edit Tier',
                      onPressed:
                          _isMutating ? null : () => _openTierModal(tier),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                    ),
                    IconButton(
                      tooltip: 'Delete Tier',
                      onPressed: _isMutating ? null : () => _deleteTier(tier),
                      icon: const Icon(Icons.delete_outline, size: 18),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _SpecItem extends StatelessWidget {
  final String label;
  final String value;

  const _SpecItem(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 190,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.darkCharcoal,
            ),
          ),
        ],
      ),
    );
  }
}
