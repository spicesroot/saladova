import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/catalog_item.dart';
import '../../services/customer_session_service.dart';
import '../../widgets/hot_picks_product_card.dart';
import '../../widgets/natural_product_card.dart';
import '../product_customization_sheet.dart';
import '../product_detail_sheet.dart';

/// Saved Products screen backed by `GET /customer/saved-products`.
/// Reuses existing shared product cards and detail/customization sheets cleanly.
class SavedProductsScreen extends StatefulWidget {
  final CustomerSessionManager sessionManager;
  final List<CatalogProduct> catalogProducts;
  final Set<String> initialSavedIds;
  final Function(CatalogProduct, int) onAddToCart;
  final Future<void> Function(CatalogProduct product, bool nextSaved)? onSavedChanged;
  final VoidCallback onExploreProducts;

  const SavedProductsScreen({
    super.key,
    required this.sessionManager,
    required this.catalogProducts,
    required this.initialSavedIds,
    required this.onAddToCart,
    this.onSavedChanged,
    required this.onExploreProducts,
  });

  @override
  State<SavedProductsScreen> createState() => _SavedProductsScreenState();
}

class _SavedProductsScreenState extends State<SavedProductsScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<CatalogProduct> _savedProducts = [];

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final rows = await widget.sessionManager.apiClient.getSavedProducts();
      final mapped = <CatalogProduct>[];

      for (final row in rows) {
        final rawProd = row['product'];
        if (rawProd is Map<String, dynamic>) {
          final parsed = CatalogProduct.fromApiJson(rawProd);
          mapped.add(parsed);
        }
      }

      if (!mounted) return;
      setState(() {
        _savedProducts = mapped;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _removeProduct(CatalogProduct product) async {
    try {
      if (widget.onSavedChanged != null) {
        await widget.onSavedChanged!(product, false);
      } else {
        await widget.sessionManager.apiClient.removeSavedProduct(product.id);
      }
      if (!mounted) return;
      setState(() {
        _savedProducts.removeWhere(
          (p) => p.id == product.id || p.name == product.name,
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${product.name} removed from Saved.'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not remove saved item: $e')),
      );
    }
  }

  void _openProduct(CatalogProduct product) {
    if (product.isCustomizable) {
      showProductCustomizationSheet(context, product, widget.onAddToCart);
    } else {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => ProductDetailSheet(
          product: product,
          onAddToCart: widget.onAddToCart,
          isSaved: true,
          onToggleSave: () => _removeProduct(product),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pureWhite,
      appBar: AppBar(
        backgroundColor: AppColors.pureWhite,
        surfaceTintColor: AppColors.pureWhite,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: IconButton(
            icon: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                size: 19,
                color: AppColors.darkCharcoal,
              ),
            ),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        title: const Text(
          'Saved Products',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.darkCharcoal,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: _buildBody(),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.brandPurple),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.cloud_off_rounded,
                  color: AppColors.error,
                  size: 28,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Could Not Load Saved Products',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkCharcoal,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 20),
              SaladovaPrimaryButton(
                label: 'Retry',
                icon: Icons.refresh_rounded,
                onPressed: _loadSaved,
              ),
            ],
          ),
        ),
      );
    }

    if (_savedProducts.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxWidth: 460),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF8FC),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE9E2F2)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.lavenderLight,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.selectedBorder, width: 1.5),
                  ),
                  child: const Icon(
                    Icons.favorite_border_rounded,
                    size: 32,
                    color: AppColors.brandPurple,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'No Saved Products Yet',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkCharcoal,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Tap the heart icon on any salad, wrap, smoothie, or natural product to save your favourites here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13.5,
                    height: 1.55,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 24),
                SaladovaPrimaryButton(
                  label: 'Explore Products',
                  icon: Icons.explore_outlined,
                  fullWidth: true,
                  onPressed: () {
                    Navigator.of(context).maybePop();
                    widget.onExploreProducts();
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadSaved,
      color: AppColors.brandPurple,
      child: ListView.separated(
        padding: const EdgeInsets.all(20),
        itemCount: _savedProducts.length,
        separatorBuilder: (_, __) => const SizedBox(height: 14),
        itemBuilder: (context, index) {
          final product = _savedProducts[index];
          return Stack(
            children: [
              product.isNaturalProduct
                  ? NaturalProductCard(
                      product: product,
                      layout: NaturalProductCardLayout.listRow,
                      onAddToCart: widget.onAddToCart,
                      onOpenDetail: _openProduct,
                    )
                  : HotPicksProductCard(
                      product: product,
                      layout: ProductCardLayout.listRow,
                      onAddToCart: widget.onAddToCart,
                      onOpenDetail: _openProduct,
                    ),
              Positioned(
                top: 10,
                left: 10,
                child: Material(
                  color: Colors.white.withValues(alpha: 0.94),
                  shape: const CircleBorder(),
                  elevation: 2,
                  child: InkWell(
                    onTap: () => _removeProduct(product),
                    customBorder: const CircleBorder(),
                    child: const Padding(
                      padding: EdgeInsets.all(7),
                      child: Icon(
                        Icons.favorite_rounded,
                        size: 18,
                        color: AppColors.coral,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
