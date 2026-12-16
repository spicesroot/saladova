import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/design/admin_design_system.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../catalog_helpers.dart';
import '../widgets/catalog_category_dialog.dart';

class CategoriesScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;
  final String? initialDivision;
  final String? initialSearch;
  final String? initialIsActive;

  const CategoriesScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
    this.initialDivision,
    this.initialSearch,
    this.initialIsActive,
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
  String _selectedDivision = kDivisionFreshMenu;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.initialDivision == kDivisionPantryStore ||
        widget.initialDivision == kDivisionFreshMenu) {
      _selectedDivision = widget.initialDivision!;
    }
    if ((widget.initialSearch ?? '').trim().isNotEmpty) {
      _searchCtrl.text = widget.initialSearch!.trim();
    }
    if (widget.initialIsActive == 'true') {
      _activeFilter = true;
    } else if (widget.initialIsActive == 'false') {
      _activeFilter = false;
    }
    _load();
  }

  void _syncUrl() {
    final params = <String, String>{
      'division': _selectedDivision,
      if (_searchCtrl.text.trim().isNotEmpty) 'search': _searchCtrl.text.trim(),
      if (_activeFilter != null) 'isActive': _activeFilter! ? 'true' : 'false',
    };
    context.go(Uri(path: '/catalog/categories', queryParameters: params).toString());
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
    final query = <String, String>{
      if (_searchCtrl.text.trim().isNotEmpty) 'search': _searchCtrl.text.trim(),
      if (_activeFilter != null) 'isActive': _activeFilter! ? 'true' : 'false',
    };
    final cached = widget.session.apiClient.peekCachedGet(
      '/admin/catalog/categories',
      query: query.isEmpty ? null : query,
    );
    if (cached != null) {
      setState(() {
        _categories = (cached['data'] as List<dynamic>? ?? [])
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
    final nextActive = !(cat['isActive'] == true);
    setState(() => _isMutating = true);
    try {
      await widget.session.apiClient.updateAdminCategoryStatus(
        cat['id'].toString(),
        nextActive,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${cat['name']} is now ${nextActive ? 'Active' : 'Inactive'}.',
          ),
          backgroundColor: AppColors.brandPurple,
        ),
      );
      await _load();
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AdminColors.errorText),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _moveCategory(
    List<Map<String, dynamic>> sectionCats,
    int index,
    int delta,
  ) async {
    final targetIndex = index + delta;
    if (targetIndex < 0 || targetIndex >= sectionCats.length) return;
    final reordered = List<Map<String, dynamic>>.from(sectionCats);
    final item = reordered.removeAt(index);
    reordered.insert(targetIndex, item);

    setState(() => _isMutating = true);
    try {
      final payload = <Map<String, dynamic>>[];
      for (var i = 0; i < reordered.length; i++) {
        payload.add({'id': reordered[i]['id'], 'displayOrder': i + 1});
      }
      await widget.session.apiClient.reorderAdminCategories(payload);
      await _load();
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AdminColors.errorText),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _categories
        .where((c) => resolveDivisionFromCategory(c) == _selectedDivision)
        .toList();
    final canReorder = _searchCtrl.text.trim().isEmpty && _activeFilter == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Catalog Categories',
                    style: AppTypography.heading1.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AdminColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Organize Fresh Menu and Pantry Store categories synchronized across App & Website.',
                    style: AppTypography.bodyBase.copyWith(
                      color: AdminColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: () async {
                final saved = await showCatalogCategoryModal(
                  context: context,
                  session: widget.session,
                  defaultDivision: _selectedDivision,
                );
                if (saved) await _load();
              },
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Category'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AdminColors.primary,
                foregroundColor: AppColors.pureWhite,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AdminSurfaceCard(
          padding: const EdgeInsets.all(14),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: kDivisionFreshMenu,
                    icon: Icon(Icons.lunch_dining_outlined, size: 17),
                    label: Text('Fresh Menu'),
                  ),
                  ButtonSegment(
                    value: kDivisionPantryStore,
                    icon: Icon(Icons.kitchen_outlined, size: 17),
                    label: Text('Pantry Store'),
                  ),
                ],
                selected: {_selectedDivision},
                onSelectionChanged: (s) {
                  setState(() => _selectedDivision = s.first);
                  _syncUrl();
                },
              ),
              SizedBox(
                width: 240,
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Search categories...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    isDense: true,
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 16),
                            onPressed: () {
                              _searchCtrl.clear();
                              _syncUrl();
                              _load();
                            },
                          )
                        : null,
                  ),
                  onSubmitted: (_) {
                    _syncUrl();
                    _load();
                  },
                ),
              ),
              SizedBox(
                width: 160,
                child: DropdownButtonFormField<bool?>(
                  initialValue: _activeFilter,
                  decoration: const InputDecoration(
                    labelText: 'Status',
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem<bool?>(value: null, child: Text('All')),
                    DropdownMenuItem<bool?>(value: true, child: Text('Active')),
                    DropdownMenuItem<bool?>(
                        value: false, child: Text('Inactive')),
                  ],
                  onChanged: (v) {
                    setState(() => _activeFilter = v);
                    _syncUrl();
                    _load();
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (_error != null) ...[
          AdminErrorBanner(message: _error!, onRetry: _load),
          const SizedBox(height: 16),
        ],
        Expanded(
          child: _isLoading
              ? const AdminLoadingView(label: 'Loading categories...')
              : filtered.isEmpty
                  ? AdminEmptyState(
                      icon: Icons.category_outlined,
                      title: 'No categories found',
                      subtitle:
                          'Create a category in ${divisionDisplayTitle(_selectedDivision)} to display products.',
                    )
                  : SingleChildScrollView(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final cols = constraints.maxWidth >= 1080
                              ? 3
                              : (constraints.maxWidth >= 680 ? 2 : 1);
                          const spacing = 14.0;
                          final cardWidth =
                              (constraints.maxWidth - (spacing * (cols - 1))) /
                                  cols;
                          return Wrap(
                            spacing: spacing,
                            runSpacing: spacing,
                            children: List.generate(filtered.length, (i) {
                              final cat = filtered[i];
                              return SizedBox(
                                width: cardWidth,
                                child: _CompactCategoryCard(
                                  category: cat,
                                  index: i,
                                  totalCount: filtered.length,
                                  canReorder: canReorder,
                                  isMutating: _isMutating,
                                  onEdit: () async {
                                    final saved = await showCatalogCategoryModal(
                                      context: context,
                                      session: widget.session,
                                      existing: cat,
                                      defaultDivision: _selectedDivision,
                                    );
                                    if (saved) await _load();
                                  },
                                  onToggleStatus: () => _toggleStatus(cat),
                                  onDelete: () async {
                                    final deleted =
                                        await confirmAndDeleteCategory(
                                      context: context,
                                      session: widget.session,
                                      category: cat,
                                    );
                                    if (deleted) await _load();
                                  },
                                  onMoveUp: () => _moveCategory(filtered, i, -1),
                                  onMoveDown: () =>
                                      _moveCategory(filtered, i, 1),
                                ),
                              );
                            }),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}

class _CompactCategoryCard extends StatefulWidget {
  final Map<String, dynamic> category;
  final int index;
  final int totalCount;
  final bool canReorder;
  final bool isMutating;
  final VoidCallback onEdit;
  final VoidCallback onToggleStatus;
  final VoidCallback onDelete;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;

  const _CompactCategoryCard({
    required this.category,
    required this.index,
    required this.totalCount,
    required this.canReorder,
    required this.isMutating,
    required this.onEdit,
    required this.onToggleStatus,
    required this.onDelete,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  @override
  State<_CompactCategoryCard> createState() => _CompactCategoryCardState();
}

class _CompactCategoryCardState extends State<_CompactCategoryCard> {
  bool _hovered = false;

  IconData _iconForCategory(Map<String, dynamic> c) {
    final code = (c['code'] ?? '').toString().trim().toUpperCase();
    final name = (c['name'] ?? '').toString().trim().toUpperCase();
    if ((code.contains('SMOOTHIE') || name.contains('SMOOTHIE')) &&
        (c['iconKey']?.toString().trim().isEmpty ?? true)) {
      return Icons.blender_outlined;
    }
    return resolveCategoryIconData(c);
  }

  Widget _compactIconBtn({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
    Color? color,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 17, color: color ?? AdminColors.textMuted),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.category;
    final isActive = c['isActive'] == true;
    final productCount =
        ((c['_count'] as Map<String, dynamic>?)?['products'] as num?)?.toInt() ??
            0;
    final description = (c['description'] ?? '').toString().trim();
    final code = (c['code'] ?? '').toString().trim();
    final displayOrder = c['displayOrder'] ?? 0;
    final division = resolveDivisionFromCategory(c);
    final isPantry = division == kDivisionPantryStore;
    final categoryIcon = _iconForCategory(c);

    final iconBg =
        isPantry ? const Color(0xFFF1F7F4) : const Color(0xFFF5F0FF);
    final iconBorder =
        isPantry ? const Color(0xFFDDECE3) : const Color(0xFFE7E0F6);
    final iconColor =
        isPantry ? const Color(0xFF2D6A4F) : AdminColors.primary;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AdminColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _hovered
                ? AdminColors.primary.withValues(alpha: 0.35)
                : AdminColors.cardBorder,
          ),
          boxShadow: _hovered ? AdminShadows.elevated : AdminShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: iconBorder),
                  ),
                  child: Icon(categoryIcon, size: 22, color: iconColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (c['name'] ?? 'Untitled').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AdminColors.textPrimary,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$code · Order #$displayOrder',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AdminColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                CatalogStatusBadge(isActive: isActive),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              description.isEmpty ? 'No description added yet.' : description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySmall.copyWith(
                fontSize: 12.5,
                color: AdminColors.textMuted,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            const Divider(height: 1, color: AdminColors.divider),
            const SizedBox(height: 8),
            Row(
              children: [
                AdminStatusBadge(
                  label: '$productCount product${productCount == 1 ? '' : 's'}',
                  tone: AdminBadgeTone.purple,
                  icon: Icons.inventory_2_outlined,
                ),
                const Spacer(),
                if (widget.canReorder) ...[
                  _compactIconBtn(
                    tooltip: 'Move Up',
                    icon: Icons.arrow_upward_rounded,
                    onPressed: (widget.isMutating || widget.index == 0)
                        ? null
                        : widget.onMoveUp,
                  ),
                  _compactIconBtn(
                    tooltip: 'Move Down',
                    icon: Icons.arrow_downward_rounded,
                    onPressed: (widget.isMutating ||
                            widget.index == widget.totalCount - 1)
                        ? null
                        : widget.onMoveDown,
                  ),
                ],
                _compactIconBtn(
                  tooltip: 'Edit Category',
                  icon: Icons.edit_outlined,
                  onPressed: widget.isMutating ? null : widget.onEdit,
                  color: AdminColors.textPrimary,
                ),
                _compactIconBtn(
                  tooltip: isActive ? 'Deactivate' : 'Activate',
                  icon: isActive
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  onPressed: widget.isMutating ? null : widget.onToggleStatus,
                ),
                _compactIconBtn(
                  tooltip: 'Delete Category',
                  icon: Icons.delete_outline,
                  onPressed: widget.isMutating ? null : widget.onDelete,
                  color: AppColors.coral,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
