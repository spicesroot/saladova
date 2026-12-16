import 'package:flutter/material.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../core/legal/legal_documents.dart';

/// Terms of Use & Legal Policies screen backed by `/api/v1/config/public-info`
/// with canonical fallback to [SaladovaLegalDocuments].
class LegalInfoScreen extends StatefulWidget {
  final SaladovaApiClient apiClient;
  final String initialSection;

  const LegalInfoScreen({
    super.key,
    required this.apiClient,
    this.initialSection = 'all',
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
        title: Text(
          widget.initialSection == 'privacy'
              ? SaladovaLegalDocuments.privacyPolicyTitle
              : widget.initialSection == 'terms'
                  ? SaladovaLegalDocuments.termsOfUseTitle
                  : 'Legal & Policies',
          style: const TextStyle(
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

    final showTerms =
        widget.initialSection == 'all' || widget.initialSection == 'terms';
    final showPrivacy =
        widget.initialSection == 'all' || widget.initialSection == 'privacy';

    return RefreshIndicator(
      onRefresh: _loadLegalInfo,
      color: AppColors.brandPurple,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (showPrivacy)
            _buildPolicyCard(
              title: SaladovaLegalDocuments.privacyPolicyTitle,
              icon: Icons.privacy_tip_outlined,
              content: _privacyPolicy,
              draftFallback: SaladovaLegalDocuments.privacyPolicy,
            ),
          if (showPrivacy && showTerms) const SizedBox(height: 14),
          if (showTerms)
            _buildPolicyCard(
              title: SaladovaLegalDocuments.termsOfUseTitle,
              icon: Icons.gavel_rounded,
              content: _termsOfUse,
              draftFallback: SaladovaLegalDocuments.termsOfUse,
            ),
          if (showTerms &&
              _refundPolicy != null &&
              _refundPolicy!.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildPolicyCard(
              title: 'Refund Policy',
              icon: Icons.currency_rupee_rounded,
              content: _refundPolicy,
              draftFallback: '',
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPolicyCard({
    required String title,
    required IconData icon,
    required String? content,
    required String draftFallback,
  }) {
    final hasCmsContent = content != null && content.isNotEmpty;
    final displayBody = hasCmsContent ? content : draftFallback;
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
                  color: hasCmsContent
                      ? const Color(0xFF0F8A43).withValues(alpha: 0.10)
                      : const Color(0xFFFFF4E5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  hasCmsContent ? 'PUBLISHED' : 'DRAFT',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: hasCmsContent
                        ? const Color(0xFF0F8A43)
                        : const Color(0xFF8A5A00),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.borderSubtle),
          const SizedBox(height: 12),
          SelectableText(
            displayBody,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13.5,
              height: 1.55,
              color: AppColors.darkCharcoal,
            ),
          ),
        ],
      ),
    );
  }
}
