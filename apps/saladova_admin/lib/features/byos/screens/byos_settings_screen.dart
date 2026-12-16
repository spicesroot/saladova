import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../../catalog/catalog_helpers.dart';

class ByosSettingsScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const ByosSettingsScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<ByosSettingsScreen> createState() => _ByosSettingsScreenState();
}

class _ByosSettingsScreenState extends State<ByosSettingsScreen> {
  final _basePriceCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ByosSettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  @override
  void dispose() {
    _basePriceCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await widget.session.apiClient.getAdminByosSettings();
      if (!mounted) return;
      setState(() {
        _basePriceCtrl.text = formatCatalogNumber(data['baseSaladPrice']);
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
        _error = 'Failed to load BYOS settings: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await widget.session.apiClient.updateAdminByosSettings(
        baseSaladPrice: double.parse(_basePriceCtrl.text.trim()),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Central BYOS base salad price updated for Web, Android, and iOS.',
          ),
        ),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Failed to save BYOS settings: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const AdminLoadingView(label: 'Loading BYOS pricing settings...');
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () => context.go('/catalog/byos'),
                icon: const Icon(Icons.arrow_back, size: 16),
                label: const Text('BYOS Overview'),
              ),
              const SizedBox(width: AppSpacing.space3),
              const Text(
                'BYOS Central Pricing & Rules',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkCharcoal,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          const CatalogInfoNotice(
            icon: Icons.sync_outlined,
            text:
                'Base Salad Price is stored centrally in PlatformSetting ("byos_base_price"). Both /byos/config, /byos/calculate, and /orders/create use this authoritative value across Website, Android, and iOS.',
          ),
          const SizedBox(height: AppSpacing.space4),
          if (_error != null) ...[
            AdminErrorBanner(message: _error!, onRetry: _load),
            const SizedBox(height: AppSpacing.space4),
          ],
          Container(
            width: 520,
            padding: const EdgeInsets.all(AppSpacing.space5),
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Base Bowl Price',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Previously mismatched (₹199 backend vs ₹249 client). Reconciled to ₹249 centrally.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: AppSpacing.space4),
                  TextFormField(
                    controller: _basePriceCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Base Salad Price (₹) *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final d = double.tryParse(v?.trim() ?? '');
                      return (d == null || d <= 0)
                          ? 'Enter a positive price'
                          : null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.space4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () =>
                            context.go('/catalog/ingredient-library'),
                        child: const Text('Ingredients & Toppings'),
                      ),
                      const SizedBox(width: AppSpacing.space2),
                      FilledButton(
                        onPressed: _isSaving ? null : _save,
                        child: Text(_isSaving ? 'Saving...' : 'Save Settings'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
