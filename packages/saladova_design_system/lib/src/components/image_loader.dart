import 'package:flutter/material.dart';
import '../tokens/app_colors.dart';

/// A robust, brand-compliant image loader for SALADOVA.
/// Supports local assets, network URLs (Cloudflare R2 / CDN),
/// custom shimmer loading placeholder, smooth crossfade,
/// and graceful brand error fallback.
class SaladovaImage extends StatelessWidget {
  final String path;
  final double? width;
  final double? height;
  final BoxFit fit;
  final AlignmentGeometry alignment;
  final BorderRadius? borderRadius;
  final Widget? placeholder;
  final Widget? errorWidget;
  final bool isNetwork;

  /// Optional API origin (e.g. `https://saladova-api-saladovawork-3445.vercel.app`)
  /// used to resolve relative `/api/v1/media/public/...` paths.
  static String defaultApiOrigin =
      'https://saladova-api-saladovawork-3445.vercel.app';

  static void configureApiOriginFromBaseUrl(String apiBaseUrl) {
    final uri = Uri.tryParse(apiBaseUrl.trim());
    if (uri != null && uri.hasScheme && uri.host.isNotEmpty) {
      defaultApiOrigin =
          uri.hasPort ? '${uri.scheme}://${uri.host}:${uri.port}' : '${uri.scheme}://${uri.host}';
    }
  }

  static String resolvePath(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return trimmed;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('/')) {
      final origin = defaultApiOrigin.endsWith('/')
          ? defaultApiOrigin.substring(0, defaultApiOrigin.length - 1)
          : defaultApiOrigin;
      return '$origin$trimmed';
    }
    return trimmed;
  }

  const SaladovaImage({
    super.key,
    required this.path,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.borderRadius,
    this.placeholder,
    this.errorWidget,
    this.isNetwork = false,
  });

  /// Factory for local bundled assets
  const SaladovaImage.asset(
    String assetPath, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.borderRadius,
    this.placeholder,
    this.errorWidget,
  })  : path = assetPath,
        isNetwork = false;

  /// Factory for network images (Cloudflare R2 / CDN)
  const SaladovaImage.network(
    String imageUrl, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.borderRadius,
    this.placeholder,
    this.errorWidget,
  })  : path = imageUrl,
        isNetwork = true;

  @override
  Widget build(BuildContext context) {
    final resolvedPath = resolvePath(path);
    Widget imageWidget;

    if (isNetwork ||
        resolvedPath.startsWith('http://') ||
        resolvedPath.startsWith('https://')) {
      imageWidget = Image.network(
        resolvedPath,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) {
            return child;
          }
          return placeholder ?? _defaultPlaceholder();
        },
        errorBuilder: (context, error, stackTrace) {
          return errorWidget ?? _defaultErrorWidget();
        },
      );
    } else {
      imageWidget = Image.asset(
        resolvedPath,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) {
            return child;
          }
          return placeholder ?? _defaultPlaceholder();
        },
        errorBuilder: (context, error, stackTrace) {
          return errorWidget ?? _defaultErrorWidget();
        },
      );
    }

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: imageWidget,
      );
    }

    return imageWidget;
  }

  Widget _defaultPlaceholder() {
    return Container(
      width: width,
      height: height,
      color: const Color(0xFFFBFBFE),
      child: Center(
        child: Icon(
          Icons.restaurant_menu_rounded,
          color: AppColors.digitalLavender.withValues(alpha: 0.35),
          size: 22,
        ),
      ),
    );
  }

  Widget _defaultErrorWidget() {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: borderRadius,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.restaurant_menu_rounded,
            color: AppColors.digitalLavender.withValues(alpha: 0.35),
            size: 28,
          ),
          const SizedBox(height: 4),
          Text(
            'SALADOVA FRESH',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
              color: AppColors.digitalLavender.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}
