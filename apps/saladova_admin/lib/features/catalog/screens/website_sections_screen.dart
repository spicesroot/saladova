import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_image_field.dart';
import '../../../core/widgets/admin_state_widgets.dart';

class _NaturalCategoryDraft {
  final TextEditingController codeCtrl;
  final TextEditingController titleCtrl;
  final TextEditingController destTitleCtrl;
  final TextEditingController imageCtrl;
  bool isVisible;

  _NaturalCategoryDraft({
    required String code,
    required String title,
    required String destinationTitle,
    required String imagePath,
    required this.isVisible,
  })  : codeCtrl = TextEditingController(text: code),
        titleCtrl = TextEditingController(text: title),
        destTitleCtrl = TextEditingController(text: destinationTitle),
        imageCtrl = TextEditingController(text: imagePath);

  factory _NaturalCategoryDraft.fromJson(Map<String, dynamic> json) {
    return _NaturalCategoryDraft(
      code: (json['code'] ?? 'VINEGAR').toString(),
      title: (json['title'] ?? '').toString(),
      destinationTitle: (json['destinationTitle'] ?? '').toString(),
      imagePath: (json['imagePath'] ?? '').toString(),
      isVisible: json['isVisible'] != false,
    );
  }

  Map<String, dynamic> toPayload(int order) => {
        'code': codeCtrl.text.trim().toUpperCase(),
        'title': titleCtrl.text.trim(),
        'destinationTitle': destTitleCtrl.text.trim(),
        'imagePath': imageCtrl.text.trim(),
        'displayOrder': order,
        'isVisible': isVisible,
      };

  void dispose() {
    codeCtrl.dispose();
    titleCtrl.dispose();
    destTitleCtrl.dispose();
    imageCtrl.dispose();
  }
}

class WebsiteSectionsScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const WebsiteSectionsScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<WebsiteSectionsScreen> createState() => _WebsiteSectionsScreenState();
}

class _WebsiteSectionsScreenState extends State<WebsiteSectionsScreen> {
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  // Natural Products Showcase
  bool _natVisible = true;
  final _natEyebrowCtrl = TextEditingController();
  final _natHeadingCtrl = TextEditingController();
  final _natSupportCtrl = TextEditingController();
  final List<_NaturalCategoryDraft> _natCategories = [];
  final Set<String> _natProductIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(WebsiteSectionsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  @override
  void dispose() {
    _natEyebrowCtrl.dispose();
    _natHeadingCtrl.dispose();
    _natSupportCtrl.dispose();
    for (final c in _natCategories) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.session.apiClient.getWebsiteSections(),
      ]);
      if (!mounted) return;
      final sections = results[0];
      final nat = (sections['naturalProducts'] as Map<String, dynamic>?) ?? {};

      setState(() {
        _natVisible = nat['isVisible'] != false;
        _natEyebrowCtrl.text =
            (nat['eyebrow'] ?? 'PURE & ARTISANAL PANTRY').toString();
        _natHeadingCtrl.text =
            (nat['heading'] ?? 'POPULAR NATURAL PRODUCTS').toString();
        _natSupportCtrl.text = (nat['supportingContent'] ?? '').toString();
        for (final c in _natCategories) {
          c.dispose();
        }
        _natCategories
          ..clear()
          ..addAll(
            ((nat['categories'] as List<dynamic>?) ?? const [])
                .whereType<Map<String, dynamic>>()
                .map(_NaturalCategoryDraft.fromJson),
          );
        _natProductIds
          ..clear()
          ..addAll(
            ((nat['selectedProductIds'] as List<dynamic>?) ?? const [])
                .map((e) => e.toString()),
          );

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
        _error = 'Failed to load website sections: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _save() async {
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      final natCats = <Map<String, dynamic>>[];
      for (var i = 0; i < _natCategories.length; i++) {
        natCats.add(_natCategories[i].toPayload(i + 1));
      }

      await widget.session.apiClient.updateWebsiteSections({
        'naturalProducts': {
          'eyebrow': _natEyebrowCtrl.text.trim(),
          'heading': _natHeadingCtrl.text.trim(),
          'supportingContent': _natSupportCtrl.text.trim(),
          'categories': natCats,
          'selectedProductIds': _natProductIds.toList(),
          'isVisible': _natVisible,
          'displayOrder': 5,
        },
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Website sections saved & published.'),
        ),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Failed to save website sections: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const AdminLoadingView(label: 'Loading Main Category Sections...');
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Main Category Sections',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Manage Popular Natural Products Showcase section.',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                  ),
                ],
              ),
              FilledButton.icon(
                onPressed: _isSaving ? null : _save,
                icon: const Icon(Icons.publish_rounded, size: 18),
                label: Text(_isSaving ? 'Publishing...' : 'Save & Publish'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          if (_error != null) ...[
            AdminErrorBanner(message: _error!, onRetry: _load),
            const SizedBox(height: AppSpacing.space4),
          ],
          _buildHotPicksAndNaturalTab(),
        ],
      ),
    );
  }

  Widget _buildHotPicksAndNaturalTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.space4),
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Popular Natural Products Showcase Section'),
                value: _natVisible,
                onChanged: (v) => setState(() => _natVisible = v),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _natEyebrowCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Eyebrow',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.space3),
                  Expanded(
                    child: TextFormField(
                      controller: _natHeadingCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Heading',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.space3),
              TextFormField(
                controller: _natSupportCtrl,
                decoration: const InputDecoration(
                  labelText: 'Supporting Text',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.space3),
              const Text(
                'Natural Category Circles',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: AppSpacing.space2),
              ..._natCategories.map((c) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.space3),
                  child: Column(
                    children: [
                      AdminImageUploadField(
                        apiClient: widget.session.apiClient,
                        controller: c.imageCtrl,
                        folder: 'categories',
                        label: '${c.titleCtrl.text} (${c.codeCtrl.text})',
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: c.titleCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Title',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: c.destTitleCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Destination Page Heading',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }
}
