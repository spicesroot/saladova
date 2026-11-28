import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_image_field.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../catalog_helpers.dart';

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
  final _heroCtrl = TextEditingController();
  final _subCtrl = TextEditingController();
  final _byosCtrl = TextEditingController();
  final _storyCtrl = TextEditingController();

  Map<String, dynamic> _status = {};
  bool _isLoading = true;
  bool _isSaving = false;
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
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.session.apiClient.getWebsiteBanners(),
        widget.session.apiClient.getAdminMediaStatus(),
      ]);
      if (!mounted) return;
      final banners = results[0];
      setState(() {
        _heroCtrl.text = banners['heroBannerUrl']?.toString() ?? '';
        _subCtrl.text = banners['subscriptionBannerUrl']?.toString() ?? '';
        _byosCtrl.text = banners['byosBannerUrl']?.toString() ?? '';
        _storyCtrl.text = banners['homepageStoryImageUrl']?.toString() ?? '';
        _status = results[1];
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

  Future<void> _save() async {
    setState(() {
      _isSaving = true;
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
        const SnackBar(content: Text('Website banner URLs saved.')),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Failed to save website banners: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const AdminLoadingView(label: 'Loading website media settings...');
    }

    final mode = _status['storageMode']?.toString() ?? 'unknown';
    final bucket = _status['bucket']?.toString() ?? 'saladova-media';

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Website Banners & Homepage Media',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkCharcoal,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Upload and manage Website hero, subscription, BYOS, and homepage images in saladova-media/website/.',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                  ),
                ],
              ),
              FilledButton(
                onPressed: _isSaving ? null : _save,
                child: Text(_isSaving ? 'Saving...' : 'Save Banner URLs'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space3),
          CatalogInfoNotice(
            icon: Icons.cloud_done_outlined,
            text:
                'Storage bucket: "$bucket" · Mode: $mode · Public read-only access for customer apps; Owner/Admin write & delete.',
          ),
          const SizedBox(height: AppSpacing.space4),
          if (_error != null) ...[
            AdminErrorBanner(message: _error!, onRetry: _load),
            const SizedBox(height: AppSpacing.space4),
          ],
          AdminImageUploadField(
            apiClient: widget.session.apiClient,
            controller: _heroCtrl,
            folder: 'website',
            label: 'Homepage Hero Banner',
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
        ],
      ),
    );
  }
}
