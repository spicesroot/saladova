import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../../catalog/catalog_helpers.dart';

class ByosCategoriesScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const ByosCategoriesScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<ByosCategoriesScreen> createState() => _ByosCategoriesScreenState();
}

class _ByosCategoriesScreenState extends State<ByosCategoriesScreen> {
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
  void didUpdateWidget(ByosCategoriesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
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
      final list = await widget.session.apiClient.getAdminByosCategories(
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
        _error = 'Failed to load BYOS categories: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleStatus(Map<String, dynamic> cat) async {
    final nextActive = !(cat['isActive'] == true);
    setState(() => _isMutating = true);
    try {
      await widget.session.apiClient.updateAdminByosCategoryStatus(
        cat['id'].toString(),
        nextActive,
      );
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

  Future<void> _moveOrder(int index, int delta) async {
    final target = index + delta;
    if (target < 0 || target >= _categories.length) return;
    final reordered = List<Map<String, dynamic>>.from(_categories);
    final moved = reordered.removeAt(index);
    reordered.insert(target, moved);

    final items = <Map<String, dynamic>>[];
    for (var i = 0; i < reordered.length; i++) {
      items.add({'id': reordered[i]['id'], 'displayOrder': i + 1});
    }

    setState(() => _isMutating = true);
    try {
      final updated =
          await widget.session.apiClient.reorderAdminByosCategories(items);
      if (!mounted) return;
      setState(() {
        _categories = updated.cast<Map<String, dynamic>>();
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _openModal([Map<String, dynamic>? existing]) async {
    final isEdit = existing != null;
    final codeCtrl =
        TextEditingController(text: existing?['code']?.toString() ?? '');
    final nameCtrl =
        TextEditingController(text: existing?['name']?.toString() ?? '');
    final descCtrl =
        TextEditingController(text: existing?['description']?.toString() ?? '');
    final minCtrl = TextEditingController(
      text: '${existing?['minSelections'] ?? 0}',
    );
    final maxCtrl = TextEditingController(
      text: '${existing?['maxSelections'] ?? 5}',
    );
    final orderCtrl = TextEditingController(
      text: '${existing?['displayOrder'] ?? _categories.length + 1}',
    );
    var isMandatory = existing?['isMandatory'] == true;
    var isActive = existing == null ? true : existing['isActive'] == true;
    final formKey = GlobalKey<FormState>();
    String? modalError;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(isEdit ? 'Edit BYOS Category' : 'New BYOS Category'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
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
                      controller: codeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Category Code *',
                        hintText: 'e.g. BASE_GREENS',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    TextFormField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Category Name *',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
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
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: minCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Min Selections *',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) {
                              final n = int.tryParse(v?.trim() ?? '');
                              return (n == null || n < 0) ? '>= 0' : null;
                            },
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space3),
                        Expanded(
                          child: TextFormField(
                            controller: maxCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Max Selections *',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) {
                              final n = int.tryParse(v?.trim() ?? '');
                              return (n == null || n < 1) ? '>= 1' : null;
                            },
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space3),
                        Expanded(
                          child: TextFormField(
                            controller: orderCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Order',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.space2),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Mandatory Category'),
                      value: isMandatory,
                      onChanged: (v) => setModalState(() => isMandatory = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Active'),
                      value: isActive,
                      onChanged: (v) => setModalState(() => isActive = v),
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
                      final minSel = int.parse(minCtrl.text.trim());
                      final maxSel = int.parse(maxCtrl.text.trim());
                      if (maxSel < minSel) {
                        setModalState(() {
                          modalError = 'Max selections cannot be less than Min.';
                        });
                        return;
                      }
                      setModalState(() {
                        saving = true;
                        modalError = null;
                      });
                      final payload = {
                        'code': codeCtrl.text.trim(),
                        'name': nameCtrl.text.trim(),
                        'description': descCtrl.text.trim(),
                        'minSelections': minSel,
                        'maxSelections': maxSel,
                        'displayOrder': int.tryParse(orderCtrl.text.trim()) ?? 1,
                        'isMandatory': isMandatory,
                        'isActive': isActive,
                      };
                      try {
                        if (isEdit) {
                          await widget.session.apiClient
                              .updateAdminByosCategory(
                            existing['id'].toString(),
                            payload,
                          );
                        } else {
                          await widget.session.apiClient
                              .createAdminByosCategory(payload);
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
                          modalError = 'Failed to save category: $e';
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

  @override
  Widget build(BuildContext context) {
    final canReorder = _searchCtrl.text.trim().isEmpty && _activeFilter == null;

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
                  'BYOS Ingredient Categories',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkCharcoal,
                  ),
                ),
              ],
            ),
            FilledButton.icon(
              onPressed: _isMutating ? null : () => _openModal(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New BYOS Category'),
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
              width: 260,
              child: TextField(
                controller: _searchCtrl,
                onSubmitted: (_) => _load(),
                decoration: const InputDecoration(
                  hintText: 'Search name or code...',
                  prefixIcon: Icon(Icons.search, size: 18),
                  isDense: true,
                  border: OutlineInputBorder(),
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
              onChanged: (v) {
                setState(() => _activeFilter = v);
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
          const SizedBox(height: AppSpacing.space3),
        ],
        Expanded(
          child: _isLoading
              ? const AdminLoadingView(label: 'Loading BYOS categories...')
              : _categories.isEmpty
                  ? const AdminEmptyState(
                      icon: Icons.category_outlined,
                      title: 'No BYOS categories found',
                      subtitle: 'Try clearing filters or create a new category.',
                    )
                  : ListView.separated(
                      itemCount: _categories.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.space2),
                      itemBuilder: (context, idx) {
                        final c = _categories[idx];
                        final isActive = c['isActive'] == true;
                        final count =
                            (c['_count']?['ingredients'] as num?)?.toInt() ?? 0;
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
                                          '#${c['displayOrder']} ${c['name']}',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.darkCharcoal,
                                          ),
                                        ),
                                        Text(
                                          c['code']?.toString() ?? '',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontFamily: 'monospace',
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                        CatalogStatusBadge(isActive: isActive),
                                        if (c['isMandatory'] == true)
                                          const Text(
                                            '· Mandatory',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.brandPurple,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Min ${c['minSelections']} / Max ${c['maxSelections']} selections · $count ingredient(s)',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (canReorder) ...[
                                IconButton(
                                  tooltip: 'Move Up',
                                  onPressed: (_isMutating || idx == 0)
                                      ? null
                                      : () => _moveOrder(idx, -1),
                                  icon: const Icon(Icons.arrow_upward, size: 18),
                                ),
                                IconButton(
                                  tooltip: 'Move Down',
                                  onPressed: (_isMutating ||
                                          idx == _categories.length - 1)
                                      ? null
                                      : () => _moveOrder(idx, 1),
                                  icon:
                                      const Icon(Icons.arrow_downward, size: 18),
                                ),
                              ],
                              IconButton(
                                tooltip: 'Edit',
                                onPressed:
                                    _isMutating ? null : () => _openModal(c),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                              ),
                              OutlinedButton(
                                onPressed: _isMutating
                                    ? null
                                    : () => _toggleStatus(c),
                                child:
                                    Text(isActive ? 'Deactivate' : 'Activate'),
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
