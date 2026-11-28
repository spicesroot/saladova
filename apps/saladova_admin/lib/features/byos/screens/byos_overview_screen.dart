import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../../catalog/catalog_helpers.dart';

class ByosOverviewScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const ByosOverviewScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<ByosOverviewScreen> createState() => _ByosOverviewScreenState();
}

class _ByosOverviewScreenState extends State<ByosOverviewScreen> {
  Map<String, dynamic>? _overview;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ByosOverviewScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await widget.session.apiClient.getAdminByosOverview();
      if (!mounted) return;
      setState(() {
        _overview = data;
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
        _error = 'Failed to load BYOS overview: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const AdminLoadingView(label: 'Loading BYOS configuration...');
    }
    if (_error != null) {
      return AdminErrorBanner(message: _error!, onRetry: _load);
    }
    final data = _overview ?? {};
    final basePrice = formatCatalogPrice(data['baseSaladPrice']);
    final cats = (data['categories'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.space3,
            runSpacing: AppSpacing.space3,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Build Your Own Salad (BYOS) Control Centre',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Single shared BYOS pricing, categories, ingredients, and selection rules synced to Android, iOS, and Customer Web.',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                  ),
                ],
              ),
              Wrap(
                spacing: AppSpacing.space2,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => context.go('/catalog/byos/categories'),
                    icon: const Icon(Icons.category_outlined, size: 16),
                    label: const Text('Categories'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.go('/catalog/byos/ingredients'),
                    icon: const Icon(Icons.eco_outlined, size: 16),
                    label: const Text('Ingredients'),
                  ),
                  FilledButton.icon(
                    onPressed: () => context.go('/catalog/byos/settings'),
                    icon: const Icon(Icons.settings_outlined, size: 16),
                    label: const Text('Pricing & Rules'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          Wrap(
            spacing: AppSpacing.space3,
            runSpacing: AppSpacing.space3,
            children: [
              _MetricCard('Base Salad Price', basePrice, 'Central PlatformSetting'),
              _MetricCard(
                'Active Categories',
                '${data['activeCategories'] ?? 0} / ${data['totalCategories'] ?? 0}',
                'Ordered builder steps',
              ),
              _MetricCard(
                'In-Stock Ingredients',
                '${data['inStockIngredients'] ?? 0} / ${data['activeIngredients'] ?? 0}',
                '${data['outOfStockIngredients'] ?? 0} unavailable',
              ),
              _MetricCard(
                'Inventory-Linked',
                '${data['linkedInventoryCount'] ?? 0}',
                'Synced with central stock',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space5),
          const Text(
            'Category Selection Rules Summary',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.darkCharcoal,
            ),
          ),
          const SizedBox(height: AppSpacing.space3),
          if (cats.isEmpty)
            const AdminEmptyState(
              icon: Icons.category_outlined,
              title: 'No BYOS categories configured',
              subtitle: 'Create BYOS categories to enable custom salad building.',
            )
          else
            ...cats.map((c) {
              final count = (c['_count']?['ingredients'] as num?)?.toInt() ?? 0;
              final mandatory = c['isMandatory'] == true;
              return Container(
                margin: const EdgeInsets.only(bottom: AppSpacing.space2),
                padding: const EdgeInsets.all(AppSpacing.space4),
                decoration: BoxDecoration(
                  color: AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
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
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '#${c['displayOrder']} ${c['name']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.darkCharcoal,
                                ),
                              ),
                              CatalogStatusBadge(isActive: c['isActive'] == true),
                              if (mandatory)
                                const Chip(
                                  label: Text('Mandatory', style: TextStyle(fontSize: 11)),
                                  visualDensity: VisualDensity.compact,
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Code: ${c['code']} · Min ${c['minSelections']} / Max ${c['maxSelections']} selections · $count ingredient(s)',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => context.go('/catalog/byos/ingredients'),
                      child: const Text('Manage Ingredients'),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final String sub;

  const _MetricCard(this.label, this.value, this.sub);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      padding: const EdgeInsets.all(AppSpacing.space4),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.darkCharcoal,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}
