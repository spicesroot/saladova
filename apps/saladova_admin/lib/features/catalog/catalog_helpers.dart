import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../core/api/admin_api_exception.dart';
import '../../core/auth/admin_session_controller.dart';

const List<String> kProductTypes = [
  'READY_SALAD',
  'HEALTHY_BOWL',
  'FRESH_MEAL',
  'BYOS_TEMPLATE',
  'SPICES_ROOTS_PRODUCT',
];

const List<String> kMeasurementTypes = [
  'FIXED_VARIANT',
  'CUSTOM_INCREMENT',
];

const String kCustomerWebOrigin =
    String.fromEnvironment('CUSTOMER_WEB_ORIGIN', defaultValue: '');
const String kApiOrigin =
    String.fromEnvironment('API_ORIGIN', defaultValue: '');

/// Resolves relative Flutter asset paths (stored in DB for Customer App/Web),
/// API-relative paths, and absolute URLs into browser-loadable URLs.
String resolveCatalogImageUrl(String? raw) {
  final trimmed = raw?.trim() ?? '';
  if (trimmed.isEmpty) return '';
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return trimmed;
  }
  if (trimmed.startsWith('assets/')) {
    return '$kCustomerWebOrigin/assets/$trimmed';
  }
  if (trimmed.startsWith('/')) {
    return '$kApiOrigin$trimmed';
  }
  return '$kCustomerWebOrigin/assets/$trimmed';
}

class CategoryIconOption {
  final String key;
  final String label;
  final IconData icon;

  const CategoryIconOption({
    required this.key,
    required this.label,
    required this.icon,
  });
}

const List<CategoryIconOption> kCategoryIconOptions = [
  CategoryIconOption(key: 'salad_bowl', label: 'Salad Bowl', icon: Icons.rice_bowl_outlined),
  CategoryIconOption(key: 'smoothie_glass', label: 'Smoothie / Juice', icon: Icons.blender_outlined),
  CategoryIconOption(key: 'smoothie_cup', label: 'Beverage / Drink', icon: Icons.local_drink_outlined),
  CategoryIconOption(key: 'sandwich_wrap', label: 'Sandwich / Wrap', icon: Icons.breakfast_dining_outlined),
  CategoryIconOption(key: 'healthy_bowl', label: 'Healthy Bowl', icon: Icons.ramen_dining_outlined),
  CategoryIconOption(key: 'fresh_meal', label: 'Fresh Meal', icon: Icons.restaurant_outlined),
  CategoryIconOption(key: 'vinegar_bottle', label: 'Vinegar / Bottle', icon: Icons.liquor_outlined),
  CategoryIconOption(key: 'spices_leaf', label: 'Spices / Herbs', icon: Icons.spa_outlined),
  CategoryIconOption(key: 'sauce_drop', label: 'Sauce / Dressing', icon: Icons.water_drop_outlined),
  CategoryIconOption(key: 'oil_droplet', label: 'Cold-Pressed Oil', icon: Icons.opacity_outlined),
  CategoryIconOption(key: 'pantry_jar', label: 'Pantry / Jar', icon: Icons.kitchen_outlined),
];

String resolveAutoCategoryIconKey(
  String name,
  String code,
  String division,
) {
  final combined = '${code.trim()} ${name.trim()}'.toUpperCase();
  if (combined.contains('SALAD')) return 'salad_bowl';
  if (combined.contains('SMOOTHIE') ||
      combined.contains('JUICE') ||
      combined.contains('SHAKE')) {
    return 'smoothie_glass';
  }
  if (combined.contains('BEVERAGE') || combined.contains('DRINK')) {
    return 'smoothie_cup';
  }
  if (combined.contains('SANDWICH') || combined.contains('WRAP')) {
    return 'sandwich_wrap';
  }
  if (combined.contains('BOWL')) return 'healthy_bowl';
  if (combined.contains('MEAL')) return 'fresh_meal';
  if (combined.contains('VINEGAR')) return 'vinegar_bottle';
  if (combined.contains('SPICE') ||
      combined.contains('HERB') ||
      combined.contains('ROOT')) {
    return 'spices_leaf';
  }
  if (combined.contains('SAUCE') || combined.contains('DRESSING')) {
    return 'sauce_drop';
  }
  if (combined.contains('OIL')) return 'oil_droplet';
  return division.trim().toUpperCase() == 'NATURAL_PRODUCTS'
      ? 'pantry_jar'
      : 'spices_leaf';
}

IconData resolveCategoryIconData(Map<String, dynamic> category) {
  final explicitKey = category['iconKey']?.toString().trim().toLowerCase() ?? '';
  if (explicitKey.isNotEmpty) {
    for (final opt in kCategoryIconOptions) {
      if (opt.key == explicitKey) return opt.icon;
    }
  }
  final code = (category['code'] ?? '').toString().trim().toUpperCase();
  final name = (category['name'] ?? '').toString().trim().toUpperCase();
  final combined = '$code $name';
  if (combined.contains('SALAD')) return Icons.rice_bowl_outlined;
  if (combined.contains('SMOOTHIE') || combined.contains('JUICE') || combined.contains('SHAKE')) {
    return Icons.blender_outlined;
  }
  if (combined.contains('BEVERAGE') || combined.contains('DRINK')) {
    return Icons.local_drink_outlined;
  }
  if (combined.contains('SANDWICH') || combined.contains('WRAP')) {
    return Icons.breakfast_dining_outlined;
  }
  if (combined.contains('BOWL')) return Icons.ramen_dining_outlined;
  if (combined.contains('MEAL')) return Icons.restaurant_outlined;
  if (combined.contains('VINEGAR')) return Icons.liquor_outlined;
  if (combined.contains('SPICE') || combined.contains('HERB') || combined.contains('ROOT')) {
    return Icons.spa_outlined;
  }
  if (combined.contains('SAUCE') || combined.contains('DRESSING')) {
    return Icons.water_drop_outlined;
  }
  if (combined.contains('OIL')) return Icons.opacity_outlined;
  final division = (category['division'] ?? '').toString().trim().toUpperCase();
  if (division == 'NATURAL_PRODUCTS') return Icons.kitchen_outlined;
  return Icons.eco_outlined;
}

/// Shows a confirmation modal for permanent product deletion, blocking if
/// historical order references exist and offering Hide/Deactivate instead.
/// Returns `true` if the product was deleted or deactivated (caller should refresh).
Future<bool> confirmAndDeleteAdminProduct({
  required BuildContext context,
  required AdminSessionController session,
  required Map<String, dynamic> product,
  VoidCallback? onDeactivatedInstead,
}) async {
  final id = product['id']?.toString() ?? '';
  final name = (product['name'] ?? 'this product').toString();
  final sku = (product['sku'] ?? '').toString();
  final orderCount = (product['_count']?['orderItems'] as num?)?.toInt() ?? 0;
  final hasHistory = orderCount > 0;

  if (hasHistory) {
    final hideInstead = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cannot Permanently Delete'),
        content: Text(
          '"$name"${sku.isNotEmpty ? ' ($sku)' : ''} is referenced by $orderCount customer/subscription order item(s).\n\n'
          'To protect historical orders, invoices, and subscription records, permanent deletion is blocked.\n\n'
          'Recommended: Hide / Deactivate this product to remove it from the Website and Customer Apps while keeping all order history intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          if (product['isActive'] == true)
            FilledButton.icon(
              onPressed: () => Navigator.of(ctx).pop(true),
              icon: const Icon(Icons.visibility_off_outlined, size: 18),
              label: const Text('Hide / Deactivate Instead'),
            ),
        ],
      ),
    );
    if (hideInstead == true && id.isNotEmpty) {
      try {
        await session.apiClient.updateAdminProductStatus(id, false);
        if (context.mounted) {
          SaladovaNotification.showSuccess(
            context,
            '"$name" hidden from customer listings.',
          );
        }
        onDeactivatedInstead?.call();
        return true;
      } on AdminApiException catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.message)),
          );
        }
      }
    }
    return false;
  }

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete Product Permanently?'),
      content: Text(
        'You are about to permanently delete "$name"${sku.isNotEmpty ? ' ($sku)' : ''}.\n\n'
        'This will permanently remove the product, its pricing tiers, recipe links, and customer bookmarks. '
        'This action cannot be undone.\n\n'
        'If you only want to remove it from customer storefronts temporarily, use Hide / Deactivate instead.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626),
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          icon: const Icon(Icons.delete_forever_outlined, size: 18),
          label: const Text('Delete Permanently'),
        ),
      ],
    ),
  );

  if (confirmed != true || id.isEmpty) return false;

  try {
    await session.apiClient.deleteAdminProduct(id);
    if (context.mounted) {
      SaladovaNotification.showSuccess(
        context,
        '"$name" permanently deleted.',
      );
    }
    return true;
  } on AdminApiException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
    return false;
  }
}

double parseCatalogDouble(dynamic val, [double fallback = 0]) {
  if (val == null) return fallback;
  if (val is num) return val.toDouble();
  return double.tryParse(val.toString()) ?? fallback;
}

int parseCatalogInt(dynamic val, [int fallback = 0]) {
  if (val == null) return fallback;
  if (val is int) return val;
  if (val is num) return val.toInt();
  return int.tryParse(val.toString()) ?? double.tryParse(val.toString())?.toInt() ?? fallback;
}

String formatCatalogPrice(dynamic val) {
  final d = parseCatalogDouble(val);
  if (d == d.roundToDouble()) {
    return '₹${d.toStringAsFixed(0)}';
  }
  return '₹${d.toStringAsFixed(2)}';
}

String formatCatalogNumber(dynamic val) {
  final d = parseCatalogDouble(val);
  if (d == d.roundToDouble()) {
    return d.toStringAsFixed(0);
  }
  return d.toStringAsFixed(2);
}

String productTypeLabel(String? raw) {
  return switch (raw) {
    'READY_SALAD' => 'Ready Salad',
    'HEALTHY_BOWL' => 'Healthy Bowl',
    'FRESH_MEAL' => 'Fresh Meal',
    'BYOS_TEMPLATE' => 'BYOS Template',
    'SPICES_ROOTS_PRODUCT' => 'Spices & Roots',
    _ => raw ?? 'Unknown',
  };
}

String measurementTypeLabel(String? raw) {
  return switch (raw) {
    'FIXED_VARIANT' => 'Fixed Unit',
    'CUSTOM_INCREMENT' => 'Custom Increment',
    _ => raw ?? 'Unknown',
  };
}

class CatalogStatusBadge extends StatelessWidget {
  final bool isActive;

  const CatalogStatusBadge({super.key, required this.isActive});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFFECFDF5) : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isActive ? const Color(0xFFA7F3D0) : const Color(0xFFD1D5DB),
        ),
      ),
      child: Text(
        isActive ? 'Active' : 'Inactive',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isActive ? const Color(0xFF047857) : const Color(0xFF4B5563),
        ),
      ),
    );
  }
}

class CatalogInfoNotice extends StatelessWidget {
  final IconData icon;
  final String text;

  const CatalogInfoNotice({
    super.key,
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.space3),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.textMuted),
          const SizedBox(width: AppSpacing.space2),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textMuted,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
