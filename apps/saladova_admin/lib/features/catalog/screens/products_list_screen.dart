import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/design/admin_design_system.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../catalog_helpers.dart';
import '../widgets/catalog_category_dialog.dart';
import '../widgets/fresh_menu_category_management_panel.dart';

class ProductsListScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;
  final String? initialDivision;
  final String? initialCategoryId;
  final String? initialView;
  final String? initialCatSearch;
  final String? initialCatActive;
  final String? initialSearch;
  final String? initialProductType;
  final String? initialIsActive;
  final String? initialSortBy;
  final String? initialSortDir;
  final int? initialPage;

  const ProductsListScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
    this.initialDivision,
    this.initialCategoryId,
    this.initialView,
    this.initialCatSearch,
    this.initialCatActive,
    this.initialSearch,
    this.initialProductType,
    this.initialIsActive,
    this.initialSortBy,
    this.initialSortDir,
    this.initialPage,
  });

  @override
  State<ProductsListScreen> createState() => _ProductsListScreenState();
}

class _ProductsListScreenState extends State<ProductsListScreen> {
  final _searchCtrl = TextEditingController();
  final _catSearchCtrl = TextEditingController();

  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _products = [];
  bool _isLoading = true;
  bool _isMutating = false;
  final Set<String> _mutatingProductIds = {};
  String? _error;

  String? _selectedDivision; // null = Root (Fresh Menu + Pantry Store cards)
  Map<String, dynamic>? _selectedCategory;
  bool _showCategoryManagement = false;

  bool? _catActiveFilter;
  String? _selectedProductType;
  bool? _selectedIsActive;
  String _sortBy = 'createdAt';
  String _sortDir = 'desc';
  int _page = 1;
  int _total = 0;
  int _totalPages = 1;

  @override
  void initState() {
    super.initState();
    _selectedDivision = _normalizeDivision(widget.initialDivision);
    _showCategoryManagement =
        _selectedDivision == kDivisionFreshMenu &&
        widget.initialView == 'management';
    if ((widget.initialCatSearch ?? '').trim().isNotEmpty) {
      _catSearchCtrl.text = widget.initialCatSearch!.trim();
    }
    if (widget.initialCatActive == 'true') {
      _catActiveFilter = true;
    } else if (widget.initialCatActive == 'false') {
      _catActiveFilter = false;
    }
    if ((widget.initialSearch ?? '').trim().isNotEmpty) {
      _searchCtrl.text = widget.initialSearch!.trim();
    }
    if ((widget.initialProductType ?? '').trim().isNotEmpty) {
      _selectedProductType = widget.initialProductType!.trim();
    }
    if (widget.initialIsActive == 'true') {
      _selectedIsActive = true;
    } else if (widget.initialIsActive == 'false') {
      _selectedIsActive = false;
    }
    if ((widget.initialSortBy ?? '').trim().isNotEmpty) {
      _sortBy = widget.initialSortBy!.trim();
    }
    if (widget.initialSortDir == 'asc' || widget.initialSortDir == 'desc') {
      _sortDir = widget.initialSortDir!;
    }
    if (widget.initialPage != null && widget.initialPage! > 0) {
      _page = widget.initialPage!;
    }

    final initCatId = widget.initialCategoryId?.trim();
    if (initCatId != null && initCatId.isNotEmpty) {
      Future.wait([
        _loadCategories(targetCategoryId: initCatId, loadProductsAfter: false),
        _loadCategoryProductsById(initCatId),
      ]);
    } else {
      _loadCategories();
    }
  }

  void _syncUrl() {
    final catId = _selectedCategory?['id']?.toString();
    final params = <String, String>{
      if (_selectedDivision != null) 'division': _selectedDivision!,
      if (catId != null && catId.isNotEmpty) 'categoryId': catId,
      if (catId == null &&
          _selectedDivision == kDivisionFreshMenu &&
          _showCategoryManagement)
        'view': 'management',
      if (catId == null && _catSearchCtrl.text.trim().isNotEmpty)
        'catSearch': _catSearchCtrl.text.trim(),
      if (catId == null && _catActiveFilter != null)
        'catActive': _catActiveFilter! ? 'true' : 'false',
      if (catId != null && _searchCtrl.text.trim().isNotEmpty)
        'search': _searchCtrl.text.trim(),
      if (catId != null && _selectedProductType != null)
        'productType': _selectedProductType!,
      if (catId != null && _selectedIsActive != null)
        'isActive': _selectedIsActive! ? 'true' : 'false',
      if (catId != null && _sortBy != 'createdAt') 'sortBy': _sortBy,
      if (catId != null && _sortDir != 'desc') 'sortDir': _sortDir,
      if (catId != null && _page > 1) 'page': _page.toString(),
    };
    context.go(
      Uri(
        path: '/catalog/products',
        queryParameters: params.isEmpty ? null : params,
      ).toString(),
    );
  }

  String? _normalizeDivision(String? raw) {
    if (raw == kDivisionFreshMenu || raw == kDivisionPantryStore) return raw;
    return null;
  }

  @override
  void didUpdateWidget(ProductsListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final routeChanged = oldWidget.initialDivision != widget.initialDivision ||
        oldWidget.initialCategoryId != widget.initialCategoryId ||
        oldWidget.initialView != widget.initialView;
    if (routeChanged) {
      final nextDiv = _normalizeDivision(widget.initialDivision);
      final nextCatId = widget.initialCategoryId?.trim();
      if (nextCatId == null || nextCatId.isEmpty) {
        setState(() {
          _selectedDivision = nextDiv;
          _selectedCategory = null;
          _showCategoryManagement =
              nextDiv == kDivisionFreshMenu && widget.initialView == 'management';
          _catSearchCtrl.clear();
          _catActiveFilter = null;
        });
        if (_categories.isEmpty) {
          _loadCategories();
        }
      } else {
        final match = _categories.where((c) => c['id']?.toString() == nextCatId);
        if (match.isNotEmpty) {
          final cat = match.first;
          setState(() {
            _selectedCategory = cat;
            _selectedDivision = nextDiv ?? resolveDivisionFromCategory(cat);
            _searchCtrl.clear();
            _selectedProductType = null;
            _selectedIsActive = null;
            _page = 1;
          });
          _loadCategoryProducts();
        } else {
          _loadCategories(targetCategoryId: nextCatId);
        }
      }
      return;
    }

    if (oldWidget.refreshToken != widget.refreshToken) {
      if (_selectedCategory != null) {
        _loadCategoryProducts();
      } else {
        _loadCategories();
      }
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _catSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCategories({
    String? targetCategoryId,
    bool loadProductsAfter = true,
  }) async {
    final cached = widget.session.apiClient.peekCachedGet('/admin/catalog/categories');
    if (cached == null) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    } else {
      final cachedList =
          (cached['data'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
      final wantedId = targetCategoryId ?? _selectedCategory?['id']?.toString();
      Map<String, dynamic>? matched;
      if (wantedId != null && wantedId.isNotEmpty) {
        final m = cachedList.where((c) => c['id']?.toString() == wantedId);
        if (m.isNotEmpty) matched = m.first;
      }
      setState(() {
        _categories = cachedList;
        if (matched != null) {
          _selectedCategory = matched;
          _selectedDivision = _normalizeDivision(widget.initialDivision) ??
              resolveDivisionFromCategory(matched);
        }
        _isLoading = false;
        _error = null;
      });
      if (matched != null && targetCategoryId != null && loadProductsAfter) {
        await _loadCategoryProducts();
      }
      return;
    }
    try {
      final cats = await widget.session.apiClient.getAdminCategories();
      if (!mounted) return;
      final list = cats.cast<Map<String, dynamic>>();
      final wantedId = targetCategoryId ?? _selectedCategory?['id']?.toString();
      Map<String, dynamic>? matchedCat;
      if (wantedId != null && wantedId.isNotEmpty) {
        final matches = list.where((c) => c['id']?.toString() == wantedId);
        if (matches.isNotEmpty) {
          matchedCat = matches.first;
        }
      }
      setState(() {
        _categories = list;
        if (matchedCat != null) {
          _selectedCategory = matchedCat;
          _selectedDivision = _normalizeDivision(widget.initialDivision) ??
              resolveDivisionFromCategory(matchedCat);
        }
        _isLoading = false;
      });
      if (matchedCat != null && targetCategoryId != null && loadProductsAfter) {
        await _loadCategoryProducts();
      }
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load catalog: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadCategoryProducts() async {
    final catId = _selectedCategory?['id']?.toString();
    if (catId == null || catId.isEmpty) return;
    await _loadCategoryProductsById(catId);
  }

  Future<void> _loadCategoryProductsById(String categoryId) async {
    final query = <String, String>{
      'page': '$_page',
      'limit': '24',
      'categoryId': categoryId,
      if (_searchCtrl.text.trim().isNotEmpty) 'search': _searchCtrl.text.trim(),
      if (_selectedProductType != null && _selectedProductType!.isNotEmpty)
        'productType': _selectedProductType!,
      if (_selectedIsActive != null)
        'isActive': _selectedIsActive! ? 'true' : 'false',
      if (_sortBy.isNotEmpty) 'sortBy': _sortBy,
      if (_sortDir.isNotEmpty) 'sortDir': _sortDir,
    };
    final cached = widget.session.apiClient
        .peekCachedGet('/admin/catalog/products', query: query);
    if (cached != null) {
      final data = (cached['data'] as Map<String, dynamic>?) ?? {};
      final items =
          (data['items'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
      setState(() {
        _products = items;
        _total = (data['total'] as num?)?.toInt() ?? items.length;
        _totalPages = (data['totalPages'] as num?)?.toInt() ?? 1;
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
      final res = await widget.session.apiClient.getAdminProducts(
        search: _searchCtrl.text,
        categoryId: categoryId,
        productType: _selectedProductType,
        isActive: _selectedIsActive,
        sortBy: _sortBy,
        sortDir: _sortDir,
        page: _page,
        limit: 24,
      );
      if (!mounted) return;
      final items =
          (res['items'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
      setState(() {
        _products = items;
        _total = (res['total'] as num?)?.toInt() ?? items.length;
        _totalPages = (res['totalPages'] as num?)?.toInt() ?? 1;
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
        _error = 'Failed to load products: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleProductStatus(Map<String, dynamic> product) async {
    final id = product['id']?.toString() ?? '';
    if (id.isEmpty || _mutatingProductIds.contains(id)) return;
    final nextActive = !(product['isActive'] == true);
    setState(() => _mutatingProductIds.add(id));
    try {
      final res = await widget.session.apiClient.updateAdminProductStatus(
        id,
        nextActive,
      );
      final updated = res['data'] as Map<String, dynamic>?;
      if (!mounted) return;
      setState(() {
        final idx = _products.indexWhere((e) => e['id']?.toString() == id);
        if (idx != -1) {
          if (_selectedIsActive != null && _selectedIsActive != nextActive) {
            _products.removeAt(idx);
            _total = (_total > 0) ? _total - 1 : 0;
          } else {
            _products[idx] = (updated != null && updated.isNotEmpty)
                ? updated
                : {..._products[idx], 'isActive': nextActive};
          }
        }
      });
      SaladovaNotification.showSuccess(
        context,
        '${product['name']} is now ${nextActive ? 'Active' : 'Inactive'}.',
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      SaladovaNotification.showError(context, e.message);
    } finally {
      if (mounted) setState(() => _mutatingProductIds.remove(id));
    }
  }

  Future<void> _toggleCategoryStatus(Map<String, dynamic> cat) async {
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
      await _loadCategories();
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
    final moved = reordered.removeAt(index);
    reordered.insert(targetIndex, moved);

    setState(() => _isMutating = true);
    try {
      final payload = <Map<String, dynamic>>[];
      for (var i = 0; i < reordered.length; i++) {
        payload.add({'id': reordered[i]['id'], 'displayOrder': i + 1});
      }
      await widget.session.apiClient.reorderAdminCategories(payload);
      await _loadCategories();
    } on AdminApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AdminColors.errorText),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  void _openNewProduct({Map<String, dynamic>? category, String? division}) {
    final div = division ??
        (category != null ? resolveDivisionFromCategory(category) : kDivisionFreshMenu);
    final pType = defaultProductTypeForDivision(div);
    final q = <String, String>{'productType': pType};
    if (category != null && category['id'] != null) {
      q['categoryId'] = category['id'].toString();
    }
    final uri = Uri(path: '/catalog/products/new', queryParameters: q);
    context.go(uri.toString());
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedCategory != null) {
      return _buildCategoryProductsView();
    }
    if (_selectedDivision != null) {
      return _buildDivisionCategoriesView(_selectedDivision!);
    }
    return _buildDivisionOverview();
  }

  // ===========================================================================
  // LEVEL 1: FRESH MENU & PANTRY STORE OVERVIEW CARDS
  // ===========================================================================

  Widget _buildDivisionOverview() {
    final freshCats = _categories
        .where((c) => resolveDivisionFromCategory(c) == kDivisionFreshMenu)
        .toList();
    final pantryCats = _categories
        .where((c) => resolveDivisionFromCategory(c) == kDivisionPantryStore)
        .toList();

    int sumProducts(List<Map<String, dynamic>> list) => list.fold<int>(
          0,
          (acc, c) =>
              acc +
              (((c['_count'] as Map<String, dynamic>?)?['products'] as num?)
                      ?.toInt() ??
                  0),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTopHeader(
          title: 'Products & Catalog',
          subtitle:
              'Manage Fresh Menu dishes and Pantry Store packaged goods across App & Website.',
          actions: [
            ElevatedButton.icon(
              onPressed: () => _openNewProduct(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Product'),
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
        const SizedBox(height: 18),
        if (_error != null) ...[
          AdminErrorBanner(
            message: _error!,
            onRetry: _loadCategories,
          ),
          const SizedBox(height: 18),
        ],
        Expanded(
          child: _isLoading
              ? const AdminDashboardSkeleton()
              : SingleChildScrollView(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final twoCols = constraints.maxWidth >= 820;
                      final cardWidth = twoCols
                          ? (constraints.maxWidth - 20) / 2
                          : constraints.maxWidth;

                      return Wrap(
                        spacing: 20,
                        runSpacing: 20,
                        children: [
                          SizedBox(
                            width: cardWidth,
                            child: _DivisionShowcaseCard(
                              title: 'Fresh Menu',
                              badge: 'PREPARED FOOD',
                              description:
                                  'Manage freshly prepared food products sold through the SALADOVA Customer App and Website.',
                              includes: freshCats.isNotEmpty
                                  ? freshCats
                                      .map((c) => (c['name'] ?? '').toString())
                                      .where((n) => n.isNotEmpty)
                                      .toList()
                                  : const [
                                      'Salads',
                                      'Smoothies',
                                      'Wraps',
                                      'Healthy Bowls',
                                      'Fresh Meals',
                                    ],
                              categoryCount: freshCats.length,
                              productCount: sumProducts(freshCats),
                              icon: Icons.eco_outlined,
                              accentColor: const Color(0xFF7652C8),
                              softTintColor: const Color(0xFFF5F0FF),
                              badgeBgColor: const Color(0xFFD6F06A),
                              badgeTextColor: const Color(0xFF272139),
                              ctaColor: const Color(0xFF7652C8),
                              ctaLabel: 'Manage Fresh Menu',
                              onTap: () => context.go(
                                '/catalog/products?division=$kDivisionFreshMenu',
                              ),
                            ),
                          ),
                          SizedBox(
                            width: cardWidth,
                            child: _DivisionShowcaseCard(
                              title: 'Pantry Store',
                              badge: 'PACKAGED PANTRY',
                              description:
                                  'Manage packaged and pantry products sold through the SALADOVA online store.',
                              includes: pantryCats.isNotEmpty
                                  ? pantryCats
                                      .map((c) => (c['name'] ?? '').toString())
                                      .where((n) => n.isNotEmpty)
                                      .toList()
                                  : const [
                                      'Vinegars',
                                      'Oils',
                                      'Dressings',
                                      'Sauces',
                                    ],
                              categoryCount: pantryCats.length,
                              productCount: sumProducts(pantryCats),
                              icon: Icons.kitchen_outlined,
                              accentColor: const Color(0xFFFF866B),
                              softTintColor: const Color(0xFFFFF3F0),
                              badgeBgColor: const Color(0xFFFFF3F0),
                              badgeTextColor: const Color(0xFFC2410C),
                              ctaColor: const Color(0xFFFF866B),
                              ctaLabel: 'Manage Pantry Store',
                              onTap: () => context.go(
                                '/catalog/products?division=$kDivisionPantryStore',
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  // ===========================================================================
  // LEVEL 2: DEDICATED SECTION CATEGORIES (FRESH MENU OR PANTRY STORE)
  // ===========================================================================

  Widget _buildDivisionCategoriesView(String division) {
    final title = divisionDisplayTitle(division);
    final query = _catSearchCtrl.text.trim().toLowerCase();
    final sectionCats = _categories.where((c) {
      if (resolveDivisionFromCategory(c) != division) return false;
      if (_catActiveFilter != null && (c['isActive'] == true) != _catActiveFilter) {
        return false;
      }
      if (query.isNotEmpty) {
        final name = (c['name'] ?? '').toString().toLowerCase();
        final code = (c['code'] ?? '').toString().toLowerCase();
        if (!name.contains(query) && !code.contains(query)) return false;
      }
      return true;
    }).toList();

    final canReorder = query.isEmpty && _catActiveFilter == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTopHeader(
          title: '$title Categories',
          subtitle: division == kDivisionFreshMenu
              ? 'Freshly prepared food categories synchronized to App & Website.'
              : 'Packaged pantry categories synchronized to the online store.',
          breadcrumb: Row(
            children: [
              InkWell(
                onTap: () => context.go('/catalog/products'),
                child: Text(
                  'Products & Catalog',
                  style: AppTypography.bodySmall.copyWith(
                    color: AdminColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  size: 16, color: AdminColors.textMuted),
              Text(
                title,
                style: AppTypography.bodySmall.copyWith(
                  color: AdminColors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          actions: [
            OutlinedButton.icon(
              onPressed: () => context.go('/catalog/products'),
              icon: const Icon(Icons.arrow_back_rounded, size: 17),
              label: const Text('All Sections'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AdminColors.textPrimary,
                side: const BorderSide(color: AdminColors.cardBorder),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: () => _openNewProduct(division: division),
              icon: const Icon(Icons.add_box_outlined, size: 17),
              label: const Text('Add Product'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AdminColors.primary,
                side: BorderSide(
                    color: AdminColors.primary.withValues(alpha: 0.35)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton.icon(
              onPressed: () async {
                final saved = await showCatalogCategoryModal(
                  context: context,
                  session: widget.session,
                  defaultDivision: division,
                );
                if (saved) await _loadCategories();
              },
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Category'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AdminColors.primary,
                foregroundColor: AppColors.pureWhite,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (division == kDivisionFreshMenu) ...[
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment<bool>(
                    value: false,
                    icon: Icon(Icons.category_outlined, size: 17),
                    label: Text('Fresh Menu Categories'),
                  ),
                  ButtonSegment<bool>(
                    value: true,
                    icon: Icon(Icons.tune_rounded, size: 17),
                    label: Text('Category Management'),
                  ),
                ],
                selected: {_showCategoryManagement},
                onSelectionChanged: (s) {
                  setState(() => _showCategoryManagement = s.first);
                  _syncUrl();
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        if (division == kDivisionFreshMenu && _showCategoryManagement)
          Expanded(
            child: FreshMenuCategoryManagementPanel(
              session: widget.session,
              freshMenuCategories: sectionCats,
              onSaved: _loadCategories,
            ),
          )
        else ...[
        AdminSurfaceCard(
          padding: const EdgeInsets.all(14),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 280,
                child: TextField(
                  controller: _catSearchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Search $title categories...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    isDense: true,
                    suffixIcon: _catSearchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 16),
                            onPressed: () {
                              setState(() => _catSearchCtrl.clear());
                              _syncUrl();
                            },
                          )
                        : null,
                  ),
                  onChanged: (_) {
                    setState(() {});
                    _syncUrl();
                  },
                ),
              ),
              SizedBox(
                width: 170,
                child: DropdownButtonFormField<bool?>(
                  initialValue: _catActiveFilter,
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
                    setState(() => _catActiveFilter = v);
                    _syncUrl();
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (_error != null) ...[
          AdminErrorBanner(message: _error!, onRetry: _loadCategories),
          const SizedBox(height: 16),
        ],
        Expanded(
          child: _isLoading
              ? const AdminLoadingView(label: 'Loading categories...')
              : sectionCats.isEmpty
                  ? AdminEmptyState(
                      icon: Icons.category_outlined,
                      title: 'No $title categories found',
                      subtitle:
                          'Create your first category in $title to organize products for customers.',
                      action: ElevatedButton.icon(
                        onPressed: () async {
                          final saved = await showCatalogCategoryModal(
                            context: context,
                            session: widget.session,
                            defaultDivision: division,
                          );
                          if (saved) await _loadCategories();
                        },
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add Category'),
                      ),
                    )
                  : SingleChildScrollView(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final w = constraints.maxWidth;
                          final cols = w >= 1280
                              ? 5
                              : (w >= 980
                                  ? 4
                                  : (w >= 720 ? 3 : (w >= 480 ? 2 : 1)));
                          const spacing = 12.0;
                          final cardWidth =
                              (w - (spacing * (cols - 1))) / cols;
                          return Wrap(
                            spacing: spacing,
                            runSpacing: spacing,
                            children: List.generate(sectionCats.length, (i) {
                              final cat = sectionCats[i];
                              return SizedBox(
                                width: cardWidth,
                                child: CatalogCategoryGridCard(
                                  category: cat,
                                  index: i,
                                  totalCount: sectionCats.length,
                                  canReorder: canReorder,
                                  isMutating: _isMutating,
                                  onOpenProducts: () {
                                    context.go(
                                      '/catalog/products?division=$division&categoryId=${cat['id']}',
                                    );
                                  },
                                  onEdit: () async {
                                    final saved = await showCatalogCategoryModal(
                                      context: context,
                                      session: widget.session,
                                      existing: cat,
                                      defaultDivision: division,
                                    );
                                    if (saved) await _loadCategories();
                                  },
                                  onToggleStatus: () =>
                                      _toggleCategoryStatus(cat),
                                  onDelete: () async {
                                    final deleted =
                                        await confirmAndDeleteCategory(
                                      context: context,
                                      session: widget.session,
                                      category: cat,
                                    );
                                    if (deleted) await _loadCategories();
                                  },
                                  onMoveUp: () =>
                                      _moveCategory(sectionCats, i, -1),
                                  onMoveDown: () =>
                                      _moveCategory(sectionCats, i, 1),
                                ),
                              );
                            }),
                          );
                        },
                      ),
                    ),
        ),
        ],
      ],
    );
  }

  // ===========================================================================
  // LEVEL 3: CATEGORY PRODUCTS CARD GRID
  // ===========================================================================

  Widget _buildCategoryProductsView() {
    final cat = _selectedCategory!;
    final division = resolveDivisionFromCategory(cat);
    final divTitle = divisionDisplayTitle(division);
    final catName = (cat['name'] ?? 'Category').toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTopHeader(
          title: catName,
          subtitle:
              'Manage products, pricing, images, and visibility inside $catName.',
          breadcrumb: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              InkWell(
                onTap: () => context.go('/catalog/products'),
                child: Text(
                  'Products & Catalog',
                  style: AppTypography.bodySmall.copyWith(
                    color: AdminColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  size: 16, color: AdminColors.textMuted),
              InkWell(
                onTap: () => context.go('/catalog/products?division=$division'),
                child: Text(
                  divTitle,
                  style: AppTypography.bodySmall.copyWith(
                    color: AdminColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  size: 16, color: AdminColors.textMuted),
              Text(
                catName,
                style: AppTypography.bodySmall.copyWith(
                  color: AdminColors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          actions: [
            OutlinedButton.icon(
              onPressed: () => context.go('/catalog/products?division=$division'),
              icon: const Icon(Icons.arrow_back_rounded, size: 17),
              label: Text('Back to $divTitle'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AdminColors.textPrimary,
                side: const BorderSide(color: AdminColors.cardBorder),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(width: 10),
            IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _openNewProduct(category: cat),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add Product'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AdminColors.primary,
                      foregroundColor: AppColors.pureWhite,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      final catId = (cat['id'] ?? '').toString();
                      final encodedName = Uri.encodeComponent(catName);
                      final encodedDiv = Uri.encodeComponent(division);
                      context.go(
                        '/catalog/categories/$catId/addons?categoryName=$encodedName&division=$encodedDiv',
                      );
                    },
                    icon: const Icon(Icons.tune_rounded, size: 17),
                    label: const Text('Manage Ingredients & Toppings'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AdminColors.primary,
                      side: BorderSide(
                        color: AdminColors.primary.withValues(alpha: 0.45),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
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
              SizedBox(
                width: 240,
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Search name or SKU...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    isDense: true,
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 16),
                            onPressed: () {
                              _searchCtrl.clear();
                              _page = 1;
                              _syncUrl();
                              _loadCategoryProducts();
                            },
                          )
                        : null,
                  ),
                  onSubmitted: (_) {
                    _page = 1;
                    _syncUrl();
                    _loadCategoryProducts();
                  },
                ),
              ),
              SizedBox(
                width: 190,
                child: DropdownButtonFormField<String?>(
                  initialValue: _selectedProductType,
                  decoration: const InputDecoration(
                    labelText: 'Product Type',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All Types'),
                    ),
                    ...kProductTypes.map(
                      (t) => DropdownMenuItem<String?>(
                        value: t,
                        child: Text(productTypeLabel(t)),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _selectedProductType = v;
                      _page = 1;
                    });
                    _syncUrl();
                    _loadCategoryProducts();
                  },
                ),
              ),
              SizedBox(
                width: 150,
                child: DropdownButtonFormField<bool?>(
                  initialValue: _selectedIsActive,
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
                    setState(() {
                      _selectedIsActive = v;
                      _page = 1;
                    });
                    _syncUrl();
                    _loadCategoryProducts();
                  },
                ),
              ),
              SizedBox(
                width: 180,
                child: DropdownButtonFormField<String>(
                  initialValue: '$_sortBy:$_sortDir',
                  decoration: const InputDecoration(
                    labelText: 'Sort By',
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: 'createdAt:desc', child: Text('Newest First')),
                    DropdownMenuItem(value: 'name:asc', child: Text('Name A-Z')),
                    DropdownMenuItem(
                        value: 'basePrice:asc', child: Text('Price Low-High')),
                    DropdownMenuItem(
                        value: 'basePrice:desc', child: Text('Price High-Low')),
                    DropdownMenuItem(value: 'sku:asc', child: Text('SKU A-Z')),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    final parts = v.split(':');
                    setState(() {
                      _sortBy = parts[0];
                      _sortDir = parts[1];
                      _page = 1;
                    });
                    _loadCategoryProducts();
                  },
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  _page = 1;
                  _loadCategoryProducts();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AdminColors.primarySoft,
                  foregroundColor: AdminColors.primary,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                child: const Text('Apply'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (_error != null) ...[
          AdminErrorBanner(message: _error!, onRetry: _loadCategoryProducts),
          const SizedBox(height: 16),
        ],
        Expanded(
          child: _isLoading
              ? const AdminLoadingView(label: 'Loading products...')
              : _products.isEmpty
                  ? AdminEmptyState(
                      icon: Icons.lunch_dining_outlined,
                      title: 'No products in $catName',
                      subtitle:
                          'Add your first product in $catName to publish it to customers.',
                      action: ElevatedButton.icon(
                        onPressed: () => _openNewProduct(category: cat),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add Product'),
                      ),
                    )
                  : SingleChildScrollView(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final w = constraints.maxWidth;
                          final cols = w >= 1280
                              ? 5
                              : (w >= 980
                                  ? 4
                                  : (w >= 720 ? 3 : (w >= 480 ? 2 : 1)));
                          const spacing = 12.0;
                          final cardWidth =
                              (w - (spacing * (cols - 1))) / cols;
                          return Wrap(
                            spacing: spacing,
                            runSpacing: spacing,
                            children: _products.map((p) {
                              final pid = p['id']?.toString() ?? '';
                              final cardBusy = _isMutating ||
                                  _mutatingProductIds.contains(pid);
                              return SizedBox(
                                width: cardWidth,
                                child: _ProductGridCard(
                                  product: p,
                                  isMutating: cardBusy,
                                  onView: () =>
                                      context.go('/catalog/products/$pid'),
                                  onEdit: () => context.go(
                                    '/catalog/products/$pid/edit',
                                  ),
                                  onDuplicate: () => context.go(
                                    '/catalog/products/new?duplicateFrom=$pid',
                                  ),
                                  onToggleStatus: () =>
                                      _toggleProductStatus(p),
                                  onDelete: () async {
                                    final orderCount =
                                        (p['_count']?['orderItems'] as num?)
                                                ?.toInt() ??
                                            0;
                                    final changed =
                                        await confirmAndDeleteAdminProduct(
                                      context: context,
                                      session: widget.session,
                                      product: p,
                                    );
                                    if (changed && mounted) {
                                      setState(() {
                                        if (orderCount == 0) {
                                          _products.removeWhere((item) =>
                                              item['id']?.toString() == pid);
                                          _total = (_total > 0) ? _total - 1 : 0;
                                        } else {
                                          final idx = _products.indexWhere(
                                              (item) =>
                                                  item['id']?.toString() ==
                                                  pid);
                                          if (idx != -1) {
                                            _products[idx] = {
                                              ..._products[idx],
                                              'isActive': false,
                                            };
                                          }
                                        }
                                      });
                                    }
                                  },
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ),
        ),
        if (!_isLoading && _products.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Showing ${_products.length} of $_total products (Page $_page of $_totalPages)',
                style: AppTypography.bodySmall.copyWith(
                  color: AdminColors.textMuted,
                ),
              ),
              Row(
                children: [
                  OutlinedButton(
                    onPressed: _page > 1
                        ? () {
                            setState(() => _page--);
                            _loadCategoryProducts();
                          }
                        : null,
                    child: const Text('Previous'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _page < _totalPages
                        ? () {
                            setState(() => _page++);
                            _loadCategoryProducts();
                          }
                        : null,
                    child: const Text('Next'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildTopHeader({
    required String title,
    required String subtitle,
    Widget? breadcrumb,
    required List<Widget> actions,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 780;
        final left = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (breadcrumb != null) ...[
              breadcrumb,
              const SizedBox(height: 6),
            ],
            Text(
              title,
              style: AppTypography.heading1.copyWith(
                fontWeight: FontWeight.w700,
                color: AdminColors.textPrimary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: AppTypography.bodyBase.copyWith(
                color: AdminColors.textMuted,
              ),
            ),
          ],
        );

        final right = Wrap(
          spacing: 8,
          runSpacing: 8,
          children: actions,
        );

        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [left, const SizedBox(height: 12), right],
          );
        }
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: left),
            const SizedBox(width: 16),
            right,
          ],
        );
      },
    );
  }
}

class _DivisionShowcaseCard extends StatefulWidget {
  final String title;
  final String badge;
  final String description;
  final List<String> includes;
  final int categoryCount;
  final int productCount;
  final IconData icon;
  final Color accentColor;
  final Color softTintColor;
  final Color badgeBgColor;
  final Color badgeTextColor;
  final Color ctaColor;
  final String ctaLabel;
  final VoidCallback onTap;

  const _DivisionShowcaseCard({
    required this.title,
    required this.badge,
    required this.description,
    required this.includes,
    required this.categoryCount,
    required this.productCount,
    required this.icon,
    required this.accentColor,
    required this.softTintColor,
    required this.badgeBgColor,
    required this.badgeTextColor,
    required this.ctaColor,
    required this.ctaLabel,
    required this.onTap,
  });

  @override
  State<_DivisionShowcaseCard> createState() => _DivisionShowcaseCardState();
}

class _DivisionShowcaseCardState extends State<_DivisionShowcaseCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: AppColors.pureWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: _hovered
                ? widget.accentColor.withValues(alpha: 0.55)
                : const Color(0xFFEAE7F2),
          ),
          boxShadow: _hovered ? AdminShadows.elevated : AdminShadows.card,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 5,
                width: double.infinity,
                color: widget.accentColor,
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
                decoration: BoxDecoration(
                  color: widget.softTintColor.withValues(alpha: 0.6),
                  border: const Border(
                    bottom: BorderSide(color: Color(0xFFEAE7F2)),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: const Color(0xFFEAE7F2)),
                        boxShadow: AdminShadows.card,
                      ),
                      child: Icon(
                        widget.icon,
                        size: 28,
                        color: widget.accentColor,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: widget.badgeBgColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              widget.badge,
                              style: AppTypography.caption.copyWith(
                                color: widget.badgeTextColor,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.title,
                            style: AppTypography.heading1.copyWith(
                              color: const Color(0xFF272139),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                      color: widget.accentColor.withValues(alpha: 0.8),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.description,
                      style: AppTypography.bodyBase.copyWith(
                        color: AdminColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        AdminStatusBadge(
                          label:
                              '${widget.categoryCount} Categor${widget.categoryCount == 1 ? 'y' : 'ies'}',
                          tone: AdminBadgeTone.purple,
                          icon: Icons.category_outlined,
                        ),
                        const SizedBox(width: 10),
                        AdminStatusBadge(
                          label:
                              '${widget.productCount} Product${widget.productCount == 1 ? '' : 's'}',
                          tone: AdminBadgeTone.info,
                          icon: Icons.inventory_2_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'INCLUDES',
                      style: AppTypography.caption.copyWith(
                        color: AdminColors.textMuted,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: widget.includes.take(6).map((label) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AdminColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AdminColors.cardBorder),
                          ),
                          child: Text(
                            label,
                            style: AppTypography.bodySmall.copyWith(
                              color: AdminColors.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: widget.onTap,
                        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                        label: Text(widget.ctaLabel),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: widget.ctaColor,
                          foregroundColor: AppColors.pureWhite,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductGridCard extends StatefulWidget {
  final Map<String, dynamic> product;
  final bool isMutating;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onToggleStatus;
  final VoidCallback onDelete;

  const _ProductGridCard({
    required this.product,
    required this.isMutating,
    required this.onView,
    required this.onEdit,
    required this.onDuplicate,
    required this.onToggleStatus,
    required this.onDelete,
  });

  @override
  State<_ProductGridCard> createState() => _ProductGridCardState();
}

class _ProductGridCardState extends State<_ProductGridCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final isActive = p['isActive'] == true;
    final categoryName = (p['category']?['name'] ?? 'Uncategorized').toString();
    final tiers = (p['_count']?['pricingTiers'] as num?)?.toInt() ?? 0;
    final imageUrl = resolveCatalogImageUrl(p['imageUrl']?.toString());
    final categoryIcon = resolveCategoryIconData(
      (p['category'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
    );

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: AdminColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _hovered
                ? AdminColors.primary.withValues(alpha: 0.35)
                : AdminColors.cardBorder,
          ),
          boxShadow: _hovered ? AdminShadows.elevated : AdminShadows.card,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: widget.onView,
              child: Stack(
                children: [
                  SizedBox(
                    height: 164,
                    width: double.infinity,
                    child: imageUrl.isNotEmpty
                        ? Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                _ProductImagePlaceholder(icon: categoryIcon),
                          )
                        : _ProductImagePlaceholder(icon: categoryIcon),
                  ),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: CatalogStatusBadge(isActive: isActive),
                  ),
                  Positioned(
                    bottom: 10,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        (p['sku'] ?? '').toString(),
                        style: AppTypography.caption.copyWith(
                          color: AppColors.pureWhite,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (p['name'] ?? 'Unnamed').toString(),
                    style: AppTypography.heading3.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AdminColors.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      AdminStatusBadge(
                        label: categoryName,
                        tone: AdminBadgeTone.purple,
                        showDot: false,
                      ),
                      AdminStatusBadge(
                        label: productTypeLabel(p['productType']?.toString()),
                        tone: AdminBadgeTone.neutral,
                        showDot: false,
                      ),
                      if (tiers > 0)
                        AdminStatusBadge(
                          label: '$tiers Tier${tiers == 1 ? '' : 's'}',
                          tone: AdminBadgeTone.info,
                          showDot: false,
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        formatCatalogPrice(p['basePrice']),
                        style: AppTypography.heading2.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AdminColors.primary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '/ ${formatCatalogNumber(p['baseQuantity'])} ${p['unitOfMeasure'] ?? ''}',
                        style: AppTypography.bodySmall.copyWith(
                          color: AdminColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: AdminColors.divider),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: widget.onView,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AdminColors.textPrimary,
                            side: const BorderSide(color: AdminColors.cardBorder),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text('View'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: widget.onEdit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AdminColors.primary,
                            foregroundColor: AppColors.pureWhite,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text('Edit'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'Duplicate Product',
                        onPressed:
                            widget.isMutating ? null : widget.onDuplicate,
                        icon: const Icon(
                          Icons.copy_all_outlined,
                          size: 19,
                          color: Color(0xFF7652C8),
                        ),
                      ),
                      IconButton(
                        tooltip: isActive ? 'Hide / Deactivate' : 'Activate',
                        onPressed:
                            widget.isMutating ? null : widget.onToggleStatus,
                        icon: widget.isMutating
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Icon(
                                isActive
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 20,
                                color: isActive
                                    ? AdminColors.warningText
                                    : AdminColors.successText,
                              ),
                      ),
                      IconButton(
                        tooltip: 'Delete Product',
                        onPressed: widget.isMutating ? null : widget.onDelete,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: AdminColors.errorText,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductImagePlaceholder extends StatelessWidget {
  final IconData icon;

  const _ProductImagePlaceholder({
    this.icon = Icons.eco_outlined,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F0FF),
      child: Center(
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFEAE7F2)),
          ),
          child: Icon(
            icon,
            size: 26,
            color: const Color(0xFF7652C8),
          ),
        ),
      ),
    );
  }
}
