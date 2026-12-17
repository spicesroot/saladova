import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../api/admin_api_client.dart';
import '../api/admin_api_exception.dart';
import 'admin_image_picker_stub.dart'
    if (dart.library.js_interop) 'admin_image_picker_web.dart';

class AdminImageUploadField extends StatefulWidget {
  final AdminApiClient apiClient;
  final TextEditingController controller;
  final String folder; // 'products' | 'categories' | 'byos' | 'website'
  final String label;
  final String recommendedDimensions;
  final ValueChanged<bool>? onUploadingChanged;
  final bool compact;

  const AdminImageUploadField({
    super.key,
    required this.apiClient,
    required this.controller,
    required this.folder,
    this.label = 'Image',
    this.recommendedDimensions = 'Recommended: compressed WebP (max 5 MB)',
    this.onUploadingChanged,
    this.compact = false,
  });

  @override
  State<AdminImageUploadField> createState() => _AdminImageUploadFieldState();
}

class _AdminImageUploadFieldState extends State<AdminImageUploadField> {
  PickedAdminImage? _pendingFile;
  bool _isUploading = false;
  String? _error;

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant AdminImageUploadField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  Future<void> _pickFile() async {
    setState(() => _error = null);
    try {
      final picked = await pickAdminImageFile();
      if (picked == null) return;
      if (picked.bytes.length > 5 * 1024 * 1024) {
        setState(() {
          _error = 'File exceeds 5 MB limit. Please use a compressed WebP/JPEG/PNG.';
        });
        return;
      }
      setState(() => _pendingFile = picked);
      await _uploadPending();
    } catch (e) {
      setState(() => _error = 'Failed to select image: $e');
    }
  }

  Future<void> _uploadPending() async {
    final file = _pendingFile;
    if (file == null) return;
    setState(() {
      _isUploading = true;
      _error = null;
    });
    widget.onUploadingChanged?.call(true);
    try {
      final currentUrl = widget.controller.text.trim();
      final res = await widget.apiClient.uploadAdminMedia(
        folder: widget.folder,
        bytes: file.bytes,
        filename: file.filename,
        replaceUrl: currentUrl.isNotEmpty ? currentUrl : null,
      );
      final newUrl = res['data']?['url']?.toString() ?? '';
      if (newUrl.isEmpty) {
        throw const AdminApiException('Upload succeeded but no URL was returned.');
      }
      if (!mounted) return;
      setState(() {
        widget.controller.text = newUrl;
        _pendingFile = null;
        _isUploading = false;
      });
      widget.onUploadingChanged?.call(false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Image uploaded to saladova-media.')),
      );
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isUploading = false;
      });
      widget.onUploadingChanged?.call(false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Upload failed: $e';
        _isUploading = false;
      });
      widget.onUploadingChanged?.call(false);
    }
  }

  Future<void> _removeImage() async {
    if (_pendingFile != null) {
      setState(() => _pendingFile = null);
      return;
    }
    final currentUrl = widget.controller.text.trim();
    if (currentUrl.isEmpty) return;

    if (currentUrl.contains('/saladova-media/')) {
      setState(() {
        _isUploading = true;
        _error = null;
      });
      try {
        await widget.apiClient.deleteAdminMedia(currentUrl);
      } on AdminApiException catch (e) {
        if (!mounted) return;
        setState(() {
          _error = e.message;
          _isUploading = false;
        });
        return;
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      widget.controller.clear();
      _isUploading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentUrl = widget.controller.text.trim();
    final hasPreview = _pendingFile != null || currentUrl.isNotEmpty;

    final isCompact = widget.compact;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isCompact ? 8 : AppSpacing.space3),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFC),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isCompact) ...[
            Row(
              children: [
                Text(
                  widget.label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkCharcoal,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.recommendedDimensions,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.space2),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: isCompact ? 58 : 88,
                height: isCompact ? 58 : 88,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: _pendingFile != null
                    ? Image.memory(_pendingFile!.bytes, fit: BoxFit.cover)
                    : (currentUrl.startsWith('http://') ||
                            currentUrl.startsWith('https://') ||
                            currentUrl.startsWith('assets/') ||
                            currentUrl.startsWith('/'))
                        ? Image.network(
                            currentUrl.startsWith('assets/')
                                ? '${const String.fromEnvironment('CUSTOMER_WEB_ORIGIN', defaultValue: '')}/assets/$currentUrl'
                                : currentUrl.startsWith('/')
                                    ? '${const String.fromEnvironment('API_ORIGIN', defaultValue: '')}$currentUrl'
                                    : currentUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.broken_image_outlined,
                              color: AppColors.textMuted,
                            ),
                          )
                        : const Icon(
                            Icons.image_outlined,
                            color: AppColors.textMuted,
                            size: 28,
                          ),
              ),
              const SizedBox(width: AppSpacing.space3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: widget.controller,
                      style: isCompact ? const TextStyle(fontSize: 12.5) : null,
                      decoration: InputDecoration(
                        labelText: 'Stored Image URL / Asset Path',
                        isDense: true,
                        contentPadding: isCompact
                            ? const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8)
                            : null,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    SizedBox(height: isCompact ? 6 : AppSpacing.space2),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _isUploading ? null : _pickFile,
                          style: isCompact
                              ? OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  minimumSize: const Size(0, 30),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  textStyle: const TextStyle(fontSize: 12),
                                )
                              : null,
                          icon: Icon(Icons.upload_file_outlined,
                              size: isCompact ? 14 : 16),
                          label: Text(
                            currentUrl.isNotEmpty
                                ? 'Select Replacement'
                                : 'Select Image',
                          ),
                        ),
                        if (_pendingFile != null)
                          FilledButton.icon(
                            onPressed: _isUploading ? null : _uploadPending,
                            style: isCompact
                                ? FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    minimumSize: const Size(0, 30),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    textStyle: const TextStyle(fontSize: 12),
                                  )
                                : null,
                            icon: Icon(Icons.cloud_upload_outlined,
                                size: isCompact ? 14 : 16),
                            label: Text(
                              _isUploading ? 'Uploading...' : 'Upload Now',
                            ),
                          ),
                        if (hasPreview)
                          TextButton.icon(
                            onPressed: _isUploading ? null : _removeImage,
                            style: isCompact
                                ? TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 6),
                                    minimumSize: const Size(0, 30),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    textStyle: const TextStyle(fontSize: 12),
                                  )
                                : null,
                            icon: Icon(Icons.delete_outline,
                                size: isCompact ? 14 : 16),
                            label: const Text('Remove'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_isUploading) ...[
            const SizedBox(height: AppSpacing.space2),
            const LinearProgressIndicator(),
          ],
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.space2),
            Text(
              _error!,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFFB91C1C),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
