import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/design/admin_design_system.dart';
import '../../../core/widgets/admin_image_field.dart';
import '../../../core/widgets/admin_state_widgets.dart';

class _MainDisplayCardDraft {
  final String id;
  final String? categoryId;
  final String code;
  final String title;
  final String destination;
  final TextEditingController imageCtrl;
  bool isVisible;

  _MainDisplayCardDraft({
    required this.id,
    this.categoryId,
    required this.code,
    required this.title,
    required this.destination,
    required String imagePath,
    required this.isVisible,
  }) : imageCtrl = TextEditingController(text: imagePath);

  Map<String, dynamic> toPayload(int order) => {
        'id': id,
        if (categoryId != null && categoryId!.isNotEmpty)
          'categoryId': categoryId,
        'code': code,
        'title': title,
        'imagePath': imageCtrl.text.trim(),
        'destination': destination,
        'displayOrder': order,
        'isVisible': isVisible,
      };

  void dispose() {
    imageCtrl.dispose();
  }
}

class FreshMenuCategoryManagementPanel extends StatefulWidget {
  final AdminSessionController session;
  final List<Map<String, dynamic>> freshMenuCategories;
  final VoidCallback? onSaved;

  const FreshMenuCategoryManagementPanel({
    super.key,
    required this.session,
    required this.freshMenuCategories,
    this.onSaved,
  });

  @override
  State<FreshMenuCategoryManagementPanel> createState() =>
      _FreshMenuCategoryManagementPanelState();
}

class _FreshMenuCategoryManagementPanelState
    extends State<FreshMenuCategoryManagementPanel> {
  final _eyebrowCtrl = TextEditingController();
  final _headingCtrl = TextEditingController();
  final _prefixCtrl = TextEditingController();
  final _highlightCtrl = TextEditingController();
  final _suffixCtrl = TextEditingController();
  bool _sectionVisible = true;
  final List<_MainDisplayCardDraft> _cards = [];

  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(FreshMenuCategoryManagementPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.freshMenuCategories != widget.freshMenuCategories &&
        !_isLoading) {
      _reconcileCardsWithFreshMenu();
    }
  }

  @override
  void dispose() {
    _eyebrowCtrl.dispose();
    _headingCtrl.dispose();
    _prefixCtrl.dispose();
    _highlightCtrl.dispose();
    _suffixCtrl.dispose();
    for (final c in _cards) {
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
      final sections = await widget.session.apiClient.getWebsiteSections();
      final fav = (sections['favorites'] as Map<String, dynamic>?) ?? {};
      if (!mounted) return;
      _applyFavoritesJson(fav);
      setState(() => _isLoading = false);
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load category management settings: $e';
        _isLoading = false;
      });
    }
  }

  void _applyFavoritesJson(Map<String, dynamic> fav) {
    _eyebrowCtrl.text = (fav['eyebrow'] ?? 'CHOOSE YOUR').toString();
    _headingCtrl.text = (fav['heading'] ?? 'FAVORITES').toString();
    _prefixCtrl.text =
        (fav['sharedHeadlinePrefix'] ?? 'FRESH CHOICES. BETTER ').toString();
    _highlightCtrl.text =
        (fav['sharedHeadlineHighlight'] ?? 'EVERY DAY').toString();
    _suffixCtrl.text = (fav['sharedHeadlineSuffix'] ?? '.').toString();
    _sectionVisible = fav['isVisible'] != false;

    final rawCards = ((fav['categories'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    _buildMergedCards(rawCards);
  }

  void _reconcileCardsWithFreshMenu() {
    final currentAsRaw = List.generate(
      _cards.length,
      (i) => _cards[i].toPayload(i + 1),
    );
    setState(() {
      _buildMergedCards(currentAsRaw);
    });
  }

  String _destinationForCode(String code) {
    switch (code.trim().toUpperCase()) {
      case 'SALADS':
        return 'freshFoodSalads';
      case 'BEVERAGES':
        return 'freshFoodBeverages';
      case 'SANDWICHES':
        return 'freshFoodSandwiches';
      case 'BYOS':
      case 'BUILD_YOUR_OWN_SALAD':
        return 'buildYourOwnSalad';
      default:
        return 'freshFoodCategory';
    }
  }

  void _buildMergedCards(List<Map<String, dynamic>> rawCards) {
    for (final c in _cards) {
      c.dispose();
    }
    _cards.clear();

    final activeFreshCats = widget.freshMenuCategories
        .where((c) => c['isActive'] == true)
        .toList();
    final byId = <String, Map<String, dynamic>>{
      for (final c in activeFreshCats) c['id'].toString(): c,
    };
    final byCode = <String, Map<String, dynamic>>{
      for (final c in activeFreshCats)
        (c['code'] ?? '').toString().trim().toUpperCase(): c,
    };

    final seenIds = <String>{};
    var hasByos = false;

    for (final raw in rawCards) {
      final codeUpper = (raw['code'] ?? '').toString().trim().toUpperCase();
      final dest = (raw['destination'] ?? '').toString().trim();
      final isByos = codeUpper == 'BYOS' ||
          codeUpper == 'BUILD_YOUR_OWN_SALAD' ||
          dest == 'buildYourOwnSalad';

      if (isByos) {
        if (hasByos) continue;
        hasByos = true;
        _cards.add(
          _MainDisplayCardDraft(
            id: (raw['id'] ?? 'web-fav-byos').toString(),
            code: 'BYOS',
            title: (raw['title'] ?? 'Build Your Own Salad').toString(),
            destination: 'buildYourOwnSalad',
            imagePath: (raw['imagePath'] ?? 'assets/images/categories/byos.jpg')
                .toString(),
            isVisible: raw['isVisible'] != false,
          ),
        );
        continue;
      }

      final catId = (raw['categoryId'] ?? '').toString().trim();
      final liveCat = byId[catId] ?? byCode[codeUpper];
      if (liveCat == null) continue; // Deleted or inactive category

      final liveId = liveCat['id'].toString();
      if (!seenIds.add(liveId)) continue;

      final liveCode = (liveCat['code'] ?? '').toString().trim();
      final liveName = (liveCat['name'] ?? liveCode).toString().trim();
      final storedImg = (raw['imagePath'] ?? '').toString().trim();
      final liveImg = (liveCat['imageUrl'] ?? '').toString().trim();

      _cards.add(
        _MainDisplayCardDraft(
          id: (raw['id'] ?? 'web-fav-${liveCode.toLowerCase()}').toString(),
          categoryId: liveId,
          code: liveCode,
          title: liveName,
          destination: _destinationForCode(liveCode),
          imagePath: storedImg.isNotEmpty ? storedImg : liveImg,
          isVisible: raw['isVisible'] != false,
        ),
      );
    }

    // Automatically append any newly created active Fresh Menu categories
    for (final liveCat in activeFreshCats) {
      final liveId = liveCat['id'].toString();
      if (seenIds.contains(liveId)) continue;
      final liveCode = (liveCat['code'] ?? '').toString().trim();
      final liveName = (liveCat['name'] ?? liveCode).toString().trim();
      final liveImg = (liveCat['imageUrl'] ?? '').toString().trim();
      _cards.add(
        _MainDisplayCardDraft(
          id: 'web-fav-${liveCode.toLowerCase()}',
          categoryId: liveId,
          code: liveCode,
          title: liveName,
          destination: _destinationForCode(liveCode),
          imagePath: liveImg,
          isVisible: false,
        ),
      );
    }

    if (!hasByos) {
      _cards.add(
        _MainDisplayCardDraft(
          id: 'web-fav-byos',
          code: 'BYOS',
          title: 'Build Your Own Salad',
          destination: 'buildYourOwnSalad',
          imagePath: 'assets/images/categories/byos.jpg',
          isVisible: true,
        ),
      );
    }
  }

  Future<void> _save() async {
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      final payloadCards = <Map<String, dynamic>>[];
      for (var i = 0; i < _cards.length; i++) {
        payloadCards.add(_cards[i].toPayload(i + 1));
      }
      final updated = await widget.session.apiClient.updateWebsiteSections({
        'favorites': {
          'eyebrow': _eyebrowCtrl.text.trim(),
          'heading': _headingCtrl.text.trim(),
          'sharedHeadlinePrefix': _prefixCtrl.text,
          'sharedHeadlineHighlight': _highlightCtrl.text.trim(),
          'sharedHeadlineSuffix': _suffixCtrl.text.trim(),
          'isVisible': _sectionVisible,
          'displayOrder': 1,
          'categories': payloadCards,
        },
      });
      if (!mounted) return;
      final fav = (updated['favorites'] as Map<String, dynamic>?) ?? {};
      _applyFavoritesJson(fav);
      widget.onSaved?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Category Management published across Website, Android & iOS.',
          ),
          backgroundColor: AppColors.brandPurple,
        ),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Failed to save category management: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const AdminLoadingView(
        label: 'Loading Category Management settings...',
      );
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_error != null) ...[
            AdminErrorBanner(message: _error!, onRetry: _load),
            const SizedBox(height: 16),
          ],
          AdminSurfaceCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'A. Heading Configuration',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AdminColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Control the Choose Your Favorites section heading, subtitle statement, and visibility across Website, Android & iOS.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AdminColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: _isSaving ? null : _save,
                      icon: const Icon(Icons.publish_rounded, size: 17),
                      label: Text(_isSaving ? 'Publishing...' : 'Save & Publish'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Show Main Category Section (Choose Your Favorites)',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  value: _sectionVisible,
                  onChanged: (v) => setState(() => _sectionVisible = v),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _eyebrowCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Heading Part 1 (Eyebrow)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _headingCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Heading Part 2 (Title)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _prefixCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Subtitle / Statement Prefix',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _highlightCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Highlighted Word(s)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _suffixCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Suffix',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          AdminSurfaceCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'B. Main Category Display',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Select which active Fresh Menu categories appear, configure their display images, and reorder them. Inactive or deleted categories are automatically excluded.',
                  style: TextStyle(fontSize: 12.5, color: AdminColors.textMuted),
                ),
                const SizedBox(height: 14),
                ...List.generate(_cards.length, (i) {
                  final card = _cards[i];
                  final isByos = card.code == 'BYOS';
                  return Container(
                    key: ValueKey(card.id),
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AdminColors.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.lavenderLight,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '#${i + 1}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.brandPurple,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                isByos
                                    ? '${card.title} (BYOS Studio)'
                                    : '${card.title} (${card.code})',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AdminColors.textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              card.isVisible ? 'Visible' : 'Hidden',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: card.isVisible
                                    ? AdminColors.successText
                                    : AdminColors.textMuted,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Switch(
                              value: card.isVisible,
                              onChanged: (v) =>
                                  setState(() => card.isVisible = v),
                            ),
                            IconButton(
                              tooltip: 'Move Up',
                              onPressed: i > 0
                                  ? () => setState(() {
                                        final item = _cards.removeAt(i);
                                        _cards.insert(i - 1, item);
                                      })
                                  : null,
                              icon: const Icon(Icons.arrow_upward_rounded,
                                  size: 18),
                            ),
                            IconButton(
                              tooltip: 'Move Down',
                              onPressed: i < _cards.length - 1
                                  ? () => setState(() {
                                        final item = _cards.removeAt(i);
                                        _cards.insert(i + 1, item);
                                      })
                                  : null,
                              icon: const Icon(Icons.arrow_downward_rounded,
                                  size: 18),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        AdminImageUploadField(
                          apiClient: widget.session.apiClient,
                          controller: card.imageCtrl,
                          folder: 'categories',
                          label: 'Display Image',
                          compact: true,
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: _isSaving ? null : _save,
                    icon: const Icon(Icons.publish_rounded, size: 17),
                    label: Text(_isSaving ? 'Publishing...' : 'Save & Publish'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
