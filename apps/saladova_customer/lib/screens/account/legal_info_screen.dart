import 'package:flutter/material.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

/// Terms of Use & Legal Policies screen backed by `/api/v1/config/public-info`.
/// Displays only verified configured legal content; never fabricates terms.
class LegalInfoScreen extends StatefulWidget {
  final SaladovaApiClient apiClient;

  const LegalInfoScreen({
    super.key,
    required this.apiClient,
  });

  @override
  State<LegalInfoScreen> createState() => _LegalInfoScreenState();
}

class _LegalInfoScreenState extends State<LegalInfoScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  String? _termsOfUse;
  String? _privacyPolicy;
  String? _refundPolicy;

  @override
  void initState() {
    super.initState();
    _loadLegalInfo();
  }

  Future<void> _loadLegalInfo() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final data = await widget.apiClient.getPublicConfigInfo();
      final legal = (data['legal'] as Map<String, dynamic>?) ?? const {};
      if (!mounted) return;
      setState(() {
        _termsOfUse = _cleanNullable(legal['termsOfUse']);
        _privacyPolicy = _cleanNullable(legal['privacyPolicy']);
        _refundPolicy = _cleanNullable(legal['refundPolicy']);
        _isLoading = false;
      });
    } on SaladovaApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load legal policies right now.';
      });
    }
  }

  String? _cleanNullable(dynamic raw) {
    final s = raw?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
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
          'Terms of Use & Policies',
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
            constraints: const BoxConstraints(maxWidth: 760),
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
                width: 60,
                height: 60,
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
                'Could Not Load Legal Content',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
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
                onPressed: _loadLegalInfo,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadLegalInfo,
      color: AppColors.brandPurple,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _buildPolicyCard(
            title: 'Terms of Use',
            icon: Icons.gavel_rounded,
            content: _termsOfUse,
            missingMessage:
                'Terms of Use have not been published yet. Managed legal terms will appear here once configured in Admin CMS.',
          ),
          const SizedBox(height: 14),
          _buildPolicyCard(
            title: 'Privacy Policy',
            icon: Icons.privacy_tip_outlined,
            content: _privacyPolicy,
            missingMessage:
                'Privacy Policy has not been published yet. Managed privacy terms will appear here once configured in Admin CMS.',
          ),
          const SizedBox(height: 14),
          _buildPolicyCard(
            title: 'Refund Policy',
            icon: Icons.currency_rupee_rounded,
            content: _refundPolicy,
            missingMessage:
                'Refund Policy has not been published yet. Configured refund terms will appear here once updated in Admin CMS.',
          ),
        ],
      ),
    );
  }

  Widget _buildPolicyCard({
    required String title,
    required IconData icon,
    required String? content,
    required String missingMessage,
  }) {
    final hasContent = content != null && content.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.lavenderLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppColors.brandPurple, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkCharcoal,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: hasContent
                      ? const Color(0xFF0F8A43).withValues(alpha: 0.10)
                      : const Color(0xFFF3F0F8),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  hasContent ? 'PUBLISHED' : 'PENDING CMS',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: hasContent
                        ? const Color(0xFF0F8A43)
                        : AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.borderSubtle),
          const SizedBox(height: 12),
          Text(
            hasContent ? content : missingMessage,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13.5,
              height: 1.55,
              color: hasContent ? AppColors.darkCharcoal : AppColors.textMuted,
              fontStyle: hasContent ? FontStyle.normal : FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}
