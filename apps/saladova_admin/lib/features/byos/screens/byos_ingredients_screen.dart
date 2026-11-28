import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_image_field.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../../catalog/catalog_helpers.dart';

class ByosIngredientsScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const ByosIngredientsScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<ByosIngredientsScreen> createState() => _ByosIngredientsScreenState();
}

class _ByosIngredientsScreenState extends State<ByosIngredientsScreen> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _ingredients = [];
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _inventoryItems = [];
  String? _selectedCategoryId;
  bool? _activeFilter;
  bool? _stockFilter;
  bool _isLoading = true;
  bool _isMutating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void didUpdateWidget(ByosIngredientsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _loadIngredients();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    try {
      final results = await Future.wait([
        widget.session.apiClient.getAdminByosCategories(),
        widget.session.apiClient.getByosInventoryItems(),
      ]);
      if (mounted) {
        setState(() {
          _categories = results[0].cast<Map<String, dynamic>>();
          _inventoryItems = results[1].cast<Map<String, dynamic>>();
        });
      }
    } catch (_) {}
    await _loadIngredients();
  }

  Future<void> _loadIngredients() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await widget.session.apiClient.getAdminByosIngredients(
        search: _searchCtrl.text,
        categoryId: _selectedCategoryId,
        isActive: _activeFilter,
        isInStock: _stockFilter,
      );
      if (!mounted) return;
      setState(() {
        _ingredients = list.cast<Map<String, dynamic>>();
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
        _error = 'Failed to load BYOS ingredients: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleActive(Map<String, dynamic> ing) async {
    final next = !(ing['isActive'] == true);
    setState(() => _isMutating = true);
    try {
      await widget.session.apiClient.updateAdminByosIngredientStatus(
        ing['id'].toString(),
        next,
      );
      if (!mounted) return;
      await _loadIngredients();
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _toggleStock(Map<String, dynamic> ing) async {
    final next = !(ing['isInStock'] == true);
    setState(() => _isMutating = true);
    try {
      await widget.session.apiClient.updateAdminByosIngredientStock(
        ing['id'].toString(),
        next,
      );
      if (!mounted) return;
      await _loadIngredients();
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _openIngredientModal([Map<String, dynamic>? existing]) async {
    final isEdit = existing != null;
    if (_categories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create at least one BYOS category first.')),
      );
      return;
    }

    var catId = existing?['byosCategoryId']?.toString() ??
        _categories.first['id'].toString();
    String? invId = existing?['inventoryItemId']?.toString();
    final nameCtrl =
        TextEditingController(text: existing?['name']?.toString() ?? '');
    final descCtrl =
        TextEditingController(text: existing?['description']?.toString() ?? '');
    final imgCtrl =
        TextEditingController(text: existing?['imageUrl']?.toString() ?? '');
    final unitCtrl = TextEditingController(
      text: existing?['unitOfMeasure']?.toString() ?? 'g',
    );
    final stdQtyCtrl = TextEditingController(
      text: existing != null
          ? formatCatalogNumber(existing['standardPortionQty'])
          : '60',
    );
    final stepCtrl = TextEditingController(
      text: existing != null ? formatCatalogNumber(existing['portionStep']) : '1',
    );
    final maxPortionsCtrl = TextEditingController(
      text: '${existing?['maxPortions'] ?? 5}',
    );
    final priceCtrl = TextEditingController(
      text: existing != null
          ? formatCatalogNumber(existing['extraPortionPrice'])
          : '0',
    );
    final calCtrl = TextEditingController(
      text: existing != null ? formatCatalogNumber(existing['calories']) : '20',
    );
    final proCtrl = TextEditingController(
      text: existing != null
          ? formatCatalogNumber(existing['proteinGrams'])
          : '1.5',
    );
    final carbCtrl = TextEditingController(
      text: existing != null
          ? formatCatalogNumber(existing['carbsGrams'])
          : '3.0',
    );
    final fatCtrl = TextEditingController(
      text:
          existing != null ? formatCatalogNumber(existing['fatsGrams']) : '0.3',
    );
    final fibreCtrl = TextEditingController(
      text: existing != null
          ? formatCatalogNumber(existing['fibreGrams'])
          : '1.0',
    );
    var isInStock = existing == null ? true : existing['isInStock'] == true;
    var isActive = existing == null ? true : existing['isActive'] == true;
    final formKey = GlobalKey<FormState>();
    String? modalError;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(isEdit ? 'Edit BYOS Ingredient' : 'New BYOS Ingredient'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (modalError != null) ...[
                      AdminErrorBanner(message: modalError!),
                      const SizedBox(height: AppSpacing.space3),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: catId,
                            decoration: const InputDecoration(
                              labelText: 'BYOS Category *',
                              border: OutlineInputBorder(),
                            ),
                            items: _categories
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c['id']?.toString(),
                                    child: Text(c['name']?.toString() ?? ''),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setModalState(() => catId = v);
                            },
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space3),
                        Expanded(
                          child: TextFormField(
                            controller: nameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Ingredient Name *',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    TextFormField(
                      controller: descCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    AdminImageUploadField(
                      apiClient: widget.session.apiClient,
                      controller: imgCtrl,
                      folder: 'byos',
                      label: 'Ingredient / Topping / Dressing Image',
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: stdQtyCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Portion Qty *',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) {
                              final d = double.tryParse(v?.trim() ?? '');
                              return (d == null || d <= 0) ? '> 0' : null;
                            },
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space2),
                        Expanded(
                          child: TextFormField(
                            controller: unitCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Unit *',
                              hintText: 'g / ml / pc',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space2),
                        Expanded(
                          child: TextFormField(
                            controller: priceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Extra Price (₹) *',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) {
                              final d = double.tryParse(v?.trim() ?? '');
                              return (d == null || d < 0) ? '>= 0' : null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: stepCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Portion Step *',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space2),
                        Expanded(
                          child: TextFormField(
                            controller: maxPortionsCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Max Portions *',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space2),
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<String?>(
                            initialValue: invId,
                            decoration: const InputDecoration(
                              labelText: 'Linked Inventory Item',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('None (Manual Stock Only)'),
                              ),
                              ..._inventoryItems.map(
                                (item) => DropdownMenuItem(
                                  value: item['id']?.toString(),
                                  child: Text(
                                    '${item['name']} (${item['availableStock']} ${item['unitOfMeasure']})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (v) => setModalState(() => invId = v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    const Text(
                      'Nutrition per Standard Portion',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.space2),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: calCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'kcal',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextFormField(
                            controller: proCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Protein (g)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextFormField(
                            controller: carbCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Carbs (g)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextFormField(
                            controller: fatCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Fats (g)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextFormField(
                            controller: fibreCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Fibre (g)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.space2),
                    Row(
                      children: [
                        Expanded(
                          child: SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('In Stock'),
                            value: isInStock,
                            onChanged: (v) => setModalState(() => isInStock = v),
                          ),
                        ),
                        Expanded(
                          child: SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Active'),
                            value: isActive,
                            onChanged: (v) => setModalState(() => isActive = v),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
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
                      final payload = {
                        'byosCategoryId': catId,
                        'name': nameCtrl.text.trim(),
                        'description': descCtrl.text.trim(),
                        'imageUrl': imgCtrl.text.trim(),
                        'unitOfMeasure': unitCtrl.text.trim(),
                        'standardPortionQty':
                            double.parse(stdQtyCtrl.text.trim()),
                        'portionStep':
                            double.tryParse(stepCtrl.text.trim()) ?? 1.0,
                        'maxPortions':
                            int.tryParse(maxPortionsCtrl.text.trim()) ?? 5,
                        'extraPortionPrice': double.parse(priceCtrl.text.trim()),
                        'calories': double.tryParse(calCtrl.text.trim()) ?? 0,
                        'proteinGrams':
                            double.tryParse(proCtrl.text.trim()) ?? 0,
                        'carbsGrams':
                            double.tryParse(carbCtrl.text.trim()) ?? 0,
                        'fatsGrams': double.tryParse(fatCtrl.text.trim()) ?? 0,
                        'fibreGrams':
                            double.tryParse(fibreCtrl.text.trim()) ?? 0,
                        'inventoryItemId': invId,
                        'isInStock': isInStock,
                        'isActive': isActive,
                      };
                      try {
                        if (isEdit) {
                          await widget.session.apiClient
                              .updateAdminByosIngredient(
                            existing['id'].toString(),
                            payload,
                          );
                        } else {
                          await widget.session.apiClient
                              .createAdminByosIngredient(payload);
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) _loadIngredients();
                      } on AdminApiException catch (e) {
                        setModalState(() {
                          modalError = e.message;
                          saving = false;
                        });
                      } catch (e) {
                        setModalState(() {
                          modalError = 'Failed to save ingredient: $e';
                          saving = false;
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Ingredient'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.space3,
          runSpacing: AppSpacing.space3,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton.icon(
                  onPressed: () => context.go('/catalog/byos'),
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: const Text('BYOS Overview'),
                ),
                const SizedBox(width: AppSpacing.space3),
                const Text(
                  'BYOS Ingredients & Stock Links',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkCharcoal,
                  ),
                ),
              ],
            ),
            FilledButton.icon(
              onPressed: _isMutating ? null : () => _openIngredientModal(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New Ingredient'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.space3),
        const CatalogInfoNotice(
          icon: Icons.inventory_2_outlined,
          text:
              'Ingredients linked to a central InventoryItem automatically become unavailable when central availableStock reaches 0. Image uploads remain Phase 2C; imageUrl paths are preserved.',
        ),
        const SizedBox(height: AppSpacing.space3),
        Wrap(
          spacing: AppSpacing.space3,
          runSpacing: AppSpacing.space3,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 240,
              child: TextField(
                controller: _searchCtrl,
                onSubmitted: (_) => _loadIngredients(),
                decoration: const InputDecoration(
                  hintText: 'Search ingredient...',
                  prefixIcon: Icon(Icons.search, size: 18),
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            DropdownButton<String?>(
              value: _selectedCategoryId,
              hint: const Text('All Categories'),
              items: [
                const DropdownMenuItem(value: null, child: Text('All Categories')),
                ..._categories.map(
                  (c) => DropdownMenuItem(
                    value: c['id']?.toString(),
                    child: Text(c['name']?.toString() ?? ''),
                  ),
                ),
              ],
              onChanged: (v) {
                setState(() => _selectedCategoryId = v);
                _loadIngredients();
              },
            ),
            DropdownButton<bool?>(
              value: _stockFilter,
              hint: const Text('All Stock'),
              items: const [
                DropdownMenuItem(value: null, child: Text('All Stock')),
                DropdownMenuItem(value: true, child: Text('In Stock')),
                DropdownMenuItem(value: false, child: Text('Out of Stock')),
              ],
              onChanged: (v) {
                setState(() => _stockFilter = v);
                _loadIngredients();
              },
            ),
            DropdownButton<bool?>(
              value: _activeFilter,
              hint: const Text('All Statuses'),
              items: const [
                DropdownMenuItem(value: null, child: Text('All Statuses')),
                DropdownMenuItem(value: true, child: Text('Active Only')),
                DropdownMenuItem(value: false, child: Text('Inactive Only')),
              ],
              onChanged: (v) {
                setState(() => _activeFilter = v);
                _loadIngredients();
              },
            ),
            OutlinedButton.icon(
              onPressed: _loadIngredients,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Apply'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.space4),
        if (_error != null) ...[
          AdminErrorBanner(message: _error!, onRetry: _loadIngredients),
          const SizedBox(height: AppSpacing.space3),
        ],
        Expanded(
          child: _isLoading
              ? const AdminLoadingView(label: 'Loading BYOS ingredients...')
              : _ingredients.isEmpty
                  ? const AdminEmptyState(
                      icon: Icons.eco_outlined,
                      title: 'No BYOS ingredients found',
                      subtitle: 'Try adjusting filters or add a new ingredient.',
                    )
                  : ListView.separated(
                      itemCount: _ingredients.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.space2),
                      itemBuilder: (context, idx) {
                        final ing = _ingredients[idx];
                        final isActive = ing['isActive'] == true;
                        final effectiveStock = ing['effectiveInStock'] == true;
                        final inv = ing['inventoryItem'];
                        return Container(
                          padding: const EdgeInsets.all(AppSpacing.space4),
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusMd),
                            border: Border.all(color: AppColors.borderSubtle),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 8,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          ing['name']?.toString() ?? '',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.darkCharcoal,
                                          ),
                                        ),
                                        CatalogStatusBadge(isActive: isActive),
                                        Chip(
                                          label: Text(
                                            effectiveStock
                                                ? 'In Stock'
                                                : 'Out of Stock',
                                            style: const TextStyle(fontSize: 11),
                                          ),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Category: ${ing['category']?['name'] ?? '-'} · Portion: ${formatCatalogNumber(ing['standardPortionQty'])} ${ing['unitOfMeasure']} · Extra: ${formatCatalogPrice(ing['extraPortionPrice'])} · ${formatCatalogNumber(ing['calories'])} kcal',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                    if (inv != null) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        'Inventory Link: ${inv['name']} (${inv['availableStock']} ${inv['unitOfMeasure']} available)',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.brandPurple,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Wrap(
                                spacing: 8,
                                children: [
                                  IconButton(
                                    tooltip: 'Edit Ingredient',
                                    onPressed: _isMutating
                                        ? null
                                        : () => _openIngredientModal(ing),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 18,
                                    ),
                                  ),
                                  OutlinedButton(
                                    onPressed: _isMutating
                                        ? null
                                        : () => _toggleStock(ing),
                                    child: Text(
                                      ing['isInStock'] == true
                                          ? 'Mark OOS'
                                          : 'Mark In Stock',
                                    ),
                                  ),
                                  OutlinedButton(
                                    onPressed: _isMutating
                                        ? null
                                        : () => _toggleActive(ing),
                                    child: Text(
                                      isActive ? 'Deactivate' : 'Activate',
                                    ),
                                  ),
                                ],
                              ),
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
