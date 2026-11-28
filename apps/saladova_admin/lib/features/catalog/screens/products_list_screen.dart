import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../catalog_helpers.dart';

class ProductsListScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const ProductsListScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<ProductsListScreen> createState() => _ProductsListScreenState();
}

class _ProductsListScreenState extends State<ProductsListScreen> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _categories = [];
  String? _selectedCategoryId;
  String? _selectedProductType;
  bool? _selectedIsActive;
  String _sortBy = 'createdAt';
  String _sortDir = 'desc';
  int _page = 1;
  int _totalPages = 1;
  int _total = 0;
  bool _isLoading = true;
  bool _isMutating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void didUpdateWidget(ProductsListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _loadProducts();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    try {
      final cats = await widget.session.apiClient.getAdminCategories();
      if (mounted) {
        setState(() {
          _categories = cats.cast<Map<String, dynamic>>();
        });
      }
    } catch (_) {}
    await _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final res = await widget.session.apiClient.getAdminProducts(
        search: _searchCtrl.text,
        categoryId: _selectedCategoryId,
        productType: _selectedProductType,
        isActive: _selectedIsActive,
        sortBy: _sortBy,
        sortDir: _sortDir,
        page: _page,
        limit: 20,
      );
      if (!mounted) return;
      final items = (res['items'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
      setState(() {
        _products = items;
        _total = parseCatalogInt(res['total'], items.length);
        _page = parseCatalogInt(res['page'], 1);
        _totalPages = parseCatalogInt(res['totalPages'], 1);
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

  Future<void> _toggleStatus(Map<String, dynamic> product) async {
    final id = product['id']?.toString() ?? '';
    final nextActive = !(product['isActive'] == true);
    setState(() => _isMutating = true);
    try {
      await widget.session.apiClient.updateAdminProductStatus(id, nextActive);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${product['name']} ${nextActive ? 'activated' : 'archived/deactivated'}.',
          ),
        ),
      );
      await _loadProducts();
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
        Wrap(
          spacing: AppSpacing.space3,
          runSpacing: AppSpacing.space3,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Unified Product Catalogue',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkCharcoal,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$_total shared product${_total == 1 ? '' : 's'} synced across Android, iOS, and Website.',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            FilledButton.icon(
              onPressed: () => context.go('/catalog/products/new'),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New Product'),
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
                onSubmitted: (_) {
                  _page = 1;
                  _loadProducts();
                },
                decoration: InputDecoration(
                  hintText: 'Search name or SKU...',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _searchCtrl.clear();
                            _page = 1;
                            _loadProducts();
                          },
                        )
                      : null,
                  isDense: true,
                  border: const OutlineInputBorder(),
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
              onChanged: (val) {
                setState(() {
                  _selectedCategoryId = val;
                  _page = 1;
                });
                _loadProducts();
              },
            ),
            DropdownButton<String?>(
              value: _selectedProductType,
              hint: const Text('All Types'),
              items: [
                const DropdownMenuItem(value: null, child: Text('All Types')),
                ...kProductTypes.map(
                  (t) => DropdownMenuItem(
                    value: t,
                    child: Text(productTypeLabel(t)),
                  ),
                ),
              ],
              onChanged: (val) {
                setState(() {
                  _selectedProductType = val;
                  _page = 1;
                });
                _loadProducts();
              },
            ),
            DropdownButton<bool?>(
              value: _selectedIsActive,
              hint: const Text('All Statuses'),
              items: const [
                DropdownMenuItem(value: null, child: Text('All Statuses')),
                DropdownMenuItem(value: true, child: Text('Active Only')),
                DropdownMenuItem(value: false, child: Text('Inactive Only')),
              ],
              onChanged: (val) {
                setState(() {
                  _selectedIsActive = val;
                  _page = 1;
                });
                _loadProducts();
              },
            ),
            DropdownButton<String>(
              value: '$_sortBy:$_sortDir',
              items: const [
                DropdownMenuItem(value: 'createdAt:desc', child: Text('Newest First')),
                DropdownMenuItem(value: 'name:asc', child: Text('Name (A-Z)')),
                DropdownMenuItem(value: 'basePrice:asc', child: Text('Price (Low-High)')),
                DropdownMenuItem(value: 'basePrice:desc', child: Text('Price (High-Low)')),
                DropdownMenuItem(value: 'sku:asc', child: Text('SKU (A-Z)')),
              ],
              onChanged: (val) {
                if (val == null) return;
                final parts = val.split(':');
                setState(() {
                  _sortBy = parts[0];
                  _sortDir = parts[1];
                  _page = 1;
                });
                _loadProducts();
              },
            ),
            OutlinedButton.icon(
              onPressed: () {
                _page = 1;
                _loadProducts();
              },
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Search'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.space4),
        if (_error != null) ...[
          AdminErrorBanner(message: _error!, onRetry: _loadProducts),
          const SizedBox(height: AppSpacing.space4),
        ],
        Expanded(
          child: _isLoading
              ? const AdminLoadingView(label: 'Loading products...')
              : _products.isEmpty
                  ? const AdminEmptyState(
                      icon: Icons.lunch_dining_outlined,
                      title: 'No products match your filters',
                      subtitle: 'Try clearing search filters or create a new product.',
                    )
                  : ListView.separated(
                      itemCount: _products.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.space2),
                      itemBuilder: (context, index) {
                        final p = _products[index];
                        final id = p['id']?.toString() ?? '';
                        final isActive = p['isActive'] == true;
                        final catName =
                            p['category']?['name']?.toString() ?? 'Uncategorized';
                        final tiers =
                            (p['pricingTiers'] as List<dynamic>? ?? []).length;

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
                                      runSpacing: 4,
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
                                            p['sku']?.toString() ?? '',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontFamily: 'monospace',
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                        ),
                                        CatalogStatusBadge(isActive: isActive),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 14,
                                      runSpacing: 4,
                                      children: [
                                        Text(
                                          'Category: $catName',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                        Text(
                                          'Type: ${productTypeLabel(p['productType']?.toString())}',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                        Text(
                                          'Price: ${formatCatalogPrice(p['basePrice'])} / ${formatCatalogNumber(p['baseQuantity'])} ${p['unitOfMeasure'] ?? 'UNIT'}',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.darkCharcoal,
                                          ),
                                        ),
                                        Text(
                                          'Qty Tiers: $tiers',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.space3),
                              Wrap(
                                spacing: 8,
                                children: [
                                  OutlinedButton(
                                    onPressed: () =>
                                        context.go('/catalog/products/$id'),
                                    child: const Text('View'),
                                  ),
                                  OutlinedButton(
                                    onPressed: () => context
                                        .go('/catalog/products/$id/edit'),
                                    child: const Text('Edit'),
                                  ),
                                  OutlinedButton(
                                    onPressed: _isMutating
                                        ? null
                                        : () => _toggleStatus(p),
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
        if (_totalPages > 1) ...[
          const SizedBox(height: AppSpacing.space3),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                'Page $_page of $_totalPages',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(width: AppSpacing.space3),
              OutlinedButton(
                onPressed: (_page > 1 && !_isLoading)
                    ? () {
                        _page--;
                        _loadProducts();
                      }
                    : null,
                child: const Text('Previous'),
              ),
              const SizedBox(width: AppSpacing.space2),
              OutlinedButton(
                onPressed: (_page < _totalPages && !_isLoading)
                    ? () {
                        _page++;
                        _loadProducts();
                      }
                    : null,
                child: const Text('Next'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
