import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../services/phone_auth_service.dart';
import 'phone_login_screen.dart';

class _HeadlineLine {
  final String text;
  final bool isHeroWord;
  final Color color;

  const _HeadlineLine({
    required this.text,
    required this.isHeroWord,
    required this.color,
  });
}

class _OnboardingSlideData {
  final String assetPath;
  final Alignment imageAlignment;
  final String categoryLabel;
  final List<_HeadlineLine> headlineLines;
  final String description;

  const _OnboardingSlideData({
    required this.assetPath,
    this.imageAlignment = Alignment.center,
    required this.categoryLabel,
    required this.headlineLines,
    required this.description,
  });
}

/// True full-screen edge-to-edge 4-slide SALADOVA onboarding experience:
/// Fresh Salads -> Fresh Wraps -> Smoothies -> Natural Products -> Phone Login.
class OnboardingScreen extends StatefulWidget {
  final PhoneAuthProvider? authProvider;

  const OnboardingScreen({
    super.key,
    this.authProvider,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const List<_OnboardingSlideData> _slides = [
    _OnboardingSlideData(
      assetPath: 'assets/images/start/start-salad.jpg',
      imageAlignment: Alignment.center,
      categoryLabel: 'FRESH SALADS',
      headlineLines: [
        _HeadlineLine(
          text: 'FRESHNESS',
          isHeroWord: true,
          color: AppColors.electricLime,
        ),
        _HeadlineLine(
          text: 'IN EVERY BOWL',
          isHeroWord: false,
          color: AppColors.pureWhite,
        ),
      ],
      description:
          'Fresh, colourful salads made with wholesome ingredients to brighten your everyday meals.',
    ),
    _OnboardingSlideData(
      assetPath: 'assets/images/start/start-wrap.jpg',
      imageAlignment: Alignment.center,
      categoryLabel: 'FRESH WRAPS',
      headlineLines: [
        _HeadlineLine(
          text: 'FRESHLY',
          isHeroWord: false,
          color: AppColors.pureWhite,
        ),
        _HeadlineLine(
          text: 'WRAPPED',
          isHeroWord: true,
          color: AppColors.coral,
        ),
        _HeadlineLine(
          text: 'GOODNESS',
          isHeroWord: false,
          color: AppColors.pureWhite,
        ),
      ],
      description:
          'Delicious wraps packed with fresh ingredients, satisfying flavours, and goodness in every bite.',
    ),
    _OnboardingSlideData(
      assetPath: 'assets/images/start/start-smoothiejpg.jpg',
      imageAlignment: Alignment(0.10, 0.0),
      categoryLabel: 'FRESH SMOOTHIES',
      headlineLines: [
        _HeadlineLine(
          text: 'SIP',
          isHeroWord: true,
          color: AppColors.electricLime,
        ),
        _HeadlineLine(
          text: 'INTO FRESHNESS',
          isHeroWord: false,
          color: AppColors.pureWhite,
        ),
      ],
      description:
          'Refreshing smoothies blended to bring natural goodness and delicious energy to your day.',
    ),
    _OnboardingSlideData(
      assetPath: 'assets/images/start/start-natural.jpg',
      imageAlignment: Alignment.center,
      categoryLabel: 'NATURAL PRODUCTS',
      headlineLines: [
        _HeadlineLine(
          text: '100%',
          isHeroWord: false,
          color: AppColors.pureWhite,
        ),
        _HeadlineLine(
          text: 'NATURAL.',
          isHeroWord: true,
          color: AppColors.electricLime,
        ),
        _HeadlineLine(
          text: 'SIMPLY GOOD.',
          isHeroWord: false,
          color: AppColors.coral,
        ),
      ],
      description:
          'Discover carefully selected natural products for a wholesome everyday lifestyle.',
    ),
  ];

  late final PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _dismissKeyboard();
  }

  void _dismissKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    _dismissKeyboard();
    final target = index.clamp(0, _slides.length - 1);
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _handleArrowTap() async {
    _dismissKeyboard();
    if (_currentPage < _slides.length - 1) {
      _goToPage(_currentPage + 1);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhoneLoginScreen(authProvider: widget.authProvider),
      ),
    );
    if (mounted) {
      _dismissKeyboard();
    }
  }

  void _handleBackAction() {
    if (_currentPage > 0) {
      _goToPage(_currentPage - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentPage > 0) {
          _handleBackAction();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: Colors.black,
          resizeToAvoidBottomInset: false,
          body: Stack(
          fit: StackFit.expand,
          children: [
            // Edge-to-edge full-screen 4-slide PageView
            PageView.builder(
              controller: _pageController,
              itemCount: _slides.length,
              onPageChanged: (index) {
                setState(() => _currentPage = index);
              },
              itemBuilder: (context, index) {
                return _FullScreenOnboardingSlide(
                  slide: _slides[index],
                  bottomClearance: bottomInset + 96,
                );
              },
            ),

            // Uniform bottom controls: bottom-left transparent white circle arrow + bottom-right white pagination
            Positioned(
              left: 0,
              right: 0,
              bottom: bottomInset + 22,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.space6,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Bottom-left: thin white circular border, transparent inside, white arrow only
                        GestureDetector(
                          onTap: _handleArrowTap,
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.transparent,
                              border: Border.all(
                                color: AppColors.pureWhite,
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 24,
                              color: AppColors.pureWhite,
                            ),
                          ),
                        ),

                        // Bottom-right: white-only pagination indicators
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(_slides.length, (index) {
                            final isActive = index == _currentPage;
                            return GestureDetector(
                              onTap: () => _goToPage(index),
                              behavior: HitTestBehavior.opaque,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 10,
                                ),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 240),
                                  curve: Curves.easeOutCubic,
                                  width: isActive ? 24 : 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? AppColors.pureWhite
                                        : AppColors.pureWhite
                                            .withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.radiusFull,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class _FullScreenOnboardingSlide extends StatelessWidget {
  final _OnboardingSlideData slide;
  final double bottomClearance;

  const _FullScreenOnboardingSlide({
    required this.slide,
    required this.bottomClearance,
  });

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;

    return Stack(
      fit: StackFit.expand,
      children: [
        // True full-screen edge-to-edge food photograph
        Positioned.fill(
          child: Image.asset(
            slide.assetPath,
            fit: BoxFit.cover,
            alignment: slide.imageAlignment,
          ),
        ),

        // Subtle, low-opacity natural gradient only where text needs contrast
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.16),
                    Colors.black.withValues(alpha: 0.40),
                    Colors.black.withValues(alpha: 0.64),
                  ],
                  stops: const [0.40, 0.56, 0.76, 1.0],
                ),
              ),
            ),
          ),
        ),

        // Headlines & supporting copy directly over photograph
        Positioned.fill(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final heroFontSize = (width * 0.132).clamp(38.0, 58.0);
                  final supportFontSize = (width * 0.058).clamp(19.0, 25.0);

                  return Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.space6,
                      topInset + AppSpacing.space4,
                      AppSpacing.space6,
                      bottomClearance,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 22,
                              height: 2.5,
                              decoration: BoxDecoration(
                                color: AppColors.electricLime,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              slide.categoryLabel,
                              style: AppTypography.tagText.copyWith(
                                fontFamily: AppTypography.fontFamily,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2.0,
                                color: AppColors.electricLime,
                                shadows: const [
                                  Shadow(
                                    color: Color(0x80000000),
                                    blurRadius: 8,
                                    offset: Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: AppSpacing.space3),

                        ...slide.headlineLines.map((line) {
                          final fontSize = line.isHeroWord
                              ? heroFontSize
                              : supportFontSize;
                          final lineWidget = Text(
                            line.text,
                            maxLines: 1,
                            softWrap: false,
                            style: AppTypography.display1.copyWith(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: fontSize,
                              fontWeight: line.isHeroWord
                                  ? FontWeight.w900
                                  : FontWeight.w800,
                              height: line.isHeroWord ? 0.98 : 1.12,
                              letterSpacing: line.isHeroWord ? -1.4 : 0.2,
                              color: line.color,
                              shadows: const [
                                Shadow(
                                  color: Color(0x80000000),
                                  blurRadius: 12,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          );
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: lineWidget,
                            ),
                          );
                        }),

                        const SizedBox(height: AppSpacing.space3),

                        Text(
                          slide.description,
                          style: AppTypography.bodyBase.copyWith(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.pureWhite.withValues(alpha: 0.92),
                            height: 1.48,
                            shadows: const [
                              Shadow(
                                color: Color(0x80000000),
                                blurRadius: 8,
                                offset: Offset(0, 1),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}
