import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/design/admin_design_system.dart';
import '../../../core/widgets/admin_image_field.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../catalog_helpers.dart';

class _IngredientGroup {
  final String key;
  final String label;
  final int displayOrder;

  const _IngredientGroup({
    required this.key,
    required this.label,
    required this.displayOrder,
  });

  factory _IngredientGroup.fromJson(Map<String, dynamic> json) {
    return _IngredientGroup(
      key: (json['key'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 999,
    );
  }
}

class _IngredientItem {
  final String id;
  final String name;
  final String groupKey;
  final String imagePath;
  final int displayOrder;
  final bool isVisible;
  final double? price;
  final int? grams;
  final String? inventoryItemId;
  final String? unitOfMeasure;
  final Map<String, dynamic>? inventoryItem;

  const _IngredientItem({
    required this.id,
    required this.name,
    required this.groupKey,
    required this.imagePath,
    required this.displayOrder,
    this.isVisible = true,
    this.price,
    this.grams,
    this.inventoryItemId,
    this.unitOfMeasure,
    this.inventoryItem,
  });

  factory _IngredientItem.fromJson(Map<String, dynamic> json) {
    final rawInvId = json['inventoryItemId']?.toString().trim();
    final rawUnit = json['unitOfMeasure']?.toString().trim();
    final rawInv = json['inventoryItem'];
    return _IngredientItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      groupKey: (json['groupKey'] ?? '').toString().toUpperCase(),
      imagePath: (json['imagePath'] ?? '').toString(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 999,
      isVisible: json['isVisible'] != false,
      price: (json['price'] as num?)?.toDouble(),
      grams: (json['grams'] as num?)?.toInt(),
      inventoryItemId: (rawInvId != null && rawInvId.isNotEmpty) ? rawInvId : null,
      unitOfMeasure: (rawUnit != null && rawUnit.isNotEmpty) ? rawUnit : null,
      inventoryItem:
          rawInv is Map<String, dynamic> ? Map<String, dynamic>.from(rawInv) : null,
    );
  }
}

class IngredientLibraryScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const IngredientLibraryScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<IngredientLibraryScreen> createState() =>
      _IngredientLibraryScreenState();
}

class _IngredientLibraryScreenState extends State<IngredientLibraryScreen> {
  static const List<String> _canonicalUnits = ['g', 'kg', 'ml', 'L', 'pcs'];

  List<Map<String, dynamic>> _freshCategories = [];
  final List<String> _sidebarCategoryIds = [];
  String? _selectedCategoryId;
  bool _hasLibrary = true;
  bool _isSaladBaseline = true;
  List<_IngredientGroup> _groups = [];
  List<_IngredientItem> _items = [];
  List<Map<String, dynamic>> _inventoryItems = [];
  String _selectedGroupKey = 'VEGGIES';
  bool _isLoading = true;
  bool _isMutating = false;
  String? _error;

  String _normalizeUnit(String? raw) {
    final u = (raw ?? '').trim().toLowerCase();
    if (u == 'kg' || u == 'kgs' || u == 'kilogram' || u == 'kilograms') return 'kg';
    if (u == 'g' || u == 'gm' || u == 'gms' || u == 'gram' || u == 'grams') return 'g';
    if (u == 'l' || u == 'lt' || u == 'ltr' || u == 'liter' || u == 'liters' ||
        u == 'litre' || u == 'litres') {
      return 'L';
    }
    if (u == 'ml' || u == 'milliliter' || u == 'milliliters') return 'ml';
    if (u == 'pcs' || u == 'pc' || u == 'piece' || u == 'pieces' || u == 'unit' || u == 'units') {
      return 'pcs';
    }
    return 'g';
  }

  String _unitDimension(String? raw) {
    final norm = _normalizeUnit(raw);
    if (norm == 'g' || norm == 'kg') return 'WEIGHT';
    if (norm == 'ml' || norm == 'L') return 'VOLUME';
    return 'COUNT';
  }

  bool _areUnitsCompatible(String? unitA, String? unitB) {
    return _unitDimension(unitA) == _unitDimension(unitB);
  }

  String _divisionLabel(String? division) {
    switch (division) {
      case 'SALADOVA_FRESH':
        return 'SALADOVA_FRESH';
      case 'SPICES_ROOTS_PANTRY':
        return 'SPICES_ROOTS_PANTRY';
      default:
        return 'Unclassified';
    }
  }

  Color _divisionColor(String? division) {
    switch (division) {
      case 'SALADOVA_FRESH':
        return AppColors.brandPurple;
      case 'SPICES_ROOTS_PANTRY':
        return const Color(0xFFB45309);
      default:
        return AdminColors.textMuted;
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(IngredientLibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _load();
    }
  }

  void _syncSidebarEntries(
    List<Map<String, dynamic>> cats, {
    String? ensureId,
  }) {
    final validIds = cats.map((c) => c['id']?.toString() ?? '').toSet();
    _sidebarCategoryIds.removeWhere((id) => !validIds.contains(id));
    for (final c in cats) {
      final id = c['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final isConfigured =
          c['isSaladBaseline'] == true || c['hasLibrary'] == true;
      if (isConfigured && !_sidebarCategoryIds.contains(id)) {
        _sidebarCategoryIds.add(id);
      }
    }
    if (ensureId != null &&
        ensureId.isNotEmpty &&
        validIds.contains(ensureId) &&
        !_sidebarCategoryIds.contains(ensureId)) {
      _sidebarCategoryIds.add(ensureId);
    }
  }

  Future<void> _load({String? categoryId}) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final cats =
          await widget.session.apiClient.getIngredientLibraryCategories();
      String? targetId = categoryId ?? _selectedCategoryId;
      if (targetId == null ||
          !cats.any((c) => c['id']?.toString() == targetId)) {
        final saladCat =
            cats.where((c) => c['isSaladBaseline'] == true).firstOrNull;
        targetId = (saladCat ?? cats.firstOrNull)?['id']?.toString();
      }
      final data = await widget.session.apiClient
          .getIngredientLibrary(categoryId: targetId);
      List<Map<String, dynamic>> invList = _inventoryItems;
      try {
        final rawInv = await widget.session.apiClient.getInventoryItems();
        invList = rawInv
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } catch (_) {
        // Keep ingredient library usable even if inventory list fails to load
      }
      if (!mounted) return;
      _freshCategories = cats;
      _selectedCategoryId = targetId;
      _inventoryItems = invList;
      _syncSidebarEntries(cats, ensureId: targetId);
      _applyLibraryData(data);
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load ingredients & toppings: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _refreshCategoryListOnly() async {
    try {
      final cats =
          await widget.session.apiClient.getIngredientLibraryCategories();
      if (!mounted) return;
      setState(() {
        _freshCategories = cats;
        _syncSidebarEntries(cats, ensureId: _selectedCategoryId);
      });
    } catch (_) {}
  }

  void _applyLibraryData(Map<String, dynamic> data) {
    final hasLib = data['hasLibrary'] != false;
    final isSalad = data['isSaladBaseline'] == true;
    final groups = ((data['groups'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(_IngredientGroup.fromJson)
        .where((g) => g.key.isNotEmpty && g.label.isNotEmpty)
        .toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

    final items = ((data['items'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(_IngredientItem.fromJson)
        .where((i) => i.name.isNotEmpty)
        .toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

    setState(() {
      _hasLibrary = hasLib;
      _isSaladBaseline = isSalad;
      _groups = groups;
      _items = items;
      if (_groups.isNotEmpty &&
          !_groups.any((g) => g.key == _selectedGroupKey)) {
        _selectedGroupKey = _groups.first.key;
      }
      _isLoading = false;
    });
    _refreshCategoryListOnly();
  }

  Future<void> _showAddGroupDialog() async {
    final ctrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final label = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Ingredient Group'),
        content: Form(
          key: formKey,
          child: SizedBox(
            width: 360,
            child: TextFormField(
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Group Name *',
                hintText: 'e.g. Seeds & Crunch, Bases, Syrups',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Please enter a group name.';
                }
                return null;
              },
              onFieldSubmitted: (_) {
                if (formKey.currentState?.validate() == true) {
                  Navigator.of(ctx).pop(ctrl.text.trim());
                }
              },
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() == true) {
                Navigator.of(ctx).pop(ctrl.text.trim());
              }
            },
            child: const Text('Add Group'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (label == null || label.isEmpty) return;
    setState(() => _isMutating = true);
    try {
      final data = await widget.session.apiClient.addIngredientLibraryGroup(
        label,
        categoryId: _selectedCategoryId,
      );
      if (!mounted) return;
      _applyLibraryData(data);
      final added = _groups.where(
        (g) => g.label.toLowerCase() == label.toLowerCase(),
      );
      if (added.isNotEmpty) {
        setState(() => _selectedGroupKey = added.first.key);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Group "$label" added.')),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to add group: $e')),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _showRenameGroupDialog(_IngredientGroup group) async {
    final ctrl = TextEditingController(text: group.label);
    final formKey = GlobalKey<FormState>();
    final label = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Ingredient Group'),
        content: Form(
          key: formKey,
          child: SizedBox(
            width: 360,
            child: TextFormField(
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'New Group Name *',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Please enter a group name.';
                }
                return null;
              },
              onFieldSubmitted: (_) {
                if (formKey.currentState?.validate() == true) {
                  Navigator.of(ctx).pop(ctrl.text.trim());
                }
              },
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() == true) {
                Navigator.of(ctx).pop(ctrl.text.trim());
              }
            },
            child: const Text('Rename'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (label == null || label.isEmpty || label == group.label) return;
    setState(() => _isMutating = true);
    try {
      final data = await widget.session.apiClient.renameIngredientLibraryGroup(
        group.key,
        label,
        categoryId: _selectedCategoryId,
      );
      if (!mounted) return;
      _applyLibraryData(data);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Group renamed to "$label".')),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to rename group: $e')),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _showDuplicateLibraryDialog() async {
    final configuredSources = _freshCategories
        .where((c) => c['hasLibrary'] == true && ((c['itemCount'] as num?)?.toInt() ?? 0) > 0)
        .toList();
    final destinationTargets = _freshCategories
        .where((c) => c['isSaladBaseline'] != true)
        .toList();

    if (configuredSources.isEmpty || destinationTargets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add another Fresh Menu category first to duplicate into.'),
        ),
      );
      return;
    }

    String sourceId = (_hasLibrary &&
            _items.isNotEmpty &&
            _selectedCategoryId != null &&
            configuredSources
                .any((c) => c['id']?.toString() == _selectedCategoryId))
        ? _selectedCategoryId!
        : configuredSources.first['id'].toString();

    String targetId = (!_isSaladBaseline &&
            !_hasLibrary &&
            _selectedCategoryId != null &&
            destinationTargets
                .any((c) => c['id']?.toString() == _selectedCategoryId))
        ? _selectedCategoryId!
        : (destinationTargets
                .where((c) => c['id']?.toString() != sourceId)
                .firstOrNull ??
            destinationTargets.first)['id'].toString();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final targetCat = destinationTargets
              .where((c) => c['id']?.toString() == targetId)
              .firstOrNull;
          final targetHasLib = targetCat?['hasLibrary'] == true;
          final targetName = (targetCat?['name'] ?? 'Selected Category').toString();

          return AlertDialog(
            title: const Text('Duplicate Ingredients & Toppings Library'),
            content: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Copy all groups, group names, ingredients, images, quantities, prices, and visibility settings into an independent category library.',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: sourceId,
                    decoration: const InputDecoration(
                      labelText: 'Source Library',
                      border: OutlineInputBorder(),
                    ),
                    items: configuredSources
                        .map(
                          (c) => DropdownMenuItem(
                            value: c['id']?.toString(),
                            child: Text(
                              '${c['name']} (${c['itemCount'] ?? 0} items)',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => sourceId = v);
                    },
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: targetId,
                    decoration: const InputDecoration(
                      labelText: 'Destination Category',
                      border: OutlineInputBorder(),
                    ),
                    items: destinationTargets
                        .map(
                          (c) => DropdownMenuItem(
                            value: c['id']?.toString(),
                            child: Text('${c['name']} – Ingredients & Toppings'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => targetId = v);
                    },
                  ),
                  if (targetHasLib) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Note: "$targetName" already has a library; duplicating will replace it with a fresh independent copy.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.coral,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: sourceId == targetId
                    ? null
                    : () => Navigator.of(ctx).pop(true),
                child: const Text('Duplicate'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed != true) return;
    setState(() => _isMutating = true);
    try {
      final data = await widget.session.apiClient.duplicateIngredientLibrary(
        sourceCategoryId: sourceId,
        targetCategoryId: targetId,
      );
      if (!mounted) return;
      _selectedCategoryId = targetId;
      _syncSidebarEntries(_freshCategories, ensureId: targetId);
      _applyLibraryData(data);
      final targetName = _freshCategories
          .where((c) => c['id']?.toString() == targetId)
          .firstOrNull?['name'];
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Independent library duplicated to "${targetName ?? 'Category'}".',
          ),
        ),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to duplicate library: $e')),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _showItemFormDialog({
    _IngredientItem? existing,
    required String groupLabel,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final imageCtrl = TextEditingController(text: existing?.imagePath ?? '');
    final gramsCtrl = TextEditingController(
      text: (existing?.grams != null && existing!.grams! > 0)
          ? existing.grams.toString()
          : '',
    );
    final priceCtrl = TextEditingController(
      text: (existing?.price != null && existing!.price! > 0)
          ? existing.price!.toStringAsFixed(0)
          : '',
    );
    final invSearchCtrl = TextEditingController();
    String? selectedInventoryItemId = existing?.inventoryItemId;
    String selectedUnit = _normalizeUnit(
      existing?.unitOfMeasure ??
          existing?.inventoryItem?['unitOfMeasure']?.toString() ??
          'g',
    );
    String invSearchQuery = '';
    final formKey = GlobalKey<FormState>();
    var isUploading = false;
    var isSaving = false;
    String? dialogError;

    Map<String, dynamic>? findInventoryById(String? invId) {
      if (invId == null || invId.isEmpty) return null;
      for (final item in _inventoryItems) {
        if (item['id']?.toString() == invId) return item;
      }
      if (existing?.inventoryItem != null &&
          existing!.inventoryItem!['id']?.toString() == invId) {
        return existing.inventoryItem;
      }
      return null;
    }

    final savedData = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final linkedInv = findInventoryById(selectedInventoryItemId);
          final linkedUnit = linkedInv?['unitOfMeasure']?.toString();
          final hasUnitMismatch = linkedInv != null &&
              !_areUnitsCompatible(selectedUnit, linkedUnit);

          final q = invSearchQuery.trim().toLowerCase();
          final filteredInv = _inventoryItems.where((inv) {
            if (q.isEmpty) return true;
            final name = (inv['name'] ?? '').toString().toLowerCase();
            final sku = (inv['sku'] ?? '').toString().toLowerCase();
            return name.contains(q) || sku.contains(q);
          }).toList();

          return AlertDialog(
            title: Text(
              existing == null
                  ? 'Add Ingredient — $groupLabel'
                  : 'Edit Ingredient',
            ),
            content: SizedBox(
              width: 520,
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lavenderLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Group: $groupLabel',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.brandPurple,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: nameCtrl,
                        autofocus: existing == null,
                        decoration: const InputDecoration(
                          labelText: 'Ingredient Name *',
                          hintText: 'e.g. Roasted Almonds',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Ingredient name is required.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: gramsCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'Default Qty ($selectedUnit)',
                                hintText: 'e.g. 50',
                                border: const OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedUnit,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Unit',
                                border: OutlineInputBorder(),
                              ),
                              items: _canonicalUnits
                                  .map(
                                    (u) => DropdownMenuItem(
                                      value: u,
                                      child: Text(u),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val == null) return;
                                setDialogState(() {
                                  selectedUnit = val;
                                  dialogError = null;
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: priceCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Price (₹)',
                                hintText: 'e.g. 35',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Inventory Item Link (Optional)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AdminColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (linkedInv != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.lavenderLight.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: hasUnitMismatch
                                  ? AppColors.coral
                                  : AppColors.brandPurple.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${linkedInv['name']} (${linkedInv['sku']})',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _divisionColor(
                                              linkedInv['division']?.toString(),
                                            ).withValues(alpha: 0.12),
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            _divisionLabel(
                                              linkedInv['division']?.toString(),
                                            ),
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: _divisionColor(
                                                linkedInv['division']
                                                    ?.toString(),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Text(
                                          'Unit: ${linkedInv['unitOfMeasure']} · Available: ${linkedInv['availableStock']} ${linkedInv['unitOfMeasure']}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AdminColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => setDialogState(() {
                                  selectedInventoryItemId = null;
                                  dialogError = null;
                                }),
                                icon: const Icon(Icons.link_off, size: 16),
                                label: const Text('Remove'),
                              ),
                            ],
                          ),
                        ),
                      ] else
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF6F7F9),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.borderSubtle),
                          ),
                          child: const Text(
                            'Unlinked — no inventory item selected.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AdminColors.textMuted,
                            ),
                          ),
                        ),
                      if (hasUnitMismatch) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Incompatible units: ingredient uses "$selectedUnit" (${_unitDimension(selectedUnit)}) but linked inventory uses "$linkedUnit" (${_unitDimension(linkedUnit)}).',
                          style: const TextStyle(
                            color: AppColors.coral,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      TextField(
                        controller: invSearchCtrl,
                        decoration: InputDecoration(
                          hintText: 'Search inventory by name or SKU...',
                          isDense: true,
                          prefixIcon: const Icon(Icons.search, size: 18),
                          suffixIcon: invSearchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 16),
                                  onPressed: () {
                                    invSearchCtrl.clear();
                                    setDialogState(() => invSearchQuery = '');
                                  },
                                )
                              : null,
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (val) =>
                            setDialogState(() => invSearchQuery = val),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 150,
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.borderSubtle),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: filteredInv.isEmpty
                            ? const Center(
                                child: Text(
                                  'No matching inventory items found.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AdminColors.textMuted,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: filteredInv.length,
                                separatorBuilder: (_, __) =>
                                    const Divider(height: 1),
                                itemBuilder: (_, idx) {
                                  final inv = filteredInv[idx];
                                  final invId = inv['id'].toString();
                                  final isSelected =
                                      invId == selectedInventoryItemId;
                                  final div = inv['division']?.toString();
                                  return ListTile(
                                    dense: true,
                                    selected: isSelected,
                                    selectedTileColor: AppColors.lavenderLight
                                        .withValues(alpha: 0.45),
                                    title: Text(
                                      '${inv['name']} (${inv['sku']})',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${_divisionLabel(div)} · Unit: ${inv['unitOfMeasure']} · Avail: ${inv['availableStock']} ${inv['unitOfMeasure']}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: _divisionColor(div),
                                      ),
                                    ),
                                    trailing: isSelected
                                        ? const Icon(
                                            Icons.check_circle,
                                            color: AppColors.brandPurple,
                                            size: 18,
                                          )
                                        : null,
                                    onTap: () => setDialogState(() {
                                      selectedInventoryItemId = invId;
                                      if (existing == null ||
                                          existing.unitOfMeasure == null) {
                                        selectedUnit = _normalizeUnit(
                                          inv['unitOfMeasure']?.toString(),
                                        );
                                      }
                                      dialogError = null;
                                    }),
                                  );
                                },
                              ),
                      ),
                      const SizedBox(height: 14),
                      AdminImageUploadField(
                        apiClient: widget.session.apiClient,
                        controller: imageCtrl,
                        folder: 'byos',
                        label: 'Ingredient Image',
                        onUploadingChanged: (uploading) {
                          setDialogState(() => isUploading = uploading);
                        },
                      ),
                      if (dialogError != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          dialogError!,
                          style: const TextStyle(
                            color: AppColors.coral,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSaving ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: (isSaving || isUploading)
                    ? null
                    : () async {
                        if (formKey.currentState?.validate() != true) return;
                        if (hasUnitMismatch) {
                          setDialogState(() {
                            dialogError =
                                'Cannot link "$selectedUnit" (${_unitDimension(selectedUnit)}) with inventory unit "$linkedUnit" (${_unitDimension(linkedUnit)}). Please select a compatible unit.';
                          });
                          return;
                        }
                        setDialogState(() {
                          isSaving = true;
                          dialogError = null;
                        });
                        try {
                          final parsedGrams =
                              int.tryParse(gramsCtrl.text.trim());
                          final parsedPrice =
                              double.tryParse(priceCtrl.text.trim());
                          final clearLink = existing?.inventoryItemId != null &&
                              selectedInventoryItemId == null;
                          final res = existing == null
                              ? await widget.session.apiClient
                                  .addIngredientLibraryItem(
                                  name: nameCtrl.text.trim(),
                                  groupKey: _selectedGroupKey,
                                  imagePath: imageCtrl.text.trim(),
                                  grams: parsedGrams,
                                  price: parsedPrice,
                                  categoryId: _selectedCategoryId,
                                  inventoryItemId: selectedInventoryItemId,
                                  unitOfMeasure: selectedUnit,
                                )
                              : await widget.session.apiClient
                                  .updateIngredientLibraryItem(
                                  existing.id,
                                  name: nameCtrl.text.trim(),
                                  imagePath: imageCtrl.text.trim(),
                                  grams: parsedGrams,
                                  price: parsedPrice,
                                  categoryId: _selectedCategoryId,
                                  inventoryItemId: selectedInventoryItemId,
                                  clearInventoryLink: clearLink,
                                  unitOfMeasure: selectedUnit,
                                );
                          if (!ctx.mounted) return;
                          Navigator.of(ctx).pop(res);
                        } on AdminApiException catch (e) {
                          setDialogState(() {
                            dialogError = e.message;
                            isSaving = false;
                          });
                        } catch (e) {
                          setDialogState(() {
                            dialogError = 'Failed to save ingredient: $e';
                            isSaving = false;
                          });
                        }
                      },
                child: Text(
                  isUploading
                      ? 'Uploading Image...'
                      : isSaving
                          ? 'Saving...'
                          : 'Save',
                ),
              ),
            ],
          );
        },
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 300), () {
      nameCtrl.dispose();
      imageCtrl.dispose();
      gramsCtrl.dispose();
      priceCtrl.dispose();
      invSearchCtrl.dispose();
    });

    if (savedData != null && mounted) {
      _applyLibraryData(savedData);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Ingredient added to $groupLabel.'
                : 'Ingredient updated.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmAndDelete(_IngredientItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Ingredient'),
        content: Text(
          'Are you sure you want to delete "${item.name}"? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.coral),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    setState(() => _isMutating = true);
    try {
      final data = await widget.session.apiClient.deleteIngredientLibraryItem(
        item.id,
        categoryId: _selectedCategoryId,
      );
      if (!mounted) return;
      _applyLibraryData(data);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"${item.name}" deleted.')),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete ingredient: $e')),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _confirmAndDeleteGroup(_IngredientGroup group) async {
    final itemCount = _items.where((i) => i.groupKey == group.key).length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Group'),
        content: Text(
          itemCount > 0
              ? 'Are you sure you want to delete the "${group.label}" group and its $itemCount ingredient(s)? This action cannot be undone.'
              : 'Are you sure you want to delete the "${group.label}" group? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.coral),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    setState(() => _isMutating = true);
    try {
      final data = await widget.session.apiClient.deleteIngredientLibraryGroup(
        group.key,
        categoryId: _selectedCategoryId,
      );
      if (!mounted) return;
      _applyLibraryData(data);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Group "${group.label}" deleted.')),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete group: $e')),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _toggleItemVisibility(
    _IngredientItem item,
    bool nextVisible,
  ) async {
    setState(() => _isMutating = true);
    try {
      final data = await widget.session.apiClient.updateIngredientLibraryItem(
        item.id,
        name: item.name,
        imagePath: item.imagePath,
        isVisible: nextVisible,
        categoryId: _selectedCategoryId,
      );
      if (!mounted) return;
      _applyLibraryData(data);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextVisible
                ? '"${item.name}" is now visible.'
                : '"${item.name}" is now hidden.',
          ),
        ),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update visibility: $e')),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  String _resolveImageUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('assets/')) {
      return 'https://saladova-web.vercel.app/assets/$trimmed';
    }
    if (trimmed.startsWith('/')) {
      return 'https://saladova-api-saladovawork-3445.vercel.app$trimmed';
    }
    return trimmed;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const AdminLoadingView(
        label: 'Loading Ingredients & Toppings...',
      );
    }

    final selectedGroup = _groups
        .where((g) => g.key == _selectedGroupKey)
        .cast<_IngredientGroup?>()
        .firstOrNull;
    final groupLabel = selectedGroup?.label ?? 'Group';
    final groupItems = _items
        .where((i) => i.groupKey == _selectedGroupKey)
        .toList(growable: false);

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
                    'Ingredients & Toppings',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AdminColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Manage independent ingredient groups across Veggies, Toppings, Protein, Cheese, Fruits & Nuts, and Dips & Dressings.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AdminColors.textMuted,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isMutating ? null : _showDuplicateLibraryDialog,
                    icon: const Icon(Icons.copy_all_outlined, size: 18),
                    label: const Text('Duplicate'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AdminColors.primary,
                      side: BorderSide(
                        color: AdminColors.primary.withValues(alpha: 0.45),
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
                    onPressed: _isMutating ? null : _showAddGroupDialog,
                    icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                    label: const Text('Add Group'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AdminColors.primary,
                      side: BorderSide(
                        color: AdminColors.primary.withValues(alpha: 0.45),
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
                  if (selectedGroup != null)
                    OutlinedButton.icon(
                      onPressed: _isMutating
                          ? null
                          : () => _showRenameGroupDialog(selectedGroup),
                      icon: const Icon(Icons.drive_file_rename_outline,
                          size: 18),
                      label: const Text('Rename Group'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AdminColors.textPrimary,
                        side: BorderSide(
                          color: AdminColors.textMuted.withValues(alpha: 0.4),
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
                  if (selectedGroup != null && _groups.length > 1)
                    OutlinedButton.icon(
                      onPressed: _isMutating
                          ? null
                          : () => _confirmAndDeleteGroup(selectedGroup),
                      icon: const Icon(Icons.folder_delete_outlined, size: 18),
                      label: const Text('Delete Group'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.coral,
                        side: BorderSide(
                          color: AppColors.coral.withValues(alpha: 0.45),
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
                  if (_groups.isNotEmpty)
                    FilledButton.icon(
                      onPressed: _isMutating
                          ? null
                          : () => _showItemFormDialog(groupLabel: groupLabel),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add Ingredient'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AdminColors.primary,
                        foregroundColor: AppColors.pureWhite,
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
          const SizedBox(height: AppSpacing.space3),
          if (_freshCategories.isNotEmpty) ...[
            SizedBox(
              width: 340,
              child: DropdownButtonFormField<String>(
                key: ValueKey(_selectedCategoryId),
                initialValue: _freshCategories.any(
                  (c) => c['id']?.toString() == _selectedCategoryId,
                )
                    ? _selectedCategoryId
                    : null,
                decoration: InputDecoration(
                  labelText: 'Select Category',
                  filled: true,
                  fillColor: AppColors.pureWhite,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AdminColors.cardBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AdminColors.cardBorder),
                  ),
                ),
                items: _freshCategories
                    .map(
                      (c) => DropdownMenuItem<String>(
                        value: c['id']?.toString(),
                        child: Text((c['name'] ?? '').toString()),
                      ),
                    )
                    .toList(),
                onChanged: _isMutating
                    ? null
                    : (val) {
                        if (val != null && val.isNotEmpty) {
                          _load(categoryId: val);
                        }
                      },
              ),
            ),
            const SizedBox(height: AppSpacing.space3),
          ],
          const CatalogInfoNotice(
            icon: Icons.eco_outlined,
            text:
                'Manage your independent Ingredients & Toppings library organized by Fresh Menu category and group.',
          ),
          const SizedBox(height: AppSpacing.space3),
          if (_error != null) ...[
            AdminErrorBanner(message: _error!, onRetry: _load),
            const SizedBox(height: AppSpacing.space3),
          ],
          LayoutBuilder(
            builder: (context, outerConstraints) {
              final isWide = outerConstraints.maxWidth >= 860;
              final sidebarEntries = _sidebarCategoryIds
                  .map(
                    (id) => _freshCategories
                        .where((c) => c['id']?.toString() == id)
                        .firstOrNull,
                  )
                  .whereType<Map<String, dynamic>>()
                  .toList();

              final leftList = Container(
                width: isWide ? 260 : double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AdminColors.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Text(
                        'Category Libraries',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AdminColors.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    ...sidebarEntries.map((cat) {
                      final id = (cat['id'] ?? '').toString();
                      final name = (cat['name'] ?? '').toString();
                      final isSelected = id == _selectedCategoryId;
                      final itemCount =
                          (cat['itemCount'] as num?)?.toInt() ?? 0;
                      final hasLib = cat['hasLibrary'] == true;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: _isMutating
                              ? null
                              : () {
                                  if (id != _selectedCategoryId) {
                                    _load(categoryId: id);
                                  }
                                },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.lavenderLight
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: isSelected
                                  ? Border.all(
                                      color: AdminColors.primary
                                          .withValues(alpha: 0.35),
                                    )
                                  : null,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.eco_outlined,
                                  size: 16,
                                  color: isSelected
                                      ? AdminColors.primary
                                      : AdminColors.textMuted,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '$name – Ingredients & Toppings',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isSelected
                                          ? AdminColors.primary
                                          : AdminColors.textPrimary,
                                    ),
                                  ),
                                ),
                                if (hasLib)
                                  Text(
                                    '$itemCount',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: isSelected
                                          ? AdminColors.primary
                                          : AdminColors.textMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              );

              final rightContent = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!_hasLibrary)
                    AdminEmptyState(
                      icon: Icons.copy_all_outlined,
                      title: 'No library configured for this category yet',
                      subtitle:
                          'Click Duplicate to copy an existing library (such as Salads) into this category, or click Add Group to start from scratch.',
                      action: Wrap(
                        spacing: 10,
                        children: [
                          FilledButton.icon(
                            onPressed: _isMutating
                                ? null
                                : _showDuplicateLibraryDialog,
                            icon: const Icon(Icons.copy_all_outlined, size: 18),
                            label: const Text('Duplicate'),
                          ),
                          OutlinedButton.icon(
                            onPressed:
                                _isMutating ? null : _showAddGroupDialog,
                            icon: const Icon(
                              Icons.create_new_folder_outlined,
                              size: 18,
                            ),
                            label: const Text('Add Group'),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _groups.map((g) {
                        final count =
                            _items.where((i) => i.groupKey == g.key).length;
                        final selected = g.key == _selectedGroupKey;
                        return ChoiceChip(
                          label: Text('${g.label} ($count)'),
                          selected: selected,
                          onSelected: (_) =>
                              setState(() => _selectedGroupKey = g.key),
                        );
                      }).toList(),
                    ),
          const SizedBox(height: AppSpacing.space4),
          if (groupItems.isEmpty)
            AdminEmptyState(
              icon: Icons.eco_outlined,
              title: 'No items in $groupLabel yet',
              subtitle:
                  'Add your first ingredient to $groupLabel using the button below.',
              action: FilledButton.icon(
                onPressed: _isMutating
                    ? null
                    : () => _showItemFormDialog(groupLabel: groupLabel),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Ingredient'),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final cols = w >= 1160
                    ? 3
                    : (w >= 680 ? 2 : 1);
                const spacing = 12.0;
                final cardWidth = (w - (spacing * (cols - 1))) / cols;

                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: groupItems.map((item) {
                    final imgUrl = _resolveImageUrl(item.imagePath);
                    return SizedBox(
                      width: cardWidth,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.pureWhite,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AdminColors.cardBorder),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF6F7F9),
                                borderRadius: BorderRadius.circular(10),
                                border:
                                    Border.all(color: AppColors.borderSubtle),
                              ),
                              child: imgUrl.isNotEmpty
                                  ? Image.network(
                                      imgUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const Icon(
                                        Icons.eco_outlined,
                                        color: AdminColors.textMuted,
                                        size: 26,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.eco_outlined,
                                      color: AdminColors.textMuted,
                                      size: 26,
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    item.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: item.isVisible
                                          ? AdminColors.textPrimary
                                          : AdminColors.textMuted,
                                      height: 1.25,
                                    ),
                                  ),
                                  if (item.inventoryItem != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Inv: ${item.inventoryItem!['sku']} · ${_divisionLabel(item.inventoryItem!['division']?.toString())} · ${item.inventoryItem!['availableStock']} ${item.inventoryItem!['unitOfMeasure']}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: _divisionColor(
                                          item.inventoryItem!['division']
                                              ?.toString(),
                                        ),
                                      ),
                                    ),
                                  ] else if (item.inventoryItemId != null) ...[
                                    const SizedBox(height: 4),
                                    const Text(
                                      'Inv: Linked',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.brandPurple,
                                      ),
                                    ),
                                  ],
                                  if (!item.isVisible) ...[
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.coral
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        'Hidden',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.coral,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            Tooltip(
                              message: item.isVisible
                                  ? 'Visible (tap to hide)'
                                  : 'Hidden (tap to show)',
                              child: Transform.scale(
                                scale: 0.78,
                                child: Switch(
                                  value: item.isVisible,
                                  activeThumbColor: AdminColors.primary,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  onChanged: _isMutating
                                      ? null
                                      : (val) =>
                                          _toggleItemVisibility(item, val),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Edit Ingredient',
                              onPressed: _isMutating
                                  ? null
                                  : () => _showItemFormDialog(
                                        existing: item,
                                        groupLabel: groupLabel,
                                      ),
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: AdminColors.textMuted,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Delete Ingredient',
                              onPressed: _isMutating
                                  ? null
                                  : () => _confirmAndDelete(item),
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: AppColors.coral,
                              ),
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
                ],
              );

              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    leftList,
                    const SizedBox(width: AppSpacing.space4),
                    Expanded(child: rightContent),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  leftList,
                  const SizedBox(height: AppSpacing.space4),
                  rightContent,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
