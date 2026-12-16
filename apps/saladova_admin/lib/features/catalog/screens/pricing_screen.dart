import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../catalog_helpers.dart';

class PricingScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const PricingScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<PricingScreen> createState() => _PricingScreenState();
}

class _PricingScreenState extends State<PricingScreen> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _products = [];
  bool _isLoading = true;
  bool _isMutating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PricingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _load();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final query = <String, String>{
      if (_searchCtrl.text.trim().isNotEmpty) 'search': _searchCtrl.text.trim(),
    };
    final cached = widget.session.apiClient.peekCachedGet(
      '/admin/catalog/pricing-tiers',
      query: query.isEmpty ? null : query,
    );
    if (cached != null) {
      setState(() {
        _products = (cached['data'] as List<dynamic>? ?? [])
            .cast<Map<String, dynamic>>();
        _isLoading = false;
        _error = null;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await widget.session.apiClient
          .getAdminPricingCatalog(search: _searchCtrl.text);
      if (!mounted) return;
      setState(() {
        _products = list.cast<Map<String, dynamic>>();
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
        _error = 'Failed to load pricing catalog: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _editBasePriceModal(Map<String, dynamic> product) async {
    final priceCtrl = TextEditingController(
      text: formatCatalogNumber(product['basePrice']),
    );
    final qtyCtrl = TextEditingController(
      text: formatCatalogNumber(product['baseQuantity']),
    );
    final unitCtrl = TextEditingController(
      text: product['unitOfMeasure']?.toString() ?? 'UNIT',
    );
    final formKey = GlobalKey<FormState>();
    String? modalError;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text('Update Base Price — ${product['name']}'),
          content: SizedBox(
            width: 380,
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
                    controller: priceCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Base Price (₹) *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final d = double.tryParse(v?.trim() ?? '');
                      return (d == null || d <= 0) ? 'Must be > 0' : null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.space3),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: qtyCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Base Qty *',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) {
                            final d = double.tryParse(v?.trim() ?? '');
                            return (d == null || d <= 0) ? 'Must be > 0' : null;
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.space3),
                      Expanded(
                        child: TextFormField(
                          controller: unitCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Unit *',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Required'
                              : null,
                        ),
                      ),
                    ],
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
                      setModalState(() {
                        saving = true;
                        modalError = null;
                      });
                      try {
                        await widget.session.apiClient.updateAdminProduct(
                          product['id'].toString(),
                          {
                            'basePrice': double.parse(priceCtrl.text.trim()),
                            'baseQuantity': double.parse(qtyCtrl.text.trim()),
                            'unitOfMeasure': unitCtrl.text.trim(),
                          },
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) _load();
                      } on AdminApiException catch (e) {
                        setModalState(() {
                          modalError = e.message;
                          saving = false;
                        });
                      } catch (e) {
                        setModalState(() {
                          modalError = 'Failed to update price: $e';
                          saving = false;
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openTierModal(
    Map<String, dynamic> product, [
    Map<String, dynamic>? existing,
  ]) async {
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
          title: Text(
            '${isEdit ? 'Edit' : 'Add'} Tier — ${product['name']}',
          ),
          content: SizedBox(
            width: 380,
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
                      hintText: 'Leave blank for unlimited',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      final parsed = int.tryParse(v.trim());
                      return (parsed == null || parsed < 1)
                          ? 'Enter an integer >= 1'
                          : null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.space3),
                  TextFormField(
                    controller: priceCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Unit Price (₹) *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final parsed = double.tryParse(v?.trim() ?? '');
                      return (parsed == null || parsed <= 0)
                          ? 'Must be > 0'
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
                            product['id'].toString(),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Catalogue Pricing & Quantity Tiers',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.darkCharcoal,
          ),
        ),
        const SizedBox(height: AppSpacing.space2),
        const CatalogInfoNotice(
          icon: Icons.info_outline,
          text:
              'Pricing Tiers represent quantity-based price breaks (minQty–maxQty) for each shared product. Separate named pack-size variants and per-channel pricing are not separate schema entities.',
        ),
        const SizedBox(height: AppSpacing.space4),
        Row(
          children: [
            SizedBox(
              width: 300,
              child: TextField(
                controller: _searchCtrl,
                onSubmitted: (_) => _load(),
                decoration: InputDecoration(
                  hintText: 'Filter by product name or SKU...',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _searchCtrl.clear();
                            _load();
                          },
                        )
                      : null,
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.space3),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Apply'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.space4),
        if (_error != null) ...[
          AdminErrorBanner(message: _error!, onRetry: _load),
          const SizedBox(height: AppSpacing.space4),
        ],
        Expanded(
          child: _isLoading
              ? const AdminLoadingView(label: 'Loading pricing catalogue...')
              : _products.isEmpty
                  ? const AdminEmptyState(
                      icon: Icons.sell_outlined,
                      title: 'No products found',
                      subtitle: 'Try clearing the search filter.',
                    )
                  : ListView.separated(
                      itemCount: _products.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.space3),
                      itemBuilder: (context, index) {
                        final p = _products[index];
                        final id = p['id']?.toString() ?? '';
                        final tiers = (p['pricingTiers'] as List<dynamic>? ?? [])
                            .cast<Map<String, dynamic>>();

                        return Container(
                          padding: const EdgeInsets.all(AppSpacing.space4),
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusMd),
                            border: Border.all(color: AppColors.borderSubtle),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Wrap(
                                      spacing: 10,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        InkWell(
                                          onTap: () =>
                                              context.go('/catalog/products/$id'),
                                          child: Text(
                                            p['name']?.toString() ?? '',
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.darkCharcoal,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          p['sku']?.toString() ?? '',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontFamily: 'monospace',
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                        CatalogStatusBadge(
                                          isActive: p['isActive'] == true,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    'Base: ${formatCatalogPrice(p['basePrice'])} / ${formatCatalogNumber(p['baseQuantity'])} ${p['unitOfMeasure'] ?? 'UNIT'}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.darkCharcoal,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.space2),
                                  OutlinedButton(
                                    onPressed: _isMutating
                                        ? null
                                        : () => _editBasePriceModal(p),
                                    child: const Text('Edit Base Price'),
                                  ),
                                  const SizedBox(width: AppSpacing.space2),
                                  FilledButton.tonalIcon(
                                    onPressed: _isMutating
                                        ? null
                                        : () => _openTierModal(p),
                                    icon: const Icon(Icons.add, size: 16),
                                    label: const Text('Add Tier'),
                                  ),
                                ],
                              ),
                              if (tiers.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.space3),
                                const Divider(height: 1),
                                const SizedBox(height: AppSpacing.space2),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: tiers.map((tier) {
                                    final minQ = parseCatalogInt(tier['minQty']);
                                    final maxQ = tier['maxQty'] != null
                                        ? '${parseCatalogInt(tier['maxQty'])}'
                                        : '∞';
                                    return Chip(
                                      label: Text(
                                        'Qty $minQ–$maxQ → ${formatCatalogPrice(tier['unitPrice'])}',
                                      ),
                                      deleteIcon: const Icon(
                                        Icons.close,
                                        size: 16,
                                      ),
                                      onDeleted: _isMutating
                                          ? null
                                          : () => _deleteTier(tier),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
