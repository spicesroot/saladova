import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/design/admin_design_system.dart';
import '../catalog_helpers.dart';

const String kDivisionFreshMenu = 'FRESH_FOOD';
const String kDivisionPantryStore = 'NATURAL_PRODUCTS';

String resolveDivisionFromCategory(Map<String, dynamic> cat) {
  final raw = cat['division']?.toString().trim().toUpperCase();
  if (raw == kDivisionFreshMenu || raw == kDivisionPantryStore) return raw!;
  final code = (cat['code'] ?? '').toString().trim().toUpperCase();
  const pantryCodes = {
    'VINEGAR',
    'SPICES',
    'SAUCE',
    'OIL',
    'DRESSINGS',
    'SPICES_ROOTS',
    'PANTRY',
    'PANTRY_STORE',
    'NATURAL_PRODUCTS',
  };
  return pantryCodes.contains(code) ? kDivisionPantryStore : kDivisionFreshMenu;
}

String divisionDisplayTitle(String division) =>
    division == kDivisionPantryStore ? 'Pantry Store' : 'Fresh Menu';

String defaultProductTypeForDivision(String division) =>
    division == kDivisionPantryStore ? 'SPICES_ROOTS_PRODUCT' : 'READY_SALAD';

Future<bool> showCatalogCategoryModal({
  required BuildContext context,
  required AdminSessionController session,
  Map<String, dynamic>? existing,
  required String defaultDivision,
}) async {
  final isEdit = existing != null;
  final codeCtrl = TextEditingController(
    text: existing?['code']?.toString() ?? '',
  );
  final nameCtrl = TextEditingController(
    text: existing?['name']?.toString() ?? '',
  );
  final descCtrl = TextEditingController(
    text: existing?['description']?.toString() ?? '',
  );
  final orderCtrl = TextEditingController(
    text: existing?['displayOrder']?.toString() ?? '',
  );
  bool isActive = existing?['isActive'] ?? true;
  String division = existing != null
      ? resolveDivisionFromCategory(existing)
      : defaultDivision;
  String iconKey = existing?['iconKey']?.toString() ?? '';
  bool saving = false;
  String? modalError;
  final formKey = GlobalKey<FormState>();

  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: !saving,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        backgroundColor: AdminColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          isEdit ? 'Edit Category' : 'Add Category',
          style: AppTypography.heading2.copyWith(fontWeight: FontWeight.w700),
        ),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: division,
                    decoration: const InputDecoration(
                      labelText: 'Catalog Section *',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: kDivisionFreshMenu,
                        child: Text('Fresh Menu (Prepared Food)'),
                      ),
                      DropdownMenuItem(
                        value: kDivisionPantryStore,
                        child: Text('Pantry Store (Packaged Pantry)'),
                      ),
                    ],
                    onChanged: saving
                        ? null
                        : (v) {
                            if (v != null) setDialogState(() => division = v);
                          },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Category Name *',
                      hintText: 'e.g. Signature Salads',
                    ),
                    onChanged: (_) => setDialogState(() {}),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Name is required'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: codeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Category Code *',
                      hintText: 'e.g. SALADS or VINEGAR',
                    ),
                    textCapitalization: TextCapitalization.characters,
                    onChanged: (_) => setDialogState(() {}),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Code is required'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      hintText: 'Brief customer-facing description',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: orderCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Display Order',
                      hintText: 'Optional integer (e.g. 1)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: division == kDivisionPantryStore
                              ? const Color(0xFFF1F7F4)
                              : const Color(0xFFF5F0FF),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: division == kDivisionPantryStore
                                ? const Color(0xFFDDECE3)
                                : const Color(0xFFE7E0F6),
                          ),
                        ),
                        child: Icon(
                          resolveCategoryIconData({
                            'name': nameCtrl.text,
                            'code': codeCtrl.text,
                            'iconKey': iconKey,
                            'division': division,
                          }),
                          size: 22,
                          color: division == kDivisionPantryStore
                              ? const Color(0xFF2D6A4F)
                              : AdminColors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: kCategoryIconOptions
                                  .any((o) => o.key == iconKey)
                              ? iconKey
                              : '',
                          decoration: const InputDecoration(
                            labelText: 'Category Icon',
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('Auto (Match Category Name)'),
                            ),
                            ...kCategoryIconOptions.map(
                              (opt) => DropdownMenuItem(
                                value: opt.key,
                                child: Row(
                                  children: [
                                    Icon(opt.icon,
                                        size: 18,
                                        color: const Color(0xFF7652C8)),
                                    const SizedBox(width: 8),
                                    Text(opt.label),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          onChanged: (val) =>
                              setDialogState(() => iconKey = val ?? ''),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active & Visible to Customers'),
                    value: isActive,
                    activeThumbColor: AdminColors.primary,
                    onChanged: (v) => setDialogState(() => isActive = v),
                  ),
                  if (modalError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      modalError!,
                      style: AppTypography.bodySmall.copyWith(
                        color: AdminColors.errorText,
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
            onPressed: saving ? null : () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: saving
                ? null
                : () async {
                    if (!(formKey.currentState?.validate() ?? false)) return;
                    final parsedOrder = orderCtrl.text.trim().isEmpty
                        ? null
                        : int.tryParse(orderCtrl.text.trim());
                    setDialogState(() {
                      saving = true;
                      modalError = null;
                    });
                    try {
                      final resolvedIconKey = iconKey.isEmpty
                          ? resolveAutoCategoryIconKey(
                              nameCtrl.text,
                              codeCtrl.text,
                              division,
                            )
                          : iconKey;
                      if (isEdit) {
                        await session.apiClient.updateAdminCategory(
                          existing['id'].toString(),
                          {
                            'code': codeCtrl.text.trim().toUpperCase(),
                            'name': nameCtrl.text.trim(),
                            'description': descCtrl.text.trim(),
                            if (parsedOrder != null) 'displayOrder': parsedOrder,
                            'isActive': isActive,
                            'division': division,
                            'iconKey': resolvedIconKey,
                          },
                        );
                      } else {
                        await session.apiClient.createAdminCategory(
                          code: codeCtrl.text.trim().toUpperCase(),
                          name: nameCtrl.text.trim(),
                          description: descCtrl.text.trim().isEmpty
                              ? null
                              : descCtrl.text.trim(),
                          displayOrder: parsedOrder,
                          isActive: isActive,
                          division: division,
                          iconKey: resolvedIconKey,
                        );
                      }
                      if (ctx.mounted) Navigator.of(ctx).pop(true);
                    } on AdminApiException catch (e) {
                      setDialogState(() {
                        saving = false;
                        modalError = e.message;
                      });
                    } catch (e) {
                      setDialogState(() {
                        saving = false;
                        modalError = 'Failed to save category: $e';
                      });
                    }
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: AdminColors.primary,
              foregroundColor: AppColors.pureWhite,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(saving ? 'Saving...' : (isEdit ? 'Save Changes' : 'Create Category')),
          ),
        ],
      ),
    ),
  );

  codeCtrl.dispose();
  nameCtrl.dispose();
  descCtrl.dispose();
  orderCtrl.dispose();

  return saved == true;
}

Future<bool> confirmAndDeleteCategory({
  required BuildContext context,
  required AdminSessionController session,
  required Map<String, dynamic> category,
}) async {
  final name = (category['name'] ?? 'Category').toString();
  final code = (category['code'] ?? '').toString().trim().toUpperCase();
  final count = ((category['_count'] as Map?)?['products'] as num?)?.toInt() ?? 0;

  if (code == 'SALADS') {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'The configured Salads category is protected and cannot be deleted.',
        ),
        backgroundColor: AdminColors.warningText,
      ),
    );
    return false;
  }

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AdminColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        count > 0 ? 'Delete Category & Dummy Products' : 'Delete Category',
      ),
      content: Text(
        count > 0
            ? 'Permanently delete "$name" ($code) and its $count associated dummy product(s)? This action cannot be undone.'
            : 'Permanently delete "$name" ($code)? This cannot be undone.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: ElevatedButton.styleFrom(
            backgroundColor: AdminColors.errorText,
            foregroundColor: AppColors.pureWhite,
          ),
          child: Text(
            count > 0 ? 'Delete Category & Products' : 'Delete',
          ),
        ),
      ],
    ),
  );

  if (confirmed != true) return false;
  try {
    await session.apiClient.deleteAdminCategory(
      category['id'].toString(),
      cascadeProducts: count > 0,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count > 0
                ? 'Category "$name" and its $count dummy product(s) deleted.'
                : 'Category "$name" deleted.',
          ),
          backgroundColor: AppColors.brandPurple,
        ),
      );
    }
    return true;
  } on AdminApiException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AdminColors.errorText),
      );
    }
    return false;
  }
}

class CatalogCategoryGridCard extends StatefulWidget {
  final Map<String, dynamic> category;
  final int index;
  final int totalCount;
  final bool canReorder;
  final bool isMutating;
  final VoidCallback? onOpenProducts;
  final VoidCallback onEdit;
  final VoidCallback onToggleStatus;
  final VoidCallback onDelete;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  const CatalogCategoryGridCard({
    super.key,
    required this.category,
    required this.index,
    required this.totalCount,
    required this.canReorder,
    required this.isMutating,
    this.onOpenProducts,
    required this.onEdit,
    required this.onToggleStatus,
    required this.onDelete,
    this.onMoveUp,
    this.onMoveDown,
  });

  @override
  State<CatalogCategoryGridCard> createState() =>
      _CatalogCategoryGridCardState();
}

class _CatalogCategoryGridCardState extends State<CatalogCategoryGridCard> {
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
      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 16, color: color ?? AdminColors.textMuted),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.category;
    final isActive = c['isActive'] == true;
    final productCount =
        ((c['_count'] as Map<String, dynamic>?)?['products'] as num?)?.toInt() ??
            0;
    final description = c['description']?.toString().trim() ?? '';
    final code = (c['code'] ?? '').toString().trim();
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
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(12),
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
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: widget.onOpenProducts,
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: iconBorder),
                    ),
                    child: Icon(categoryIcon, size: 20, color: iconColor),
                  ),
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
                  const SizedBox(width: 2),
                ],
                CatalogStatusBadge(isActive: isActive),
              ],
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: widget.onOpenProducts,
              child: Text(
                (c['name'] ?? 'Untitled').toString(),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF272139),
                  height: 1.2,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              description.isEmpty ? 'No description added yet.' : description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySmall.copyWith(
                fontSize: 12,
                color: AdminColors.textMuted,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                AdminStatusBadge(
                  label: '$productCount product${productCount == 1 ? '' : 's'}',
                  tone: AdminBadgeTone.purple,
                  icon: Icons.inventory_2_outlined,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    code,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AdminColors.textMuted,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: AdminColors.divider),
            const SizedBox(height: 8),
            Row(
              children: [
                if (widget.onOpenProducts != null)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: widget.onOpenProducts,
                      icon: const Icon(Icons.grid_view_rounded, size: 14),
                      label: const Text(
                        'Products',
                        style: TextStyle(fontSize: 12),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AdminColors.primary,
                        foregroundColor: AppColors.pureWhite,
                        elevation: 0,
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                if (widget.onOpenProducts != null) const SizedBox(width: 4),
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
                  color: isActive
                      ? AdminColors.warningText
                      : AdminColors.successText,
                ),
                _compactIconBtn(
                  tooltip: code.toUpperCase() == 'SALADS'
                      ? 'Salads category is protected'
                      : (productCount > 0
                          ? 'Delete Category & Dummy Products'
                          : 'Delete Category'),
                  icon: code.toUpperCase() == 'SALADS'
                      ? Icons.lock_outline_rounded
                      : Icons.delete_outline_rounded,
                  onPressed: (widget.isMutating ||
                          code.toUpperCase() == 'SALADS')
                      ? null
                      : widget.onDelete,
                  color: code.toUpperCase() == 'SALADS'
                      ? AdminColors.textMuted
                      : AdminColors.errorText,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
