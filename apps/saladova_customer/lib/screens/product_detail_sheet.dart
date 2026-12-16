import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../models/catalog_item.dart';

class ProductDetailSheet extends StatefulWidget {
  final CatalogProduct product;
  final Function(CatalogProduct product, int quantity) onAddToCart;
  final bool isSaved;
  final VoidCallback? onToggleSave;

  const ProductDetailSheet({
    super.key,
    required this.product,
    required this.onAddToCart,
    this.isSaved = false,
    this.onToggleSave,
  });

  @override
  State<ProductDetailSheet> createState() => _ProductDetailSheetState();
}

class _ProductDetailSheetState extends State<ProductDetailSheet> {
  int _quantity = 1;
  final Set<String> _expandedSectionIds = {};
  NaturalPackSizeOption? _selectedPackSize;
  late bool _isSaved;

  @override
  void initState() {
    super.initState();
    _isSaved = widget.isSaved;
    if (widget.product.isNaturalProduct) {
      final sections = widget.product.effectiveNaturalSections;
      if (sections.isNotEmpty) {
        _expandedSectionIds.add(sections.first.id);
      }
      final packSizes = widget.product.effectivePackSizes;
      if (packSizes.isNotEmpty) {
        _selectedPackSize = widget.product.defaultPackSizeOption;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final activePrice = p.isNaturalProduct && _selectedPackSize != null
        ? _selectedPackSize!.price
        : p.price;
    final totalPrice = activePrice * _quantity;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.pureWhite, // STRICT PURE WHITE
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusXl)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      child: Column(
        children: [
          // Header / Handle
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space6, vertical: AppSpacing.space4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SaladovaNutritionBadge(text: p.tag),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.onToggleSave != null)
                      IconButton(
                        tooltip: _isSaved ? 'Remove from Saved' : 'Save Product',
                        icon: Icon(
                          _isSaved
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: _isSaved ? AppColors.coral : AppColors.darkCharcoal,
                        ),
                        onPressed: () {
                          setState(() => _isSaved = !_isSaved);
                          widget.onToggleSave!.call();
                        },
                      ),
                    IconButton(
                      icon: const Icon(Icons.close, color: AppColors.darkCharcoal),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(color: AppColors.borderSubtle, height: 1),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.space6),
              child: p.isNaturalProduct
                  ? _buildNaturalProductContent(p)
                  : _buildFreshFoodContent(p),
            ),
          ),

          // Bottom Action Bar
          Builder(
            builder: (context) {
              final viewBottom = MediaQuery.viewPaddingOf(context).bottom;
              final padBottom = MediaQuery.paddingOf(context).bottom;
              final bottomInset = viewBottom > padBottom ? viewBottom : padBottom;
              return Container(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.space6,
                  AppSpacing.space4,
                  AppSpacing.space6,
                  AppSpacing.space5 + bottomInset,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.pureWhite,
                  border: Border(top: BorderSide(color: AppColors.borderSubtle)),
                ),
                child: Row(
              children: [
                // Quantity Stepper
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.borderSubtle),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove, size: 18),
                        onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text('$_quantity', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add, size: 18),
                        onPressed: () => setState(() => _quantity++),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.space4),
                Expanded(
                  child: SaladovaPrimaryButton(
                    label: 'Add to Bag (₹${totalPrice.toStringAsFixed(0)})',
                    onPressed: () {
                      final productToAdd = p.isNaturalProduct && _selectedPackSize != null
                          ? p.copyWith(
                              id: '${p.id}-${_selectedPackSize!.id}',
                              price: _selectedPackSize!.price,
                              portion: _selectedPackSize!.label,
                              totalWeightGrams: _selectedPackSize!.normalizedAmount,
                            )
                          : p;
                      widget.onAddToCart(productToAdd, _quantity);
                      Navigator.pop(context);
                    },
                  ),
                ),
              ],
            ),
          );
            },
          ),
        ],
      ),
    );
  }

  /// Existing Fresh Food (Salad / Beverage / Sandwich) Product Details layout — preserved unchanged.
  Widget _buildFreshFoodContent(CatalogProduct p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // High-Res Image Container
        Center(
          child: Container(
            height: 260,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              border: Border.all(color: AppColors.borderSubtle),
              boxShadow: AppShadows.sm,
            ),
            clipBehavior: Clip.antiAlias,
            child: SaladovaImage.asset(
              p.imagePath,
              fit: BoxFit.cover,
            ),
          ),
        ),

        const SizedBox(height: AppSpacing.space4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, style: AppTypography.heading1),
                  const SizedBox(height: AppSpacing.space1),
                  Text(p.portion, style: AppTypography.bodySmall),
                ],
              ),
            ),
            Text(
              '₹${p.price.toStringAsFixed(0)}',
              style: AppTypography.display1.copyWith(color: AppColors.coral, fontSize: 26),
            ),
          ],
        ),

        const SizedBox(height: AppSpacing.space4),

        // Nutrition Pill Row
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space4, vertical: AppSpacing.space3),
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: AppColors.borderSubtle),
            boxShadow: AppShadows.sm,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NutrientPill(label: 'Calories', value: '${p.calories} kcal'),
              const _PillDivider(),
              _NutrientPill(label: 'Protein', value: '${p.protein}g'),
              const _PillDivider(),
              _NutrientPill(label: 'Carbs', value: '${p.carbs}g'),
              const _PillDivider(),
              _NutrientPill(label: 'Healthy Fats', value: '${p.fats}g'),
            ],
          ),
        ),

        const SizedBox(height: AppSpacing.space6),
        const Text('Chef Description', style: AppTypography.heading3),
        const SizedBox(height: AppSpacing.space2),
        Text(p.description, style: AppTypography.bodyBase),

        const SizedBox(height: AppSpacing.space6),
        const Text('Ingredients & Microgreens', style: AppTypography.heading3),
        const SizedBox(height: AppSpacing.space2),
        Wrap(
          spacing: AppSpacing.space2,
          runSpacing: AppSpacing.space2,
          children: p.ingredients.map((ing) => Chip(
            backgroundColor: AppColors.pureWhite,
            side: const BorderSide(color: AppColors.borderSubtle),
            label: Text(ing, style: const TextStyle(fontSize: 12, color: AppColors.darkCharcoal)),
          )).toList(),
        ),

        const SizedBox(height: AppSpacing.space4),
        const Text('Allergen & Lifestyle Labels', style: AppTypography.heading3),
        const SizedBox(height: AppSpacing.space2),
        Wrap(
          spacing: AppSpacing.space2,
          runSpacing: AppSpacing.space2,
          children: p.allergens.map((all) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.electricLime.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(color: AppColors.electricLime),
            ),
            child: Text(
              all,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.darkCharcoal),
            ),
          )).toList(),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // NATURAL PRODUCTS DIVISION EXPERIENCE (CMS-Ready, Section-Driven)
  // ---------------------------------------------------------------------------
  Widget _buildNaturalProductContent(CatalogProduct p) {
    final sections = p.effectiveNaturalSections;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // A. PRODUCT INFORMATION
        Container(
          height: 240,
          width: double.infinity,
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
          child: SaladovaImage.asset(
            p.imagePath,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(height: 14),

        // Brand pill + Pack size row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF4EFFA),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.selectedBorder, width: 0.8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.verified_outlined, size: 13, color: Color(0xFF500073)),
                  const SizedBox(width: 5),
                  Text(
                    p.effectiveBrand,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF500073),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F7FA),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE5E0EE), width: 0.8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.inventory_2_outlined, size: 13, color: Color(0xFF6C667E)),
                  const SizedBox(width: 5),
                  Text(
                    _selectedPackSize?.label ?? p.portion,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF272139),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Product Name + Price Row
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                p.name,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF272139),
                  height: 1.25,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '₹${(_selectedPackSize?.price ?? p.price).toStringAsFixed(0)}',
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: Color(0xFF500073),
                letterSpacing: -0.4,
              ),
            ),
          ],
        ),

        if (p.effectiveShortDescription.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            p.effectiveShortDescription,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12.5,
              fontWeight: FontWeight.w400,
              color: Color(0xFF5A5469),
              height: 1.48,
            ),
          ),
        ],

        if (p.effectivePackSizes.isNotEmpty) ...[
          const SizedBox(height: 16),
          _buildPackSizeSelector(p.effectivePackSizes),
        ],

        // B - F: DYNAMIC ORDERED ACCORDION SECTIONS (Minimal, Expandable/Collapsible)
        const SizedBox(height: 16),
        ...sections.map((section) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildNaturalSectionAccordion(section),
            )),
      ],
    );
  }

  Widget _buildPackSizeSelector(List<NaturalPackSizeOption> packSizes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Select Pack Size',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF272139),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: packSizes.map((option) {
            final isAvailable = option.isAvailable;
            final isSelected = isAvailable &&
                _selectedPackSize != null &&
                _selectedPackSize!.id == option.id;

            return GestureDetector(
              onTap: isAvailable
                  ? () {
                      setState(() {
                        _selectedPackSize = option;
                      });
                    }
                  : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                constraints: const BoxConstraints(minWidth: 108),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: !isAvailable
                      ? const Color(0xFFF6F5F8)
                      : (isSelected
                          ? const Color(0xFFF3EBFF)
                          : const Color(0xFFFAFAFC)),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: !isAvailable
                        ? const Color(0xFFE7E4EE)
                        : (isSelected
                            ? AppColors.brandPurple
                            : const Color(0xFFE2DFEC)),
                    width: isSelected ? 1.8 : 1.0,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isSelected) ...[
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 15,
                            color: AppColors.brandPurple,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Text(
                          option.label,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w600,
                            color: !isAvailable
                                ? const Color(0xFFA29CB2)
                                : (isSelected
                                    ? AppColors.brandPurple
                                    : const Color(0xFF272139)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAvailable ? '₹${option.price.toStringAsFixed(0)}' : 'Out of stock',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: !isAvailable
                            ? const Color(0xFFA29CB2)
                            : (isSelected
                                ? const Color(0xFF500073)
                                : const Color(0xFF6C667E)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildNaturalSectionAccordion(NaturalDetailSection section) {
    final isExpanded = _expandedSectionIds.contains(section.id);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: double.infinity,
      decoration: BoxDecoration(
        color: isExpanded ? const Color(0xFFFAF8FD) : AppColors.pureWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isExpanded ? AppColors.selectedBorder : const Color(0xFFECE7F4),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () {
              setState(() {
                if (isExpanded) {
                  _expandedSectionIds.remove(section.id);
                } else {
                  _expandedSectionIds.add(section.id);
                }
              });
            },
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Icon(
                    _resolveSectionIcon(section),
                    size: 18,
                    color: const Color(0xFF500073),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      section.heading,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF272139),
                      ),
                    ),
                  ),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: const Color(0xFF6C667E),
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            const Divider(height: 1, color: Color(0xFFECE7F4)),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (section.imageUrl != null && section.imageUrl!.trim().isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SaladovaImage(
                        path: section.imageUrl!,
                        height: 120,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  _buildSectionBody(section),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionBody(NaturalDetailSection section) {
    switch (section.type) {
      case NaturalSectionType.about:
      case NaturalSectionType.originSourcing:
      case NaturalSectionType.shelfLife:
      case NaturalSectionType.custom:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (section.bodyText != null && section.bodyText!.trim().isNotEmpty)
              Text(
                section.bodyText!,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF4A4458),
                  height: 1.55,
                ),
              ),
            if (section.items.isNotEmpty) ...[
              if (section.bodyText != null && section.bodyText!.trim().isNotEmpty)
                const SizedBox(height: 8),
              ...section.items.map(_buildBulletLine),
            ],
            if (section.keyValuePairs.isNotEmpty) ...[
              if (section.bodyText != null || section.items.isNotEmpty)
                const SizedBox(height: 8),
              ...section.keyValuePairs.entries.map((e) => _buildBulletLine('${e.key}: ${e.value}')),
            ],
          ],
        );

      case NaturalSectionType.ingredients:
      case NaturalSectionType.certifications:
      case NaturalSectionType.allergens:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: section.items.map(_buildBulletLine).toList(),
        );

      case NaturalSectionType.storageAndUses:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (section.storageInstructions.isNotEmpty) ...[
              _buildSubsectionHeading('Storage Instructions'),
              const SizedBox(height: 6),
              ...section.storageInstructions.map(_buildBulletLine),
            ],
            if (section.storageInstructions.isNotEmpty && section.usageInstructions.isNotEmpty)
              const SizedBox(height: 10),
            if (section.usageInstructions.isNotEmpty) ...[
              _buildSubsectionHeading('How to Use'),
              const SizedBox(height: 6),
              ...section.usageInstructions.map(_buildBulletLine),
            ],
          ],
        );

      case NaturalSectionType.benefits:
        final benefitTexts = section.benefits.isNotEmpty
            ? section.benefits.map((b) => b.text).toList()
            : section.items;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: benefitTexts.map(_buildBulletLine).toList(),
        );

      case NaturalSectionType.nutrition:
      case NaturalSectionType.specifications:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: section.keyValuePairs.entries
              .map((e) => _buildBulletLine('${e.key}: ${e.value}'))
              .toList(),
        );

      case NaturalSectionType.faqs:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: section.faqs.map((faq) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    faq.question,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF272139),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    faq.answer,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: Color(0xFF4A4458),
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );
    }
  }

  Widget _buildSubsectionHeading(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontFamily: 'Poppins',
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: Color(0xFF272139),
      ),
    );
  }

  Widget _buildBulletLine(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '•  ',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF4A4458),
              height: 1.45,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12.5,
                fontWeight: FontWeight.w400,
                color: Color(0xFF4A4458),
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _resolveSectionIcon(NaturalDetailSection section) {
    switch (section.iconName?.toLowerCase()) {
      case 'eco':
        return Icons.eco_outlined;
      case 'inventory':
      case 'storage':
        return Icons.inventory_2_outlined;
      case 'benefits':
        return Icons.auto_awesome_outlined;
      case 'nutrition':
        return Icons.monitor_heart_outlined;
      case 'specs':
        return Icons.tune_rounded;
      case 'origin':
        return Icons.public_rounded;
      case 'certifications':
        return Icons.workspace_premium_outlined;
      case 'shelf':
        return Icons.schedule_outlined;
      case 'allergens':
        return Icons.shield_outlined;
      case 'faqs':
        return Icons.help_outline_rounded;
      case 'info':
      default:
        switch (section.type) {
          case NaturalSectionType.ingredients:
            return Icons.eco_outlined;
          case NaturalSectionType.storageAndUses:
            return Icons.inventory_2_outlined;
          case NaturalSectionType.benefits:
            return Icons.auto_awesome_outlined;
          case NaturalSectionType.nutrition:
            return Icons.monitor_heart_outlined;
          case NaturalSectionType.specifications:
            return Icons.tune_rounded;
          case NaturalSectionType.originSourcing:
            return Icons.public_rounded;
          case NaturalSectionType.certifications:
            return Icons.workspace_premium_outlined;
          case NaturalSectionType.shelfLife:
            return Icons.schedule_outlined;
          case NaturalSectionType.allergens:
            return Icons.shield_outlined;
          case NaturalSectionType.faqs:
            return Icons.help_outline_rounded;
          case NaturalSectionType.about:
          case NaturalSectionType.custom:
            return Icons.info_outline_rounded;
        }
    }
  }
}

class _NutrientPill extends StatelessWidget {
  final String label;
  final String value;
  const _NutrientPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.darkCharcoal)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
      ],
    );
  }
}

class _PillDivider extends StatelessWidget {
  const _PillDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 24, color: AppColors.borderSubtle);
  }
}
