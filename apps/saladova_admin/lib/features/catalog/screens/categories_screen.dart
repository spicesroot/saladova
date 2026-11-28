import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_image_field.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../catalog_helpers.dart';

class CategoriesScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const CategoriesScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _categories = [];
  bool _isLoading = true;
  bool _isMutating = false;
  bool? _activeFilter;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(CategoriesScreen oldWidget) {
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
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await widget.session.apiClient.getAdminCategories(
        search: _searchCtrl.text,
        isActive: _activeFilter,
      );
      if (!mounted) return;
      setState(() {
        _categories = list.cast<Map<String, dynamic>>();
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
        _error = 'Failed to load categories: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleStatus(Map<String, dynamic> cat) async {
    final id = cat['id']?.toString() ?? '';
    final nextActive = !(cat['isActive'] == true);
    setState(() => _isMutating = true);
    try {
      await widget.session.apiClient.updateAdminCategoryStatus(id, nextActive);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Category "${cat['name']}" ${nextActive ? 'activated' : 'deactivated'}.',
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

  Future<void> _moveOrder(int index, int delta) async {
    final target = index + delta;
    if (target < 0 || target >= _categories.length) return;
    final reordered = List<Map<String, dynamic>>.from(_categories);
    final item = reordered.removeAt(index);
    reordered.insert(target, item);

    final payload = <Map<String, dynamic>>[];
    for (var i = 0; i < reordered.length; i++) {
      payload.add({
        'id': reordered[i]['id'],
        'displayOrder': i + 1,
      });
    }

    setState(() => _isMutating = true);
    try {
      final updated =
          await widget.session.apiClient.reorderAdminCategories(payload);
      if (!mounted) return;
      if (_searchCtrl.text.trim().isEmpty && _activeFilter == null) {
        setState(() {
          _categories = updated.cast<Map<String, dynamic>>();
        });
      } else {
        await _load();
      }
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _openCategoryModal([Map<String, dynamic>? existing]) async {
    final isEdit = existing != null;
    final codeCtrl = TextEditingController(text: existing?['code']?.toString() ?? '');
    final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    final descCtrl = TextEditingController(
      text: existing?['description']?.toString() ?? '',
    );
    final imageCtrl = TextEditingController(
      text: existing?['imageUrl']?.toString() ?? '',
    );
    final orderCtrl = TextEditingController(
      text: existing?['displayOrder']?.toString() ?? '${_categories.length + 1}',
    );
    var isActive = existing == null ? true : existing['isActive'] == true;
    final formKey = GlobalKey<FormState>();
    String? modalError;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(isEdit ? 'Edit Category' : 'New Category'),
          content: SizedBox(
            width: 460,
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
                    TextFormField(
                      controller: codeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Category Code *',
                        hintText: 'e.g. SIGNATURE_SALADS',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Code is required' : null,
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    TextFormField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Category Name *',
                        hintText: 'e.g. Signature Salads',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Name is required' : null,
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    TextFormField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    AdminImageUploadField(
                      apiClient: widget.session.apiClient,
                      controller: imageCtrl,
                      folder: 'categories',
                      label: 'Category Image',
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: orderCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Display Order',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return null;
                              final parsed = int.tryParse(v.trim());
                              if (parsed == null || parsed < 0) {
                                return 'Non-negative integer';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space4),
                        Expanded(
                          child: SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Active'),
                            value: isActive,
                            onChanged: (val) => setModalState(() => isActive = val),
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
                      try {
                        final displayOrder = int.tryParse(orderCtrl.text.trim());
                        if (isEdit) {
                          await widget.session.apiClient.updateAdminCategory(
                            existing['id'].toString(),
                            {
                              'code': codeCtrl.text.trim(),
                              'name': nameCtrl.text.trim(),
                              'description': descCtrl.text.trim(),
                              'imageUrl': imageCtrl.text.trim(),
                              if (displayOrder != null) 'displayOrder': displayOrder,
                              'isActive': isActive,
                            },
                          );
                        } else {
                          await widget.session.apiClient.createAdminCategory(
                            code: codeCtrl.text.trim(),
                            name: nameCtrl.text.trim(),
                            description: descCtrl.text.trim(),
                            imageUrl: imageCtrl.text.trim(),
                            displayOrder: displayOrder,
                            isActive: isActive,
                          );
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isEdit ? 'Category updated.' : 'Category created.',
                              ),
                            ),
                          );
                          _load();
                        }
                      } on AdminApiException catch (e) {
                        setModalState(() {
                          modalError = e.message;
                          saving = false;
                        });
                      } catch (e) {
                        setModalState(() {
                          modalError = 'Failed to save category: $e';
                          saving = false;
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : (isEdit ? 'Save Changes' : 'Create')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canReorder = _searchCtrl.text.trim().isEmpty && _activeFilter == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.space3,
          runSpacing: AppSpacing.space3,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Shared Catalogue Categories',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkCharcoal,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Categories power Android, iOS, and Customer Web navigation. Deactivate safely instead of deleting.',
                  style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                ),
              ],
            ),
            FilledButton.icon(
              onPressed: _isMutating ? null : () => _openCategoryModal(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New Category'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.space4),
        Wrap(
          spacing: AppSpacing.space3,
          runSpacing: AppSpacing.space3,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 280,
              child: TextField(
                controller: _searchCtrl,
                onSubmitted: (_) => _load(),
                decoration: InputDecoration(
                  hintText: 'Search category name or code...',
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
            DropdownButton<bool?>(
              value: _activeFilter,
              hint: const Text('All Statuses'),
              items: const [
                DropdownMenuItem(value: null, child: Text('All Statuses')),
                DropdownMenuItem(value: true, child: Text('Active Only')),
                DropdownMenuItem(value: false, child: Text('Inactive Only')),
              ],
              onChanged: (val) {
                setState(() => _activeFilter = val);
                _load();
              },
            ),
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
              ? const AdminLoadingView(label: 'Loading categories...')
              : _categories.isEmpty
                  ? const AdminEmptyState(
                      icon: Icons.category_outlined,
                      title: 'No categories found',
                      subtitle: 'Try adjusting filters or create a new category.',
                    )
                  : ListView.separated(
                      itemCount: _categories.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.space2),
                      itemBuilder: (context, index) {
                        final cat = _categories[index];
                        final isActive = cat['isActive'] == true;
                        final count =
                            (cat['_count']?['products'] as num?)?.toInt() ?? 0;
                        final imageUrl = cat['imageUrl']?.toString() ?? '';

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
                              Container(
                                width: 38,
                                height: 38,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF3F4F6),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '#${cat['displayOrder'] ?? index + 1}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: AppColors.darkCharcoal,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.space3),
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
                                          cat['name']?.toString() ?? '',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.darkCharcoal,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF3F4F6),
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            cat['code']?.toString() ?? '',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontFamily: 'monospace',
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                        ),
                                        CatalogStatusBadge(isActive: isActive),
                                        Text(
                                          '$count product${count == 1 ? '' : 's'}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if ((cat['description']?.toString() ?? '')
                                        .isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        cat['description'].toString(),
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                    if (imageUrl.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Image ref: $imageUrl',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (canReorder) ...[
                                IconButton(
                                  tooltip: 'Move Up',
                                  onPressed: (_isMutating || index == 0)
                                      ? null
                                      : () => _moveOrder(index, -1),
                                  icon: const Icon(Icons.arrow_upward, size: 18),
                                ),
                                IconButton(
                                  tooltip: 'Move Down',
                                  onPressed: (_isMutating ||
                                          index == _categories.length - 1)
                                      ? null
                                      : () => _moveOrder(index, 1),
                                  icon:
                                      const Icon(Icons.arrow_downward, size: 18),
                                ),
                              ],
                              IconButton(
                                tooltip: 'Edit Category',
                                onPressed: _isMutating
                                    ? null
                                    : () => _openCategoryModal(cat),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                              ),
                              const SizedBox(width: 4),
                              OutlinedButton(
                                onPressed: _isMutating
                                    ? null
                                    : () => _toggleStatus(cat),
                                child: Text(isActive ? 'Deactivate' : 'Activate'),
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
