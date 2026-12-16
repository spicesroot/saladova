import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_image_field.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../catalog_helpers.dart';

class _FavoriteCardDraft {
  final String id;
  final TextEditingController codeCtrl;
  final TextEditingController titleCtrl;
  final TextEditingController imageCtrl;
  String destination;
  bool isVisible;

  _FavoriteCardDraft({
    required this.id,
    required String code,
    required String title,
    required String imagePath,
    required this.destination,
    required this.isVisible,
  })  : codeCtrl = TextEditingController(text: code),
        titleCtrl = TextEditingController(text: title),
        imageCtrl = TextEditingController(text: imagePath);

  factory _FavoriteCardDraft.fromJson(Map<String, dynamic> json) {
    return _FavoriteCardDraft(
      id: (json['id'] ?? '').toString(),
      code: (json['code'] ?? 'SALADS').toString(),
      title: (json['title'] ?? '').toString(),
      imagePath: (json['imagePath'] ?? '').toString(),
      destination: (json['destination'] ?? 'freshFoodSalads').toString(),
      isVisible: json['isVisible'] != false,
    );
  }

  Map<String, dynamic> toPayload(int order) => {
        'id': id,
        'code': codeCtrl.text.trim().toUpperCase(),
        'title': titleCtrl.text.trim(),
        'imagePath': imageCtrl.text.trim(),
        'destination': destination,
        'displayOrder': order,
        'isVisible': isVisible,
      };

  void dispose() {
    codeCtrl.dispose();
    titleCtrl.dispose();
    imageCtrl.dispose();
  }
}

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
  int _activeTab = 0; // 0: Choose Your Favorites, 1: Subscription Banner, 2: Hot Picks & Natural
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  // Choose Your Favorites (managed in Fresh Menu -> Category Management)
  final _favPart1Ctrl = TextEditingController(); // "CHOOSE YOUR"
  final _favPart2Ctrl = TextEditingController(); // "FAVORITES"
  final _favPrefixCtrl = TextEditingController();
  final _favHighlightCtrl = TextEditingController();
  final _favSuffixCtrl = TextEditingController();
  final List<_FavoriteCardDraft> _favCards = [];

  // Subscription Banner
  bool _subVisible = true;
  final _subEyebrowCtrl = TextEditingController();
  final _subHeadingPrefixCtrl = TextEditingController();
  final _subHeadingAccentCtrl = TextEditingController();
  final _subDescCtrl = TextEditingController();
  final _subCtaCtrl = TextEditingController();
  final _subRouteCtrl = TextEditingController();
  final _subImageCtrl = TextEditingController();
  double _subOverlay = 0.82;

  // Hot Picks
  bool _hotVisible = true;
  final _hotEyebrowCtrl = TextEditingController();
  final _hotHeadingCtrl = TextEditingController();
  final _hotSupportCtrl = TextEditingController();
  final Set<String> _hotProductIds = {};

  // Natural Products Showcase
  bool _natVisible = true;
  final _natEyebrowCtrl = TextEditingController();
  final _natHeadingCtrl = TextEditingController();
  final _natSupportCtrl = TextEditingController();
  final List<_NaturalCategoryDraft> _natCategories = [];
  final Set<String> _natProductIds = {};

  List<Map<String, dynamic>> _allProducts = [];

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
    _favPart1Ctrl.dispose();
    _favPart2Ctrl.dispose();
    _favPrefixCtrl.dispose();
    _favHighlightCtrl.dispose();
    _favSuffixCtrl.dispose();
    for (final c in _favCards) {
      c.dispose();
    }
    _subEyebrowCtrl.dispose();
    _subHeadingPrefixCtrl.dispose();
    _subHeadingAccentCtrl.dispose();
    _subDescCtrl.dispose();
    _subCtaCtrl.dispose();
    _subRouteCtrl.dispose();
    _subImageCtrl.dispose();
    _hotEyebrowCtrl.dispose();
    _hotHeadingCtrl.dispose();
    _hotSupportCtrl.dispose();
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
        widget.session.apiClient.getAdminProducts(limit: 100),
      ]);
      if (!mounted) return;
      final sections = results[0];
      final prodsRes = results[1];
      _allProducts = (prodsRes['items'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();

      final fav = (sections['favorites'] as Map<String, dynamic>?) ?? {};
      final sub = (sections['subscriptionBanner'] as Map<String, dynamic>?) ?? {};
      final hot = (sections['hotPicks'] as Map<String, dynamic>?) ?? {};
      final nat = (sections['naturalProducts'] as Map<String, dynamic>?) ?? {};

      setState(() {
        _favPart1Ctrl.text = (fav['eyebrow'] ?? 'CHOOSE YOUR').toString();
        _favPart2Ctrl.text = (fav['heading'] ?? 'FAVORITES').toString();
        _favPrefixCtrl.text =
            (fav['sharedHeadlinePrefix'] ?? 'FRESH CHOICES. BETTER ').toString();
        _favHighlightCtrl.text =
            (fav['sharedHeadlineHighlight'] ?? 'EVERY DAY').toString();
        _favSuffixCtrl.text = (fav['sharedHeadlineSuffix'] ?? '.').toString();
        for (final c in _favCards) {
          c.dispose();
        }
        _favCards
          ..clear()
          ..addAll(
            ((fav['categories'] as List<dynamic>?) ?? const [])
                .whereType<Map<String, dynamic>>()
                .map(_FavoriteCardDraft.fromJson),
          );

        _subVisible = sub['isVisible'] != false;
        _subEyebrowCtrl.text =
            (sub['eyebrow'] ?? 'PLANNED MEAL SUBSCRIPTIONS').toString();
        _subHeadingPrefixCtrl.text =
            (sub['headingPrefix'] ?? 'SUBSCRIBE TO A').toString();
        _subHeadingAccentCtrl.text =
            (sub['headingAccent'] ?? 'HEALTHIER LIFESTYLE').toString();
        _subDescCtrl.text = (sub['description'] ?? '').toString();
        _subCtaCtrl.text = (sub['ctaLabel'] ?? 'SUBSCRIBE NOW').toString();
        _subRouteCtrl.text = (sub['routeName'] ?? '/subscriptions').toString();
        _subImageCtrl.text = (sub['backgroundImagePath'] ?? '').toString();
        _subOverlay = ((sub['overlayStrength'] as num?)?.toDouble() ?? 0.82)
            .clamp(0.2, 0.92);

        _hotVisible = hot['isVisible'] != false;
        _hotEyebrowCtrl.text =
            (hot['eyebrow'] ?? 'POPULAR HEALTHY SALADS').toString();
        _hotHeadingCtrl.text = (hot['heading'] ?? 'HOT PICKS').toString();
        _hotSupportCtrl.text = (hot['supportingContent'] ?? '').toString();
        _hotProductIds
          ..clear()
          ..addAll(
            ((hot['selectedProductIds'] as List<dynamic>?) ?? const [])
                .map((e) => e.toString()),
          );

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
      final favCategories = <Map<String, dynamic>>[];
      for (var i = 0; i < _favCards.length; i++) {
        favCategories.add(_favCards[i].toPayload(i + 1));
      }
      final natCats = <Map<String, dynamic>>[];
      for (var i = 0; i < _natCategories.length; i++) {
        natCats.add(_natCategories[i].toPayload(i + 1));
      }

      await widget.session.apiClient.updateWebsiteSections({
        'subscriptionBanner': {
          'id': 'web-card-subscriptions',
          'slotKey': 'website.campaign.subscriptions',
          'eyebrow': _subEyebrowCtrl.text.trim(),
          'headingPrefix': _subHeadingPrefixCtrl.text.trim(),
          'headingAccent': _subHeadingAccentCtrl.text.trim(),
          'description': _subDescCtrl.text.trim(),
          'ctaLabel': _subCtaCtrl.text.trim(),
          'routeName': _subRouteCtrl.text.trim(),
          'backgroundImagePath': _subImageCtrl.text.trim(),
          'overlayStrength': _subOverlay,
          'isVisible': _subVisible,
          'displayOrder': 2,
        },
        'hotPicks': {
          'eyebrow': _hotEyebrowCtrl.text.trim(),
          'heading': _hotHeadingCtrl.text.trim(),
          'supportingContent': _hotSupportCtrl.text.trim(),
          'selectedProductIds': _hotProductIds.toList(),
          'isVisible': _hotVisible,
          'displayOrder': 4,
        },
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
                    'Manage Choose Your Favorites, Subscription Banner, Hot Picks, and Natural Products Showcase.',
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
          SegmentedButton<int>(
            segments: const [
              ButtonSegment<int>(
                value: 0,
                icon: Icon(Icons.favorite_outline, size: 18),
                label: Text('Choose Your Favorites'),
              ),
              ButtonSegment<int>(
                value: 1,
                icon: Icon(Icons.calendar_month_outlined, size: 18),
                label: Text('Subscription Banner'),
              ),
              ButtonSegment<int>(
                value: 2,
                icon: Icon(Icons.grid_view_outlined, size: 18),
                label: Text('Hot Picks & Natural Pantry'),
              ),
            ],
            selected: {_activeTab},
            onSelectionChanged: (sel) => setState(() => _activeTab = sel.first),
          ),
          const SizedBox(height: AppSpacing.space4),
          if (_activeTab == 0) _buildFavoritesTab(),
          if (_activeTab == 1) _buildSubscriptionTab(),
          if (_activeTab == 2) _buildHotPicksAndNaturalTab(),
        ],
      ),
    );
  }

  Widget _buildFavoritesTab() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CatalogInfoNotice(
            icon: Icons.tune_rounded,
            text:
                'Choose Your Favorites heading configuration and Main Category Display have been unified into Products → Fresh Menu → Category Management so Website, Android, and iOS share one single source of truth.',
          ),
          const SizedBox(height: AppSpacing.space4),
          FilledButton.icon(
            onPressed: () => context
                .go('/catalog/products?division=FRESH_FOOD&view=management'),
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: const Text('Open Fresh Menu → Category Management'),
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionTab() {
    return Container(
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
            title: const Text('Show Website Subscription Banner'),
            subtitle: const Text(
              'Independent from Hero Banners. Preserves Website-only full-width campaign banner layout.',
            ),
            value: _subVisible,
            onChanged: (v) => setState(() => _subVisible = v),
          ),
          const SizedBox(height: AppSpacing.space3),
          AdminImageUploadField(
            apiClient: widget.session.apiClient,
            controller: _subImageCtrl,
            folder: 'website',
            label: 'Subscription Banner Background Image',
          ),
          const SizedBox(height: AppSpacing.space3),
          TextFormField(
            controller: _subEyebrowCtrl,
            decoration: const InputDecoration(
              labelText: 'Eyebrow Label',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.space3),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _subHeadingPrefixCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Heading Part 1 (White)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.space3),
              Expanded(
                child: TextFormField(
                  controller: _subHeadingAccentCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Heading Part 2 (Lime Accent)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space3),
          TextFormField(
            controller: _subDescCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Description',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.space3),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _subCtaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'CTA Button Text',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.space3),
              Expanded(
                child: TextFormField(
                  controller: _subRouteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'CTA Route',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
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
                title: const Text('Hot Picks Showcase Section'),
                value: _hotVisible,
                onChanged: (v) => setState(() => _hotVisible = v),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _hotEyebrowCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Eyebrow',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.space3),
                  Expanded(
                    child: TextFormField(
                      controller: _hotHeadingCtrl,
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
                controller: _hotSupportCtrl,
                decoration: const InputDecoration(
                  labelText: 'Supporting Text',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.space3),
              const Text(
                'Featured Shared Products (leave empty to show all featured Salads)',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: AppSpacing.space2),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _allProducts.map((p) {
                  final id = p['id'].toString();
                  final selected = _hotProductIds.contains(id);
                  return FilterChip(
                    label: Text(p['name']?.toString() ?? ''),
                    selected: selected,
                    onSelected: (v) {
                      setState(() {
                        if (v) {
                          _hotProductIds.add(id);
                        } else {
                          _hotProductIds.remove(id);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.space4),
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
