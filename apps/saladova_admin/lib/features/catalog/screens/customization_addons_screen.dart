import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_image_field.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../catalog_helpers.dart';

class _AddOnDraft {
  final String id;
  final TextEditingController nameCtrl;
  final TextEditingController gramsCtrl;
  final TextEditingController priceCtrl;
  final TextEditingController imageCtrl;
  String categoryKey;
  String websiteSubCategory;
  bool isVeg;
  bool isActive;

  _AddOnDraft({
    required this.id,
    required String name,
    required int grams,
    required double price,
    required String imagePath,
    required this.categoryKey,
    required this.websiteSubCategory,
    required this.isVeg,
    required this.isActive,
  })  : nameCtrl = TextEditingController(text: name),
        gramsCtrl = TextEditingController(text: grams.toString()),
        priceCtrl = TextEditingController(text: price.toStringAsFixed(0)),
        imageCtrl = TextEditingController(text: imagePath);

  factory _AddOnDraft.fromJson(Map<String, dynamic> json) {
    return _AddOnDraft(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      grams: (json['grams'] as num?)?.toInt() ?? 40,
      price: (json['price'] as num?)?.toDouble() ?? 35,
      imagePath: (json['imagePath'] ?? '').toString(),
      categoryKey: (json['categoryKey'] ?? 'TOPPINGS').toString(),
      websiteSubCategory:
          (json['websiteSubCategory'] ?? 'FRESH_VEGGIES').toString(),
      isVeg: json['isVeg'] != false,
      isActive: json['isActive'] != false,
    );
  }

  Map<String, dynamic> toPayload(int order) => {
        'id': id,
        'name': nameCtrl.text.trim(),
        'categoryKey': categoryKey,
        'websiteSubCategory': websiteSubCategory,
        'grams': (int.tryParse(gramsCtrl.text.trim()) ?? 40).clamp(1, 100000),
        'price': (double.tryParse(priceCtrl.text.trim()) ?? 0).clamp(0.0, 1000000.0),
        'imagePath': imageCtrl.text.trim(),
        'isVeg': isVeg,
        'displayOrder': order,
        'isActive': isActive,
      };

  void dispose() {
    nameCtrl.dispose();
    gramsCtrl.dispose();
    priceCtrl.dispose();
    imageCtrl.dispose();
  }
}

class CustomizationAddOnsScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;
  final String? categoryId;
  final String? categoryName;
  final String? division;

  const CustomizationAddOnsScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
    this.categoryId,
    this.categoryName,
    this.division,
  });

  @override
  State<CustomizationAddOnsScreen> createState() =>
      _CustomizationAddOnsScreenState();
}

class _CustomizationAddOnsScreenState extends State<CustomizationAddOnsScreen> {
  static const List<Map<String, String>> _mobileGroups = [
    {'value': 'TOPPINGS', 'label': 'Extra Toppings'},
    {'value': 'PROTEIN', 'label': 'Extra Protein'},
    {'value': 'CHEESE', 'label': 'Extra Cheese'},
    {'value': 'FRUITS_NUTS', 'label': 'Extra Fruits & Nuts'},
    {'value': 'DIPS', 'label': 'Extra Dips & Dressings'},
  ];

  static const List<Map<String, String>> _websiteSubCategories = [
    {'value': 'FRESH_VEGGIES', 'label': 'Fresh Veggies'},
    {'value': 'ROASTED_CHARRED', 'label': 'Roasted & Charred'},
    {'value': 'SUNDRIED_DRIED', 'label': 'Sun-Dried & Dried'},
    {'value': 'POULTRY_MEATS', 'label': 'Poultry & Savory'},
    {'value': 'EGGS_PANEER', 'label': 'Eggs & Paneer'},
    {'value': 'ARTISAN_CHEESE', 'label': 'Artisan Cheeses'},
    {'value': 'AVOCADO_TROPICAL', 'label': 'Avocado & Grilled Fruit'},
    {'value': 'ORCHARD_FRUITS', 'label': 'Orchard & Citrus'},
    {'value': 'HERB_SALSA_DIPS', 'label': 'Salsa & Herb Dips'},
    {'value': 'CREAMY_SPICY_DRESSINGS', 'label': 'Creamy & Spicy Dips'},
  ];

  final List<_AddOnDraft> _items = [];
  String _filterGroup = 'ALL';
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;
  late String _resolvedCategoryName;
  int _nextTempId = 0;

  bool get _isCategoryMode =>
      widget.categoryId != null && widget.categoryId!.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _resolvedCategoryName = (widget.categoryName ?? '').trim().isNotEmpty
        ? widget.categoryName!.trim()
        : 'Category';
    _load();
  }

  @override
  void didUpdateWidget(CustomizationAddOnsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken ||
        oldWidget.categoryId != widget.categoryId) {
      if ((widget.categoryName ?? '').trim().isNotEmpty) {
        _resolvedCategoryName = widget.categoryName!.trim();
      }
      _load();
    }
  }

  @override
  void dispose() {
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      List<dynamic> raw;
      if (_isCategoryMode) {
        final res = await widget.session.apiClient
            .getCategoryAddOns(widget.categoryId!);
        final cat = res['category'] as Map<String, dynamic>?;
        final catName = (cat?['name'] ?? '').toString().trim();
        if (catName.isNotEmpty) {
          _resolvedCategoryName = catName;
        }
        raw = (res['items'] as List<dynamic>?) ?? [];
      } else {
        raw = await widget.session.apiClient.getCustomizationAddOns();
      }
      if (!mounted) return;
      setState(() {
        for (final i in _items) {
          i.dispose();
        }
        _items
          ..clear()
          ..addAll(
            raw.whereType<Map<String, dynamic>>().map(_AddOnDraft.fromJson),
          );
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
        _error = _isCategoryMode
            ? 'Failed to load $_resolvedCategoryName ingredients & toppings: $e'
            : 'Failed to load salad add-ons: $e';
        _isLoading = false;
      });
    }
  }

  void _addItem() {
    setState(() {
      _items.insert(
        0,
        _AddOnDraft(
          id: 'addon-${DateTime.now().millisecondsSinceEpoch}-${_nextTempId++}',
          name: _isCategoryMode
              ? 'New $_resolvedCategoryName Item'
              : 'New Extra Topping',
          grams: 40,
          price: 40,
          imagePath: _isCategoryMode
              ? ''
              : 'assets/images/ingredients/addon_broccoli.webp',
          categoryKey: _filterGroup == 'ALL' ? 'TOPPINGS' : _filterGroup,
          websiteSubCategory: 'FRESH_VEGGIES',
          isVeg: true,
          isActive: true,
        ),
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'New item added at top. Enter details, select group, and click Save & Publish.',
        ),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _save() async {
    for (final i in _items) {
      if (i.nameCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Every item must have a name.')),
        );
        return;
      }
    }
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      final payload = <Map<String, dynamic>>[];
      for (var idx = 0; idx < _items.length; idx++) {
        payload.add(_items[idx].toPayload(idx + 1));
      }
      final List<dynamic> updated;
      if (_isCategoryMode) {
        final res = await widget.session.apiClient
            .updateCategoryAddOns(widget.categoryId!, payload);
        updated = (res['items'] as List<dynamic>?) ?? [];
      } else {
        updated =
            await widget.session.apiClient.updateCustomizationAddOns(payload);
      }
      if (!mounted) return;
      setState(() {
        for (final i in _items) {
          i.dispose();
        }
        _items
          ..clear()
          ..addAll(
            updated
                .whereType<Map<String, dynamic>>()
                .map(_AddOnDraft.fromJson),
          );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isCategoryMode
                ? '$_resolvedCategoryName ingredients & toppings saved & published.'
                : 'Customize Your Salad add-ons published to Website, Android & iOS.',
          ),
        ),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Failed to save items: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return AdminLoadingView(
        label: _isCategoryMode
            ? 'Loading $_resolvedCategoryName ingredients & toppings...'
            : 'Loading Customize Your Salad items...',
      );
    }

    final filtered = _filterGroup == 'ALL'
        ? _items
        : _items.where((i) => i.categoryKey == _filterGroup).toList();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isCategoryMode
                        ? '$_resolvedCategoryName — Ingredients & Toppings'
                        : 'Customize Your Salad — Extra Toppings & Add-Ons',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _isCategoryMode
                        ? 'Manage independent ingredients and toppings exclusively for $_resolvedCategoryName.'
                        : 'Manage Extra Toppings, Extra Protein, Extra Cheese, Extra Fruits & Nuts, and Extra Dips across Website & Mobile Apps.',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (_isCategoryMode)
                    OutlinedButton.icon(
                      onPressed: () {
                        final divQuery = (widget.division ?? '').trim().isNotEmpty
                            ? '&division=${Uri.encodeComponent(widget.division!.trim())}'
                            : '';
                        context.go(
                          '/catalog/products?categoryId=${widget.categoryId}$divQuery',
                        );
                      },
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: Text('Back to $_resolvedCategoryName'),
                    ),
                  OutlinedButton.icon(
                    onPressed: _addItem,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add Topping / Add-On'),
                  ),
                  FilledButton.icon(
                    onPressed: _isSaving ? null : _save,
                    icon: const Icon(Icons.publish_rounded, size: 18),
                    label: Text(_isSaving ? 'Publishing...' : 'Save & Publish'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space3),
          CatalogInfoNotice(
            icon: Icons.tune_outlined,
            text: _isCategoryMode
                ? 'Each category maintains its own independent ingredients & toppings collection. Changes saved here apply only to $_resolvedCategoryName.'
                : 'All 26 existing Customize Your Salad items are pre-populated. Weight (g/ml), price, veg/non-veg status, and images sync live to Website & Mobile.',
          ),
          const SizedBox(height: AppSpacing.space3),
          if (_error != null) ...[
            AdminErrorBanner(message: _error!, onRetry: _load),
            const SizedBox(height: AppSpacing.space3),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text('All (${_items.length})'),
                selected: _filterGroup == 'ALL',
                onSelected: (_) => setState(() => _filterGroup = 'ALL'),
              ),
              ..._mobileGroups.map((g) {
                final count = _items
                    .where((i) => i.categoryKey == g['value'])
                    .length;
                return ChoiceChip(
                  label: Text('${g['label']} ($count)'),
                  selected: _filterGroup == g['value'],
                  onSelected: (_) =>
                      setState(() => _filterGroup = g['value']!),
                );
              }),
            ],
          ),
          const SizedBox(height: AppSpacing.space3),
          if (filtered.isEmpty)
            AdminEmptyState(
              icon: Icons.tune_rounded,
              title: _items.isEmpty
                  ? 'No ingredients or toppings in $_resolvedCategoryName yet'
                  : 'No items in this group',
              subtitle: _items.isEmpty
                  ? 'Add independent ingredients and toppings for $_resolvedCategoryName. They will stay completely separate from other categories.'
                  : 'Switch filter or add a new item to this group.',
              action: OutlinedButton.icon(
                onPressed: _addItem,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Topping / Add-On'),
              ),
            )
          else
            LayoutBuilder(
            builder: (context, constraints) {
              final isTwoColumn = constraints.maxWidth >= 900;
              const spacing = 12.0;
              final cardWidth = isTwoColumn
                  ? (constraints.maxWidth - spacing) / 2
                  : constraints.maxWidth;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: filtered.map((item) {
                  final idx = _items.indexOf(item);
                  return SizedBox(
                    width: cardWidth,
                    child: Container(
                      key: ValueKey(item.id),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.lavenderLight,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '#${idx + 1}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.brandPurple,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  item.nameCtrl.text.trim().isEmpty
                                      ? 'New Topping'
                                      : item.nameCtrl.text.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.darkCharcoal,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text('Veg', style: TextStyle(fontSize: 11.5)),
                              SizedBox(
                                height: 26,
                                child: FittedBox(
                                  fit: BoxFit.contain,
                                  child: Switch(
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    value: item.isVeg,
                                    onChanged: (v) =>
                                        setState(() => item.isVeg = v),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Text('Active',
                                  style: TextStyle(fontSize: 11.5)),
                              SizedBox(
                                height: 26,
                                child: FittedBox(
                                  fit: BoxFit.contain,
                                  child: Switch(
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    value: item.isActive,
                                    onChanged: (v) =>
                                        setState(() => item.isActive = v),
                                  ),
                                ),
                              ),
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                    minWidth: 26, minHeight: 26),
                                onPressed: idx > 0
                                    ? () => setState(() {
                                          final moved = _items.removeAt(idx);
                                          _items.insert(idx - 1, moved);
                                        })
                                    : null,
                                icon: const Icon(Icons.arrow_upward_rounded,
                                    size: 16),
                              ),
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                    minWidth: 26, minHeight: 26),
                                onPressed: idx < _items.length - 1
                                    ? () => setState(() {
                                          final moved = _items.removeAt(idx);
                                          _items.insert(idx + 1, moved);
                                        })
                                    : null,
                                icon: const Icon(Icons.arrow_downward_rounded,
                                    size: 16),
                              ),
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                    minWidth: 26, minHeight: 26),
                                onPressed: () => setState(() {
                                  final removed = _items.removeAt(idx);
                                  removed.dispose();
                                }),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 16,
                                  color: AppColors.coral,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          AdminImageUploadField(
                            apiClient: widget.session.apiClient,
                            controller: item.imageCtrl,
                            folder: 'byos',
                            label: 'Topping Image',
                            compact: true,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  controller: item.nameCtrl,
                                  style: const TextStyle(fontSize: 13),
                                  decoration: const InputDecoration(
                                    labelText: 'Topping Name',
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 10),
                                    border: OutlineInputBorder(),
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: item.gramsCtrl,
                                  keyboardType: TextInputType.number,
                                  style: const TextStyle(fontSize: 13),
                                  decoration: const InputDecoration(
                                    labelText: 'Weight (g/ml)',
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 10),
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: item.priceCtrl,
                                  keyboardType: TextInputType.number,
                                  style: const TextStyle(fontSize: 13),
                                  decoration: const InputDecoration(
                                    labelText: 'Price (₹)',
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 10),
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  initialValue: _mobileGroups.any(
                                          (g) => g['value'] == item.categoryKey)
                                      ? item.categoryKey
                                      : 'TOPPINGS',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.darkCharcoal,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Mobile Group',
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 9),
                                    border: OutlineInputBorder(),
                                  ),
                                  items: _mobileGroups
                                      .map(
                                        (g) => DropdownMenuItem<String>(
                                          value: g['value'],
                                          child: Text(
                                            g['label']!,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() => item.categoryKey = v);
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  initialValue: _websiteSubCategories.any((s) =>
                                          s['value'] == item.websiteSubCategory)
                                      ? item.websiteSubCategory
                                      : 'FRESH_VEGGIES',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.darkCharcoal,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Website Subcategory',
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 9),
                                    border: OutlineInputBorder(),
                                  ),
                                  items: _websiteSubCategories
                                      .map(
                                        (s) => DropdownMenuItem<String>(
                                          value: s['value'],
                                          child: Text(
                                            s['label']!,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(
                                          () => item.websiteSubCategory = v);
                                    }
                                  },
                                ),
                              ),
                            ],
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
      ),
    );
  }
}
