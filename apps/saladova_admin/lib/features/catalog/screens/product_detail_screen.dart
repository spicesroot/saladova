import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/design/admin_design_system.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../catalog_helpers.dart';
import '../widgets/catalog_category_dialog.dart';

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
    if (p == null || _isMutating) return;
    final nextActive = !(p['isActive'] == true);
    setState(() => _isMutating = true);
    try {
      final res = await widget.session.apiClient
          .updateAdminProductStatus(widget.productId, nextActive);
      final updated = res['data'] as Map<String, dynamic>?;
      if (!mounted) return;
      setState(() {
        if (updated != null && updated.isNotEmpty) {
          _product = updated;
        } else {
          _product = {...p, 'isActive': nextActive};
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextActive ? 'Product activated.' : 'Product archived/deactivated.',
          ),
        ),
      );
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
    final savedCount = (p['_count']?['savedProducts'] as num?)?.toInt() ?? 0;
    final category =
        (p['category'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final division = resolveDivisionFromCategory(category);
    final divisionTitle = divisionDisplayTitle(division);
    final categoryId = p['categoryId']?.toString() ?? '';
    final backRoute = categoryId.isNotEmpty
        ? '/catalog/products?division=$division&categoryId=$categoryId'
        : '/catalog/products';
    final imageUrl = resolveCatalogImageUrl(p['imageUrl']?.toString());
    final categoryIcon = resolveCategoryIconData(category);
    final basePrice = parseCatalogDouble(p['basePrice']);
    final meta = (p['metadataJson'] as Map<String, dynamic>?) ?? {};
    final allergens = (meta['allergens'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];
    final dressing = meta['dressingPairing']?.toString().trim() ?? '';
    final shortDesc = p['shortDescription']?.toString().trim() ?? '';
    final fullDesc = p['description']?.toString().trim() ?? '';
    final brand = p['brand']?.toString().trim() ?? '';
    final portionLabel = p['portionLabel']?.toString().trim() ?? '';
    final customTag = p['tag']?.toString().trim() ?? '';

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Action Header
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => context.go(backRoute),
                    icon: const Icon(Icons.arrow_back_rounded, size: 17),
                    label: const Text('Back to Products'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AdminColors.textPrimary,
                      side: const BorderSide(color: AdminColors.cardBorder),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  AdminStatusBadge(
                    label: divisionTitle,
                    tone: division == kDivisionPantryStore
                        ? AdminBadgeTone.warning
                        : AdminBadgeTone.purple,
                  ),
                ],
              ),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isMutating ? null : _toggleStatus,
                    icon: Icon(
                      isActive
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 17,
                    ),
                    label: Text(isActive ? 'Hide / Deactivate' : 'Activate'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isActive
                          ? AdminColors.warningText
                          : AdminColors.successText,
                      side: BorderSide(
                        color: isActive
                            ? AdminColors.warningText.withValues(alpha: 0.35)
                            : AdminColors.successText.withValues(alpha: 0.35),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _isMutating
                        ? null
                        : () async {
                            final deleted = await confirmAndDeleteAdminProduct(
                              context: context,
                              session: widget.session,
                              product: p,
                              onDeactivatedInstead: _load,
                            );
                            if (deleted && orderCount == 0 && context.mounted) {
                              context.go(backRoute);
                            }
                          },
                    icon: const Icon(Icons.delete_outline_rounded, size: 17),
                    label: const Text('Delete'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AdminColors.errorText,
                      side: BorderSide(
                        color: AdminColors.errorText.withValues(alpha: 0.35),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _isMutating
                        ? null
                        : () => context.go(
                              '/catalog/products/new?duplicateFrom=${widget.productId}',
                            ),
                    icon: const Icon(Icons.copy_all_outlined, size: 17),
                    label: const Text('Duplicate'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF7652C8),
                      side: BorderSide(
                        color: const Color(0xFF7652C8).withValues(alpha: 0.35),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () =>
                        context.go('/catalog/products/${widget.productId}/edit'),
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Edit Product'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7652C8),
                      foregroundColor: AppColors.pureWhite,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Main Two-Column Hero Section
          AdminSurfaceCard(
            padding: const EdgeInsets.all(22),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 780;

                final imageBox = Container(
                  height: isWide ? 330 : 240,
                  width: isWide ? 340 : double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F0FF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFEAE7F2)),
                  ),
                  child: imageUrl.isNotEmpty
                      ? Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _ProductHeroFallback(
                            icon: categoryIcon,
                            label: category['name']?.toString() ?? 'Product',
                          ),
                        )
                      : _ProductHeroFallback(
                          icon: categoryIcon,
                          label: category['name']?.toString() ?? 'Product',
                        ),
                );

                final detailsColumn = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF5F0FF),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFEAE7F2)),
                          ),
                          child: Text(
                            p['sku']?.toString() ?? '',
                            style: AppTypography.caption.copyWith(
                              color: const Color(0xFF7652C8),
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        CatalogStatusBadge(isActive: isActive),
                        if (customTag.isNotEmpty)
                          AdminStatusBadge(
                            label: customTag,
                            tone: AdminBadgeTone.info,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      p['name']?.toString() ?? '',
                      style: AppTypography.heading1.copyWith(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF272139),
                      ),
                    ),
                    if (shortDesc.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        shortDesc,
                        style: AppTypography.bodyBase.copyWith(
                          color: AdminColors.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8F7FC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFEAE7F2)),
                      ),
                      child: Wrap(
                        spacing: 24,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Base Price',
                                style: AppTypography.caption.copyWith(
                                  color: AdminColors.textMuted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formatCatalogPrice(p['basePrice']),
                                style: AppTypography.heading1.copyWith(
                                  fontSize: 22,
                                  color: const Color(0xFF7652C8),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Base Unit',
                                style: AppTypography.caption.copyWith(
                                  color: AdminColors.textMuted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${formatCatalogNumber(p['baseQuantity'])} ${p['unitOfMeasure'] ?? 'UNIT'}',
                                style: AppTypography.bodyBase.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF272139),
                                ),
                              ),
                            ],
                          ),
                          if (portionLabel.isNotEmpty)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Serving / Portion',
                                  style: AppTypography.caption.copyWith(
                                    color: AdminColors.textMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  portionLabel,
                                  style: AppTypography.bodyBase.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF272139),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _SpecItem(
                          'Category',
                          '${category['name'] ?? '-'} (${category['code'] ?? '-'})',
                        ),
                        _SpecItem(
                          'Product Type',
                          productTypeLabel(p['productType']?.toString()),
                        ),
                        _SpecItem(
                          'Measurement',
                          measurementTypeLabel(
                            p['measurementType']?.toString(),
                          ),
                        ),
                        if (brand.isNotEmpty) _SpecItem('Brand', brand),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        AdminStatusBadge(
                          label: p['isVeg'] != false ? 'Vegetarian' : 'Non-Veg',
                          tone: p['isVeg'] != false
                              ? AdminBadgeTone.success
                              : AdminBadgeTone.warning,
                        ),
                        if (p['isHighProtein'] == true)
                          const AdminStatusBadge(
                            label: 'High Protein',
                            tone: AdminBadgeTone.info,
                          ),
                        if (p['isSpicy'] == true)
                          const AdminStatusBadge(
                            label: 'Spicy',
                            tone: AdminBadgeTone.warning,
                          ),
                        if (p['isFeatured'] == true)
                          const AdminStatusBadge(
                            label: 'Featured',
                            tone: AdminBadgeTone.purple,
                          ),
                        if (p['isCustomizable'] != false)
                          const AdminStatusBadge(
                            label: 'Customizable',
                            tone: AdminBadgeTone.neutral,
                          ),
                      ],
                    ),
                  ],
                );

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      imageBox,
                      const SizedBox(width: 24),
                      Expanded(child: detailsColumn),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    imageBox,
                    const SizedBox(height: 18),
                    detailsColumn,
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 18),

          // Description & Ordering Bounds
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth >= 780;
              final descCard = AdminSurfaceCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Description & Product Notes',
                      style: AppTypography.heading3.copyWith(
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF272139),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      fullDesc.isNotEmpty
                          ? fullDesc
                          : 'No detailed description provided yet.',
                      style: AppTypography.bodyBase.copyWith(
                        color: fullDesc.isNotEmpty
                            ? AdminColors.textSecondary
                            : AdminColors.textMuted,
                        height: 1.5,
                      ),
                    ),
                    if (allergens.isNotEmpty || dressing.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        children: [
                          if (allergens.isNotEmpty)
                            _SpecItem('Allergens', allergens.join(', ')),
                          if (dressing.isNotEmpty)
                            _SpecItem('Dressing Pairing', dressing),
                        ],
                      ),
                    ],
                    if ((p['imageUrl']?.toString() ?? '').isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        'Image Path: ${p['imageUrl']}',
                        style: AppTypography.caption.copyWith(
                          color: AdminColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              );

              final boundsCard = AdminSurfaceCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ordering Bounds & References',
                      style: AppTypography.heading3.copyWith(
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF272139),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 16,
                      runSpacing: 12,
                      children: [
                        _SpecItem(
                          'Minimum Quantity',
                          '${formatCatalogNumber(p['minQuantity'])} ${p['unitOfMeasure'] ?? ''}',
                        ),
                        _SpecItem(
                          'Maximum Quantity',
                          p['maxQuantity'] != null
                              ? '${formatCatalogNumber(p['maxQuantity'])} ${p['unitOfMeasure'] ?? ''}'
                              : 'No limit',
                        ),
                        _SpecItem(
                          'Quantity Step',
                          '${formatCatalogNumber(p['quantityStep'])} ${p['unitOfMeasure'] ?? ''}',
                        ),
                        _SpecItem(
                          'References',
                          '$orderCount order item(s) · $recipeCount recipe(s) · $savedCount saved',
                        ),
                      ],
                    ),
                  ],
                ),
              );

              if (twoCols) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: descCard),
                    const SizedBox(width: 18),
                    Expanded(flex: 2, child: boundsCard),
                  ],
                );
              }
              return Column(
                children: [
                  descCard,
                  const SizedBox(height: 14),
                  boundsCard,
                ],
              );
            },
          ),
          const SizedBox(height: 18),

          // Quantity-Based Pricing Tiers Section
          AdminSurfaceCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quantity-Based Pricing Tiers',
                          style: AppTypography.heading3.copyWith(
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF272139),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Configure volume pricing breaks (minQty–maxQty). Overlapping ranges are rejected automatically.',
                          style: AppTypography.bodySmall.copyWith(
                            color: AdminColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      onPressed: _isMutating ? null : () => _openTierModal(),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Add Tier'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7652C8),
                        foregroundColor: AppColors.pureWhite,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (tiers.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F7FC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFEAE7F2)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.sell_outlined,
                          size: 18,
                          color: Color(0xFF7652C8),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'No volume tiers configured — orders use the base price (${formatCatalogPrice(p['basePrice'])} per ${formatCatalogNumber(p['baseQuantity'])} ${p['unitOfMeasure'] ?? 'unit'}).',
                            style: AppTypography.bodySmall.copyWith(
                              color: AdminColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: tiers.map((tier) {
                      final minQ = parseCatalogInt(tier['minQty']);
                      final maxQ = tier['maxQty'] != null
                          ? '${parseCatalogInt(tier['maxQty'])}'
                          : '∞';
                      final unitPrice = parseCatalogDouble(tier['unitPrice']);
                      final savingsPct = basePrice > 0 && unitPrice < basePrice
                          ? (((basePrice - unitPrice) / basePrice) * 100).round()
                          : 0;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8F7FC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFEAE7F2)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 10,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Qty $minQ – $maxQ ${p['unitOfMeasure'] ?? 'UNIT'}',
                                    style: AppTypography.bodyBase.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF272139),
                                    ),
                                  ),
                                  if (savingsPct > 0)
                                    AdminStatusBadge(
                                      label: 'Save $savingsPct%',
                                      tone: AdminBadgeTone.success,
                                    ),
                                ],
                              ),
                            ),
                            Text(
                              '${formatCatalogPrice(tier['unitPrice'])} / unit',
                              style: AppTypography.bodyBase.copyWith(
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF7652C8),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Edit Tier',
                              onPressed: _isMutating
                                  ? null
                                  : () => _openTierModal(tier),
                              icon: const Icon(Icons.edit_outlined, size: 18),
                            ),
                            IconButton(
                              tooltip: 'Delete Tier',
                              onPressed:
                                  _isMutating ? null : () => _deleteTier(tier),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: AdminColors.errorText,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductHeroFallback extends StatelessWidget {
  final IconData icon;
  final String label;

  const _ProductHeroFallback({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F0FF),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.pureWhite,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFEAE7F2)),
                boxShadow: AdminShadows.card,
              ),
              child: Icon(
                icon,
                size: 34,
                color: const Color(0xFF7652C8),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              style: AppTypography.bodySmall.copyWith(
                color: AdminColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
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
