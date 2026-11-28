import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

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
