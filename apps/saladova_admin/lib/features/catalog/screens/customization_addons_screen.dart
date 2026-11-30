import 'package:flutter/material.dart';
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
        'grams': int.tryParse(gramsCtrl.text.trim()) ?? 40,
        'price': double.tryParse(priceCtrl.text.trim()) ?? 35,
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

  const CustomizationAddOnsScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(CustomizationAddOnsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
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
      final raw = await widget.session.apiClient.getCustomizationAddOns();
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
        _error = 'Failed to load salad add-ons: $e';
        _isLoading = false;
      });
    }
  }

  void _addItem() {
    setState(() {
      _items.add(
        _AddOnDraft(
          id: 'addon-${DateTime.now().millisecondsSinceEpoch}',
          name: 'New Extra Topping',
          grams: 40,
          price: 40,
          imagePath: 'assets/images/ingredients/addon_broccoli.webp',
          categoryKey: _filterGroup == 'ALL' ? 'TOPPINGS' : _filterGroup,
          websiteSubCategory: 'FRESH_VEGGIES',
          isVeg: true,
          isActive: true,
        ),
      );
    });
  }

  Future<void> _save() async {
    for (final i in _items) {
      if (i.nameCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Every add-on must have a name.')),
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
      final updated =
          await widget.session.apiClient.updateCustomizationAddOns(payload);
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
        const SnackBar(
          content: Text(
            'Customize Your Salad add-ons published to Website, Android & iOS.',
          ),
        ),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Failed to save add-ons: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const AdminLoadingView(label: 'Loading Customize Your Salad items...');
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
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Customize Your Salad — Extra Toppings & Add-Ons',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Manage Extra Toppings, Extra Protein, Extra Cheese, Extra Fruits & Nuts, and Extra Dips across Website & Mobile Apps.',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                children: [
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
          const CatalogInfoNotice(
            icon: Icons.tune_outlined,
            text:
                'All 26 existing Customize Your Salad items are pre-populated. Weight (g/ml), price, veg/non-veg status, and images sync live to Website & Mobile.',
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
          const SizedBox(height: AppSpacing.space4),
          ...filtered.map((item) {
            final idx = _items.indexOf(item);
            return Container(
              key: ValueKey(item.id),
              margin: const EdgeInsets.only(bottom: AppSpacing.space3),
              padding: const EdgeInsets.all(AppSpacing.space4),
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
                      Text(
                        '#${idx + 1} · ${item.nameCtrl.text}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const Spacer(),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Veg', style: TextStyle(fontSize: 12)),
                          Switch(
                            value: item.isVeg,
                            onChanged: (v) => setState(() => item.isVeg = v),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Active', style: TextStyle(fontSize: 12)),
                          Switch(
                            value: item.isActive,
                            onChanged: (v) => setState(() => item.isActive = v),
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: idx > 0
                            ? () => setState(() {
                                  final moved = _items.removeAt(idx);
                                  _items.insert(idx - 1, moved);
                                })
                            : null,
                        icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                      ),
                      IconButton(
                        onPressed: idx < _items.length - 1
                            ? () => setState(() {
                                  final moved = _items.removeAt(idx);
                                  _items.insert(idx + 1, moved);
                                })
                            : null,
                        icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                      ),
                      IconButton(
                        onPressed: () => setState(() {
                          final removed = _items.removeAt(idx);
                          removed.dispose();
                        }),
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: AppColors.coral,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.space2),
                  AdminImageUploadField(
                    apiClient: widget.session.apiClient,
                    controller: item.imageCtrl,
                    folder: 'byos',
                    label: 'Topping Image',
                  ),
                  const SizedBox(height: AppSpacing.space3),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: item.nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Topping Name',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.space2),
                      Expanded(
                        child: TextFormField(
                          controller: item.gramsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Weight (g/ml)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.space2),
                      Expanded(
                        child: TextFormField(
                          controller: item.priceCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Price (₹)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.space3),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _mobileGroups.any(
                                  (g) => g['value'] == item.categoryKey)
                              ? item.categoryKey
                              : 'TOPPINGS',
                          decoration: const InputDecoration(
                            labelText: 'Mobile Group',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: _mobileGroups
                              .map(
                                (g) => DropdownMenuItem<String>(
                                  value: g['value'],
                                  child: Text(g['label']!),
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
                      const SizedBox(width: AppSpacing.space3),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _websiteSubCategories.any(
                                  (s) => s['value'] == item.websiteSubCategory)
                              ? item.websiteSubCategory
                              : 'FRESH_VEGGIES',
                          decoration: const InputDecoration(
                            labelText: 'Website Subcategory',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: _websiteSubCategories
                              .map(
                                (s) => DropdownMenuItem<String>(
                                  value: s['value'],
                                  child: Text(s['label']!),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => item.websiteSubCategory = v);
                            }
                          },
                        ),
                      ),
                    ],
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
