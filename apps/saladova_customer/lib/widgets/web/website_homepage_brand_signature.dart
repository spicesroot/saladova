import 'package:flutter/material.dart';

import '../../services/website_app_store.dart';

/// Immutable colour configuration for a single monochrome-matched 3D SALADOVA
/// brand signature. Every 3D layer (face gradient, bevel highlight, edge outline,
/// extrusion steps, cast drop shadow and ambient glow) belongs strictly to one
/// colour family.
@immutable
class SaladovaBrandSignaturePalette {
  const SaladovaBrandSignaturePalette({
    required this.faceGradientColors,
    this.faceGradientStops,
    required this.bevelHighlightColor,
    required this.edgeOutlineColor,
    required this.extrusionColors,
    required this.dropShadowColor,
    required this.ambientGlowColor,
  });

  final List<Color> faceGradientColors;
  final List<double>? faceGradientStops;
  final Color bevelHighlightColor;
  final Color edgeOutlineColor;
  final List<Color> extrusionColors;
  final Color dropShadowColor;
  final Color ambientGlowColor;

  /// Complete Green 3D treatment:
  /// SALADOVA Brand Lime Green (#AFDB0D) to Deep Botanical Green (#398B36),
  /// paired exclusively with coordinated green bevel, outline, extrusion & shadows.
  static const SaladovaBrandSignaturePalette green =
      SaladovaBrandSignaturePalette(
    faceGradientColors: <Color>[
      Color(0xFFAFDB0D), // SALADOVA Brand Lime Green
      Color(0xFF398B36), // Deep Botanical Green
    ],
    bevelHighlightColor: Color(0xFFDFF78A),
    edgeOutlineColor: Color(0xFFB7EB1E),
    // 10-step diagonal 3D extrusion from deepest botanical shadow to bright side bevel
    extrusionColors: <Color>[
      Color(0xFF0E2C12),
      Color(0xFF123616),
      Color(0xFF16401B),
      Color(0xFF1B4B20),
      Color(0xFF205725),
      Color(0xFF25632A),
      Color(0xFF2B6F2F),
      Color(0xFF317B34),
      Color(0xFF388839),
      Color(0xFF43993E),
    ],
    dropShadowColor: Color(0xFF143817),
    ambientGlowColor: Color(0xFF398B36),
  );
}

/// Homepage-only: Complete Green 3D SALADOVA brand signature with
/// `by Spices Roots Private Limited` attribution rendered on the Homepage surface
/// immediately above [WebsiteGlobalFooter].
class WebsiteHomepageGreenBrandSignature extends StatelessWidget {
  const WebsiteHomepageGreenBrandSignature({
    super.key,
    this.padding,
  });

  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return _WebsiteHomepageBrandSignatureSection(
      palette: SaladovaBrandSignaturePalette.green,
      defaultTopSpacing: (desktop: 64, tablet: 48, mobile: 38),
      defaultBottomSpacing: (desktop: 72, tablet: 56, mobile: 44),
      padding: padding,
    );
  }
}

/// Convenience alias keeping the single Green 3D SALADOVA brand signature directly
/// above [WebsiteGlobalFooter].
class WebsiteHomepageBrandSignature extends StatelessWidget {
  const WebsiteHomepageBrandSignature({super.key});

  @override
  Widget build(BuildContext context) {
    return const WebsiteHomepageGreenBrandSignature();
  }
}

typedef _ResponsiveSpacing = ({double desktop, double tablet, double mobile});

class _WebsiteHomepageBrandSignatureSection extends StatelessWidget {
  const _WebsiteHomepageBrandSignatureSection({
    required this.palette,
    required this.defaultTopSpacing,
    required this.defaultBottomSpacing,
    this.padding,
  });

  final SaladovaBrandSignaturePalette palette;
  final _ResponsiveSpacing defaultTopSpacing;
  final _ResponsiveSpacing defaultBottomSpacing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1024;
    final isTablet = width >= 640 && width < 1024;
    final horizontalPad = isDesktop ? 64.0 : (isTablet ? 32.0 : 20.0);
    double pick(_ResponsiveSpacing s) =>
        isDesktop ? s.desktop : (isTablet ? s.tablet : s.mobile);

    return ListenableBuilder(
      listenable: store,
      builder: (ctx, _) {
        final maxContentWidth = store.footerConfig.maxContentWidth;
        return Container(
          width: double.infinity,
          color: Colors.white,
          padding: padding ??
              EdgeInsets.fromLTRB(
                horizontalPad,
                pick(defaultTopSpacing),
                horizontalPad,
                pick(defaultBottomSpacing),
              ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxContentWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 1. Full-container-width responsive Green 3D SALADOVA wordmark
                  SizedBox(
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.contain,
                      alignment: Alignment.center,
                      child: _Saladova3DWordmark(palette: palette),
                    ),
                  ),
                  SizedBox(height: isDesktop ? 20 : (isTablet ? 16 : 12)),

                  // 2. Uppercase pure black company attribution directly beneath
                  Text(
                    'BY SPICES ROOTS PRIVATE LIMITED',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: isDesktop ? 15.0 : (isTablet ? 13.5 : 12.0),
                      fontWeight: FontWeight.w600,
                      letterSpacing: isDesktop ? 3.2 : (isTablet ? 2.4 : 1.6),
                      color: const Color(0xFF000000),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Saladova3DWordmark extends StatelessWidget {
  const _Saladova3DWordmark({required this.palette});

  final SaladovaBrandSignaturePalette palette;

  static const TextStyle _baseStyle = TextStyle(
    fontFamily: 'Poppins',
    fontSize: 172,
    fontWeight: FontWeight.w900,
    letterSpacing: 10,
    height: 1.0,
  );

  @override
  Widget build(BuildContext context) {
    final extrusionDepth = palette.extrusionColors.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 2, 12, 14),
      child: Stack(
        alignment: Alignment.center,
        children: [
        // Colour-matched cast drop shadow & ambient glow anchoring the 3D letters
        Transform.translate(
          offset: const Offset(6, 14),
          child: Text(
            'SALADOVA',
            style: _baseStyle.copyWith(
              color: Colors.transparent,
              shadows: [
                Shadow(
                  color: palette.dropShadowColor.withValues(alpha: 0.24),
                  blurRadius: 24,
                  offset: const Offset(4, 12),
                ),
                Shadow(
                  color: palette.ambientGlowColor.withValues(alpha: 0.18),
                  blurRadius: 36,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
          ),
        ),

        // 10-step 3D extrusion body matched to the primary colour family
        for (var i = extrusionDepth; i >= 1; i--)
          Transform.translate(
            offset: Offset(i * 1.15, i * 1.35),
            child: Text(
              'SALADOVA',
              style: _baseStyle.copyWith(
                color: palette.extrusionColors[extrusionDepth - i],
              ),
            ),
          ),

        // Subtle 1px bottom-right edge bevel outline matched to the colour family
        Transform.translate(
          offset: const Offset(0.5, 0.5),
          child: Text(
            'SALADOVA',
            style: _baseStyle.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.0
                ..color = palette.edgeOutlineColor.withValues(alpha: 0.72),
            ),
          ),
        ),

        // Coordinated top-left specular bevel highlight
        Transform.translate(
          offset: const Offset(-0.7, -0.7),
          child: Text(
            'SALADOVA',
            style: _baseStyle.copyWith(
              color: palette.bevelHighlightColor.withValues(alpha: 0.85),
            ),
          ),
        ),

        // Dimensional front-facing gradient fill
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: palette.faceGradientColors,
            stops: palette.faceGradientStops,
          ).createShader(bounds),
            child: const Text(
              'SALADOVA',
              style: _baseStyle,
            ),
          ),
        ],
      ),
    );
  }
}
