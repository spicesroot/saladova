import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../models/catalog_item.dart';
import 'hot_picks_product_card.dart';

/// Layout variants for [NaturalProductCard]:
/// - [listRow]: Used on the Natural Products category listing screens.
/// - [carousel]: Used on the Homepage Natural Products carousel.
enum NaturalProductCardLayout {
  listRow,
  carousel,
}

/// Dedicated, minimal product card exclusively for SALADOVA Natural Products
/// (Natural Vinegar, Natural Spices, Natural Sauce, Natural Oil, and other Natural Products).
///
/// Displays only: Product Image, Product Name, Short Description, Pack Size selection/quantity,
/// corresponding Price, and Add action.
/// Deliberately omits Fresh Food / Salad metadata (calories, macros, protein, ingredient breakdowns, customize).
class NaturalProductCard extends StatefulWidget {
  final CatalogProduct product;
  final NaturalProductCardLayout layout;
  final Function(CatalogProduct, int)? onAddToCart;
  final Function(CatalogProduct)? onOpenDetail;
  final double? width;
  final bool isSaved;
  final VoidCallback? onToggleSave;

  const NaturalProductCard({
    super.key,
    required this.product,
    this.layout = NaturalProductCardLayout.listRow,
    this.onAddToCart,
    this.onOpenDetail,
    this.width,
    this.isSaved = false,
    this.onToggleSave,
  });

  @override
  State<NaturalProductCard> createState() => _NaturalProductCardState();
}

class _NaturalProductCardState extends State<NaturalProductCard> {
  NaturalPackSizeOption? _selectedPackSize;

  @override
  void initState() {
    super.initState();
    _selectedPackSize = widget.product.defaultPackSizeOption;
  }

  @override
  void didUpdateWidget(NaturalProductCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.product.id != oldWidget.product.id ||
        widget.product.packSizes.length != oldWidget.product.packSizes.length) {
      _selectedPackSize = widget.product.defaultPackSizeOption;
    }
  }

  List<NaturalPackSizeOption> get _availablePackSizes =>
      widget.product.effectivePackSizes.where((s) => s.isAvailable).toList();

  double get _activePrice => _selectedPackSize?.price ?? widget.product.price;

  String get _activePackLabel =>
      _selectedPackSize?.label ?? widget.product.defaultPackSizeLabel;

  void _handleOpenDetail(BuildContext context) {
    final p = widget.product;
    final selected = _selectedPackSize;
    final productForDetail = selected == null
        ? p
        : p.copyWith(
            packSizes: p.effectivePackSizes
                .map(
                  (opt) => NaturalPackSizeOption(
                    id: opt.id,
                    label: opt.label,
                    quantityValue: opt.quantityValue,
                    unit: opt.unit,
                    normalizedAmount: opt.normalizedAmount,
                    price: opt.price,
                    isAvailable: opt.isAvailable,
                    isDefault: opt.id == selected.id,
                  ),
                )
                .toList(),
          );

    if (widget.onOpenDetail != null) {
      widget.onOpenDetail!(productForDetail);
    } else {
      HotPicksProductCard.showProductDetailSheet(
        context,
        productForDetail,
        widget.onAddToCart,
      );
    }
  }

  void _handleAdd() {
    final opt = _selectedPackSize;
    final productToAdd = opt != null
        ? widget.product.copyWith(
            id: '${widget.product.id}-${opt.id}',
            price: opt.price,
            portion: opt.label,
            totalWeightGrams: opt.normalizedAmount,
          )
        : widget.product;
    widget.onAddToCart?.call(productToAdd, 1);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.layout == NaturalProductCardLayout.carousel) {
      return _buildCarouselCard(context);
    }
    return _buildListRowCard(context);
  }

  // -------------------------------------------------------------
  // LISTING CARD: Clean two-column row for Natural Products pages
  // -------------------------------------------------------------
  Widget _buildListRowCard(BuildContext context) {
    final shortDesc = widget.product.effectiveShortDescription;
    final availableSizes = _availablePackSizes;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEBE7F2), width: 1.0),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF272139).withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _handleOpenDetail(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 154),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // LEFT: Product Name, Short Description, Select Pack Size, Price
                  Expanded(
                    flex: 55,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.product.name,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF272139),
                              height: 1.22,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (shortDesc.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              shortDesc,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w400,
                                color: Color(0xFF756F86),
                                height: 1.28,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          const SizedBox(height: 7),
                          if (availableSizes.length > 1)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 4),
                              child: Text(
                                'Select Pack Size',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF756F86),
                                ),
                              ),
                            ),
                          const SizedBox(height: 4),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: _buildPackSizeControl(availableSizes),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '₹${_activePrice.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF272139),
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // RIGHT: Clean Product Image + Add Button
                  Expanded(
                    flex: 45,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.only(
                            topRight: Radius.circular(16),
                            bottomRight: Radius.circular(16),
                          ),
                          child: SaladovaImage.asset(
                            widget.product.imagePath,
                            fit: BoxFit.cover,
                          ),
                        ),
                        if (widget.onToggleSave != null)
                          Positioned(
                            top: 8,
                            left: 8,
                            child: Material(
                              color: Colors.white.withValues(alpha: 0.92),
                              shape: const CircleBorder(),
                              child: InkWell(
                                onTap: widget.onToggleSave,
                                customBorder: const CircleBorder(),
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Icon(
                                    widget.isSaved
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    size: 16,
                                    color: widget.isSaved
                                        ? AppColors.coral
                                        : AppColors.darkCharcoal,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          right: 8,
                          bottom: 8,
                          child: _buildAddButton(minWidth: 54),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // CAROUSEL CARD: Clean vertical card for Homepage Natural Products
  // -------------------------------------------------------------
  Widget _buildCarouselCard(BuildContext context) {
    final shortDesc = widget.product.effectiveShortDescription;
    final availableSizes = _availablePackSizes;

    return Container(
      width: widget.width ?? 272,
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEBE7F2), width: 1.0),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF272139).withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _handleOpenDetail(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. PRODUCT IMAGE (Matches Hot Picks carousel height)
              SizedBox(
                height: 168,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    SaladovaImage.asset(
                      widget.product.imagePath,
                      fit: BoxFit.cover,
                    ),
                    if (widget.onToggleSave != null)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Material(
                          color: Colors.white.withValues(alpha: 0.92),
                          shape: const CircleBorder(),
                          child: InkWell(
                            onTap: widget.onToggleSave,
                            customBorder: const CircleBorder(),
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(
                                widget.isSaved
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                size: 16,
                                color: widget.isSaved
                                    ? AppColors.coral
                                    : AppColors.darkCharcoal,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // 2. MINIMAL PRODUCT DETAILS (Matches Hot Picks typography, padding & proportions)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.product.name,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF272139),
                        height: 1.22,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (shortDesc.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        shortDesc,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w400,
                          color: Color(0xFF756F86),
                          height: 1.28,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 10),
                    if (availableSizes.length > 1)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 4),
                        child: Text(
                          'Select Pack Size',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF756F86),
                          ),
                        ),
                      ),
                    const SizedBox(height: 2),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: _buildPackSizeControl(availableSizes),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '₹${_activePrice.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF272139),
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _buildAddButton(minWidth: 50),
                      ],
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

  Widget _buildPackSizeControl(List<NaturalPackSizeOption> availableSizes) {
    final activeLabel = _activePackLabel;
    if (availableSizes.length <= 1) {
      if (activeLabel.isEmpty) return const SizedBox.shrink();
      return _buildPackSizeBadge(activeLabel, showDropdownArrow: false);
    }

    return PopupMenuButton<NaturalPackSizeOption>(
      tooltip: 'Select Pack Size',
      onSelected: (option) {
        setState(() {
          _selectedPackSize = option;
        });
      },
      offset: const Offset(0, 32),
      elevation: 6,
      color: AppColors.pureWhite,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE2DFEC), width: 1.0),
      ),
      itemBuilder: (context) => [
        const PopupMenuItem<NaturalPackSizeOption>(
          enabled: false,
          height: 34,
          child: Text(
            'Select Pack Size',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF272139),
            ),
          ),
        ),
        const PopupMenuDivider(height: 1),
        ...availableSizes.map((option) {
          final isSelected = _selectedPackSize?.id == option.id;
          return PopupMenuItem<NaturalPackSizeOption>(
            value: option,
            height: 40,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSelected) ...[
                      const Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: Color(0xFF500073),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      option.label,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected
                            ? const Color(0xFF500073)
                            : const Color(0xFF272139),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                Text(
                  '₹${option.price.toStringAsFixed(0)}',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: isSelected
                        ? const Color(0xFF500073)
                        : const Color(0xFF6C667E),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
      child: _buildPackSizeBadge(activeLabel, showDropdownArrow: true),
    );
  }

  Widget _buildPackSizeBadge(String packSize, {required bool showDropdownArrow}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(
        color: showDropdownArrow ? const Color(0xFFF4EFFA) : const Color(0xFFF8F7FA),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: showDropdownArrow
              ? AppColors.selectedBorder
              : const Color(0xFFE5E0EE),
          width: showDropdownArrow ? 1.1 : 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.inventory_2_outlined,
            size: 12,
            color: Color(0xFF500073),
          ),
          const SizedBox(width: 4),
          Text(
            packSize,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF500073),
            ),
          ),
          if (showDropdownArrow) ...[
            const SizedBox(width: 2),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 14,
              color: Color(0xFF500073),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAddButton({double minWidth = 50}) {
    return ElevatedButton(
      onPressed: _handleAdd,
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFFF866B),
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        minimumSize: Size(minWidth, 30),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.add, size: 12, color: Colors.white),
          SizedBox(width: 2),
          Text(
            'Add',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
