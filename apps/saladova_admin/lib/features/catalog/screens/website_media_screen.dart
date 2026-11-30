import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_image_field.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../catalog_helpers.dart';

class _HeroSlideDraft {
  final String id;
  final String slotKey;
  final TextEditingController imageCtrl;
  final TextEditingController eyebrowCtrl;
  final TextEditingController headlineCtrl;
  final TextEditingController sublineCtrl;
  final TextEditingController ctaLabelCtrl;
  String imageAlignment;
  String actionType;
  bool isVisible;

  _HeroSlideDraft({
    required this.id,
    required this.slotKey,
    required String imagePath,
    required String eyebrow,
    required String headline,
    required String subline,
    required String ctaLabel,
    required this.imageAlignment,
    required this.actionType,
    required this.isVisible,
  })  : imageCtrl = TextEditingController(text: imagePath),
        eyebrowCtrl = TextEditingController(text: eyebrow),
        headlineCtrl = TextEditingController(text: headline),
        sublineCtrl = TextEditingController(text: subline),
        ctaLabelCtrl = TextEditingController(text: ctaLabel);

  factory _HeroSlideDraft.fromJson(Map<String, dynamic> json) {
    return _HeroSlideDraft(
      id: (json['id'] ?? '').toString(),
      slotKey: (json['slotKey'] ?? '').toString(),
      imagePath: (json['imagePath'] ?? '').toString(),
      eyebrow: (json['eyebrow'] ?? '').toString(),
      headline: (json['headline'] ?? '').toString(),
      subline: (json['subline'] ?? '').toString(),
      ctaLabel: (json['ctaLabel'] ?? 'Order Salads').toString(),
      imageAlignment: (json['imageAlignment'] ?? 'center').toString(),
      actionType: (json['actionType'] ?? 'orderSalads').toString(),
      isVisible: json['isVisible'] != false,
    );
  }

  Map<String, dynamic> toPayload(int order) => {
        'id': id,
        'slotKey': slotKey,
        'imagePath': imageCtrl.text.trim(),
        'imageAlignment': imageAlignment,
        'eyebrow': eyebrowCtrl.text.trim(),
        'headline': headlineCtrl.text.trim(),
        'subline': sublineCtrl.text.trim(),
        'ctaLabel': ctaLabelCtrl.text.trim().isEmpty
            ? 'Explore'
            : ctaLabelCtrl.text.trim(),
        'actionType': actionType,
        'displayOrder': order,
        'isVisible': isVisible,
      };

  void dispose() {
    imageCtrl.dispose();
    eyebrowCtrl.dispose();
    headlineCtrl.dispose();
    sublineCtrl.dispose();
    ctaLabelCtrl.dispose();
  }
}

class WebsiteMediaScreen extends StatefulWidget {
  final AdminSessionController session;
  final int refreshToken;

  const WebsiteMediaScreen({
    super.key,
    required this.session,
    this.refreshToken = 0,
  });

  @override
  State<WebsiteMediaScreen> createState() => _WebsiteMediaScreenState();
}

class _WebsiteMediaScreenState extends State<WebsiteMediaScreen> {
  static const List<Map<String, String>> _actionOptions = [
    {'value': 'orderSalads', 'label': 'Order Salads (/salads)'},
    {'value': 'orderBeverages', 'label': 'Order Beverages (/beverages)'},
    {
      'value': 'shopNaturalProducts',
      'label': 'Shop Natural Products (Pantry Section)',
    },
    {
      'value': 'buildYourOwnSalad',
      'label': 'Build Your Own Salad (/build-your-own-salad)',
    },
    {
      'value': 'exploreSubscriptions',
      'label': 'Explore Subscriptions (/subscriptions)',
    },
  ];

  final _heroCtrl = TextEditingController();
  final _subCtrl = TextEditingController();
  final _byosCtrl = TextEditingController();
  final _storyCtrl = TextEditingController();

  final List<_HeroSlideDraft> _desktopSlides = [];
  final List<_HeroSlideDraft> _mobileSlides = [];

  int _selectedChannel = 0; // 0 = Desktop Website, 1 = Mobile (Web, Android & iOS)
  Map<String, dynamic> _status = {};
  bool _isLoading = true;
  bool _isSavingHero = false;
  bool _isSavingLegacy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(WebsiteMediaScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  @override
  void dispose() {
    _heroCtrl.dispose();
    _subCtrl.dispose();
    _byosCtrl.dispose();
    _storyCtrl.dispose();
    for (final s in _desktopSlides) {
      s.dispose();
    }
    for (final s in _mobileSlides) {
      s.dispose();
    }
    super.dispose();
  }

  void _replaceSlides(List<_HeroSlideDraft> target, List<dynamic> raw) {
    for (final s in target) {
      s.dispose();
    }
    target
      ..clear()
      ..addAll(
        raw
            .whereType<Map<String, dynamic>>()
            .map(_HeroSlideDraft.fromJson),
      );
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.session.apiClient.getHeroBanners(),
        widget.session.apiClient.getWebsiteBanners(),
        widget.session.apiClient.getAdminMediaStatus(),
      ]);
      if (!mounted) return;
      final heroData = results[0];
      final banners = results[1];
      setState(() {
        _replaceSlides(
          _desktopSlides,
          (heroData['desktop'] as List<dynamic>?) ?? const [],
        );
        _replaceSlides(
          _mobileSlides,
          (heroData['mobile'] as List<dynamic>?) ?? const [],
        );
        _heroCtrl.text = banners['heroBannerUrl']?.toString() ?? '';
        _subCtrl.text = banners['subscriptionBannerUrl']?.toString() ?? '';
        _byosCtrl.text = banners['byosBannerUrl']?.toString() ?? '';
        _storyCtrl.text = banners['homepageStoryImageUrl']?.toString() ?? '';
        _status = results[2];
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
        _error = 'Failed to load website media: $e';
        _isLoading = false;
      });
    }
  }

  List<_HeroSlideDraft> get _activeSlides =>
      _selectedChannel == 0 ? _desktopSlides : _mobileSlides;

  void _addSlide() {
    final isDesktop = _selectedChannel == 0;
    final list = _activeSlides;
    final nextNum = list.length + 1;
    final prefix = isDesktop ? 'web' : 'mobile';
    final channelKey = isDesktop ? 'website' : 'mobile';
    setState(() {
      list.add(
        _HeroSlideDraft(
          id: '$prefix-banner-${DateTime.now().millisecondsSinceEpoch}',
          slotKey: '$channelKey.hero.banner_$nextNum',
          imagePath: isDesktop
              ? 'assets/images/website/banner1.jpg'
              : 'assets/images/hero/104189.jpg',
          eyebrow: 'FRESH SEASONAL FEATURE',
          headline: 'NEW SEASONAL\nHERO.',
          subline: 'Crafted fresh daily with organic greens and whole ingredients.',
          ctaLabel: 'Order Salads',
          imageAlignment: 'center',
          actionType: 'orderSalads',
          isVisible: true,
        ),
      );
    });
  }

  void _moveSlide(int index, int delta) {
    final list = _activeSlides;
    final next = index + delta;
    if (next < 0 || next >= list.length) return;
    setState(() {
      final item = list.removeAt(index);
      list.insert(next, item);
    });
  }

  void _deleteSlide(int index) {
    final list = _activeSlides;
    if (list.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('At least 1 Hero slide must remain active.'),
        ),
      );
      return;
    }
    setState(() {
      final removed = list.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _saveHeroBanners() async {
    for (final s in [..._desktopSlides, ..._mobileSlides]) {
      if (s.imageCtrl.text.trim().isEmpty || s.headlineCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Every slide requires an Image URL/path and Heading.'),
          ),
        );
        return;
      }
    }

    setState(() {
      _isSavingHero = true;
      _error = null;
    });
    try {
      final desktopPayload = <Map<String, dynamic>>[];
      for (var i = 0; i < _desktopSlides.length; i++) {
        desktopPayload.add(_desktopSlides[i].toPayload(i + 1));
      }
      final mobilePayload = <Map<String, dynamic>>[];
      for (var i = 0; i < _mobileSlides.length; i++) {
        mobilePayload.add(_mobileSlides[i].toPayload(i + 1));
      }

      final updated = await widget.session.apiClient.updateHeroBanners(
        desktop: desktopPayload,
        mobile: mobilePayload,
      );
      if (!mounted) return;
      setState(() {
        _replaceSlides(
          _desktopSlides,
          (updated['desktop'] as List<dynamic>?) ?? const [],
        );
        _replaceSlides(
          _mobileSlides,
          (updated['mobile'] as List<dynamic>?) ?? const [],
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Hero banners saved & published to Website, Android, and iOS.',
          ),
        ),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Failed to save hero banners: $e');
    } finally {
      if (mounted) setState(() => _isSavingHero = false);
    }
  }

  Future<void> _saveLegacyBanners() async {
    setState(() {
      _isSavingLegacy = true;
      _error = null;
    });
    try {
      await widget.session.apiClient.updateWebsiteBanners({
        'heroBannerUrl': _heroCtrl.text.trim(),
        'subscriptionBannerUrl': _subCtrl.text.trim(),
        'byosBannerUrl': _byosCtrl.text.trim(),
        'homepageStoryImageUrl': _storyCtrl.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Campaign & story media URLs saved.')),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Failed to save website banners: $e');
    } finally {
      if (mounted) setState(() => _isSavingLegacy = false);
    }
  }

  void _showSlidePreview(_HeroSlideDraft slide, bool isDesktop) {
    final img = slide.imageCtrl.text.trim();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isDesktop ? 'Desktop Hero Slide Preview' : 'Mobile Hero Slide Preview',
        ),
        content: SizedBox(
          width: isDesktop ? 620 : 360,
          height: isDesktop ? 320 : 220,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(color: AppColors.darkCharcoal),
                if (img.startsWith('http://') ||
                    img.startsWith('https://') ||
                    img.startsWith('assets/images/'))
                  Image.network(
                    img.startsWith('assets/images/')
                        ? '${widget.session.apiClient.baseUrl}/media/asset?path=${Uri.encodeComponent(img)}'
                        : img,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Colors.black.withValues(alpha: 0.65),
                        Colors.black.withValues(alpha: 0.25),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (slide.eyebrowCtrl.text.trim().isNotEmpty) ...[
                        Text(
                          slide.eyebrowCtrl.text.trim(),
                          style: const TextStyle(
                            color: Color(0xFFAFDB0D),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        slide.headlineCtrl.text.trim(),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isDesktop ? 28 : 22,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                      if (isDesktop &&
                          slide.sublineCtrl.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          slide.sublineCtrl.text.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 13,
                          ),
                        ),
                      ],
                      if (isDesktop) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.coral,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            slide.ctaLabelCtrl.text.trim().isEmpty
                                ? 'Explore'
                                : slide.ctaLabelCtrl.text.trim(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const AdminLoadingView(label: 'Loading website & hero media...');
    }

    final mode = _status['storageMode']?.toString() ?? 'unknown';
    final bucket = _status['bucket']?.toString() ?? 'saladova-media';
    final slides = _activeSlides;
    final isDesktopTab = _selectedChannel == 0;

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
                    'Hero Banners & Website Media',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Manage Desktop Website Hero Banners and Mobile Hero Banners (Mobile Web, Android & iOS) without altering customer layout.',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _addSlide,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add Slide'),
                  ),
                  FilledButton.icon(
                    onPressed: _isSavingHero ? null : _saveHeroBanners,
                    icon: const Icon(Icons.publish_rounded, size: 18),
                    label: Text(
                      _isSavingHero ? 'Publishing...' : 'Save & Publish Hero',
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space3),
          CatalogInfoNotice(
            icon: Icons.cloud_done_outlined,
            text:
                'Storage bucket: "$bucket" · Mode: $mode · Desktop Web uses Desktop slides; Mobile Web, Android & iOS use Mobile slides.',
          ),
          const SizedBox(height: AppSpacing.space4),
          if (_error != null) ...[
            AdminErrorBanner(message: _error!, onRetry: _load),
            const SizedBox(height: AppSpacing.space4),
          ],

          // Channel Switcher
          SegmentedButton<int>(
            segments: [
              ButtonSegment<int>(
                value: 0,
                icon: const Icon(Icons.desktop_windows_outlined, size: 18),
                label: Text('Desktop Hero (${_desktopSlides.length})'),
              ),
              ButtonSegment<int>(
                value: 1,
                icon: const Icon(Icons.smartphone_outlined, size: 18),
                label: Text('Mobile Hero (${_mobileSlides.length})'),
              ),
            ],
            selected: {_selectedChannel},
            onSelectionChanged: (sel) {
              setState(() => _selectedChannel = sel.first);
            },
          ),
          const SizedBox(height: AppSpacing.space4),

          // Slides List
          ...List.generate(slides.length, (index) {
            final slide = slides[index];
            return Container(
              key: ValueKey(slide.id),
              margin: const EdgeInsets.only(bottom: AppSpacing.space4),
              padding: const EdgeInsets.all(AppSpacing.space4),
              decoration: BoxDecoration(
                color: AppColors.pureWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: slide.isVisible
                      ? AppColors.borderSubtle
                      : AppColors.coral.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6F7F9),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Slide ${index + 1} · ${slide.slotKey}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            slide.isVisible ? 'Active' : 'Hidden',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: slide.isVisible
                                  ? Colors.green.shade700
                                  : AppColors.textMuted,
                            ),
                          ),
                          Switch(
                            value: slide.isVisible,
                            onChanged: (v) =>
                                setState(() => slide.isVisible = v),
                          ),
                        ],
                      ),
                      IconButton(
                        tooltip: 'Move Up',
                        onPressed: index > 0 ? () => _moveSlide(index, -1) : null,
                        icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                      ),
                      IconButton(
                        tooltip: 'Move Down',
                        onPressed: index < slides.length - 1
                            ? () => _moveSlide(index, 1)
                            : null,
                        icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                      ),
                      TextButton.icon(
                        onPressed: () => _showSlidePreview(slide, isDesktopTab),
                        icon: const Icon(Icons.visibility_outlined, size: 16),
                        label: const Text('Preview'),
                      ),
                      IconButton(
                        tooltip: 'Delete Slide',
                        onPressed: () => _deleteSlide(index),
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: AppColors.coral,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.space3),
                  AdminImageUploadField(
                    apiClient: widget.session.apiClient,
                    controller: slide.imageCtrl,
                    folder: 'website',
                    label: isDesktopTab
                        ? 'Desktop Slide Image (16:9 / 2000px wide)'
                        : 'Mobile Slide Image (16:9 / 1200px wide)',
                    recommendedDimensions:
                        'Upload replacement WebP/JPG to saladova-media/website/ or keep bundled asset path.',
                  ),
                  const SizedBox(height: AppSpacing.space3),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: slide.eyebrowCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Intro Text / Eyebrow Tag',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.space3),
                      Expanded(
                        child: TextFormField(
                          controller: slide.ctaLabelCtrl,
                          decoration: const InputDecoration(
                            labelText: 'CTA Button Text',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.space3),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: slide.headlineCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Heading (use Enter for line break)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.space3),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _actionOptions.any(
                                  (o) => o['value'] == slide.actionType)
                              ? slide.actionType
                              : 'orderSalads',
                          decoration: const InputDecoration(
                            labelText: 'CTA Destination / Action',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: _actionOptions
                              .map(
                                (o) => DropdownMenuItem<String>(
                                  value: o['value'],
                                  child: Text(o['label']!),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => slide.actionType = val);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.space3),
                  TextFormField(
                    controller: slide.sublineCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Description / Subline',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            );
          }),

          const SizedBox(height: AppSpacing.space4),
          ExpansionTile(
            title: const Text(
              'Additional Website Campaign & Story Images',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.darkCharcoal,
              ),
            ),
            subtitle: const Text(
              'Subscription, BYOS Studio, and Brand Story feature image URLs',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            childrenPadding: const EdgeInsets.all(AppSpacing.space3),
            children: [
              AdminImageUploadField(
                apiClient: widget.session.apiClient,
                controller: _heroCtrl,
                folder: 'website',
                label: 'Legacy Single Hero Banner URL',
                recommendedDimensions: 'Recommended: 1440×520 compressed WebP',
              ),
              const SizedBox(height: AppSpacing.space3),
              AdminImageUploadField(
                apiClient: widget.session.apiClient,
                controller: _subCtrl,
                folder: 'website',
                label: 'Subscription Campaign Banner',
                recommendedDimensions: 'Recommended: 1200×420 compressed WebP',
              ),
              const SizedBox(height: AppSpacing.space3),
              AdminImageUploadField(
                apiClient: widget.session.apiClient,
                controller: _byosCtrl,
                folder: 'website',
                label: 'BYOS Studio Campaign Banner',
                recommendedDimensions: 'Recommended: 1200×420 compressed WebP',
              ),
              const SizedBox(height: AppSpacing.space3),
              AdminImageUploadField(
                apiClient: widget.session.apiClient,
                controller: _storyCtrl,
                folder: 'website',
                label: 'Homepage Story / Brand Feature Image',
                recommendedDimensions: 'Recommended: 960×720 compressed WebP',
              ),
              const SizedBox(height: AppSpacing.space3),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: _isSavingLegacy ? null : _saveLegacyBanners,
                  child: Text(
                    _isSavingLegacy ? 'Saving...' : 'Save Campaign URLs',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
