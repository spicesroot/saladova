import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../main.dart';
import '../../services/customer_session_service.dart';
import '../../services/phone_auth_service.dart';
import 'onboarding_screen.dart';

/// SALADOVA entry splash screen using the official brand logo and Poppins
/// typography, smoothly transitioning into the 4-slide onboarding carousel.
class SplashScreen extends StatefulWidget {
  final PhoneAuthProvider? authProvider;
  final Duration transitionDelay;

  const SplashScreen({
    super.key,
    this.authProvider,
    this.transitionDelay = const Duration(milliseconds: 1800),
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _logoFade;
  late final Animation<double> _logoScale;
  late final Animation<double> _taglineFade;
  late final Animation<Offset> _taglineSlide;
  Timer? _transitionTimer;
  Future<bool>? _restoreSessionFuture;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _logoFade = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.0, 0.72, curve: Curves.easeOutCubic),
    );
    _logoScale = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.78, curve: Curves.easeOutCubic),
      ),
    );
    _taglineFade = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.30, 0.95, curve: Curves.easeOut),
    );
    _taglineSlide = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.30, 0.95, curve: Curves.easeOutCubic),
      ),
    );

    _animController.forward();
    if (widget.authProvider == null) {
      _restoreSessionFuture = CustomerSessionManager.instance.restoreSession();
    }
    _transitionTimer = Timer(widget.transitionDelay, _navigateToNext);
  }

  Future<void> _navigateToNext() async {
    if (!mounted) return;
    if (widget.authProvider != null) {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 350),
          pageBuilder: (_, __, ___) => OnboardingScreen(authProvider: widget.authProvider!),
          transitionsBuilder: (_, animation, __, child) => FadeTransition(
            opacity: animation,
            child: child,
          ),
        ),
      );
      return;
    }

    final restored = await (_restoreSessionFuture ?? Future<bool>.value(false));
    if (!mounted) return;
    final nextPage = restored
        ? const MainLayoutScreen()
        : OnboardingScreen(authProvider: BackendPhoneAuthProvider());

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (_, __, ___) => nextPage,
        transitionsBuilder: (_, animation, __, child) => FadeTransition(
          opacity: animation,
          child: child,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _transitionTimer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.pureWhite,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FadeTransition(
                    opacity: _logoFade,
                    child: ScaleTransition(
                      scale: _logoScale,
                      child: Image.asset(
                        'assets/images/logo/saladova_logo.png',
                        height: 58,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Text(
                          'SALADOVA',
                          style: AppTypography.display1.copyWith(
                            color: AppColors.brandPurple,
                            letterSpacing: 2.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.space3),
                  FadeTransition(
                    opacity: _taglineFade,
                    child: SlideTransition(
                      position: _taglineSlide,
                      child: Text(
                        'Eat Fresh. Live Bold.',
                        style: AppTypography.bodyLarge.copyWith(
                          color: AppColors.brandPurple,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
