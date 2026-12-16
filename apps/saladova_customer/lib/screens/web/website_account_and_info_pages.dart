import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/legal/legal_documents.dart';
import '../../services/customer_session_service.dart';
import '../../services/phone_auth_service.dart';
import '../../services/website_app_store.dart';
import '../../widgets/web/website_page_shell.dart';
import '../subscription_detail_sheet.dart';

/// Dedicated Website Phone-Number + OTP Login Page (`/login`).
/// Preserves the existing SALADOVA Phone + OTP verification flow on desktop.
class WebsiteLoginPage extends StatefulWidget {
  final String? redirectRoute;

  const WebsiteLoginPage({super.key, this.redirectRoute});

  @override
  State<WebsiteLoginPage> createState() => _WebsiteLoginPageState();
}

class _WebsiteLoginPageState extends State<WebsiteLoginPage> {
  final PhoneAuthProvider _authProvider = BackendPhoneAuthProvider();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  final FocusNode _phoneFocusNode = FocusNode();
  final FocusNode _otpFocusNode = FocusNode();

  bool _otpStage = false;
  bool _isBusy = false;
  String? _errorMessage;
  String? _statusMessage;
  int _secondsRemaining = 30;
  Timer? _countdownTimer;

  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;

  bool get _isPhoneValid =>
      _authProvider.validatePhoneNumber(
        CountryDialCode.india,
        _phoneController.text,
      ) ==
      null;

  bool get _isOtpValid =>
      RegExp(r'^\d{6}$').hasMatch(_otpController.text.trim());

  @override
  void initState() {
    super.initState();
    _termsTap = TapGestureRecognizer()
      ..onTap = () => Navigator.of(context).pushNamed('/terms');
    _privacyTap = TapGestureRecognizer()
      ..onTap = () => Navigator.of(context).pushNamed('/privacy');
    _phoneController.addListener(_onInputChanged);
    _otpController.addListener(_onInputChanged);
    _phoneFocusNode.addListener(_onInputChanged);
    _otpFocusNode.addListener(_onInputChanged);
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _phoneController.removeListener(_onInputChanged);
    _otpController.removeListener(_onInputChanged);
    _phoneFocusNode.removeListener(_onInputChanged);
    _otpFocusNode.removeListener(_onInputChanged);
    _phoneController.dispose();
    _otpController.dispose();
    _phoneFocusNode.dispose();
    _otpFocusNode.dispose();
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _secondsRemaining = 30;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
      } else {
        setState(() => _secondsRemaining -= 1);
      }
    });
  }

  Future<void> _sendOtp() async {
    if (_isBusy) return;
    final digits = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    final validation =
        _authProvider.validatePhoneNumber(CountryDialCode.india, digits);
    if (validation != null) {
      setState(() {
        _errorMessage = validation;
        _statusMessage = null;
      });
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    final res = await _authProvider.sendOtp(
      country: CountryDialCode.india,
      phoneNumber: digits,
    );
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      if (res.success) {
        _otpStage = true;
        _otpController.clear();
        _statusMessage = 'OTP sent to +91 $digits';
        _startCountdown();
      } else {
        _errorMessage =
            res.errorMessage ?? 'Could not send OTP. Please try again.';
      }
    });
    if (res.success) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _otpFocusNode.requestFocus();
      });
    }
  }

  Future<void> _verifyOtp() async {
    if (_isBusy) return;
    final phone = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    final otp = _otpController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
      setState(() {
        _errorMessage = 'Please enter the 6-digit OTP.';
        _statusMessage = null;
      });
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    final res = await _authProvider.verifyOtp(
      country: CountryDialCode.india,
      phoneNumber: phone,
      otp: otp,
    );
    if (!mounted) return;
    if (!res.success) {
      setState(() {
        _isBusy = false;
        _errorMessage = res.errorMessage ?? 'Invalid verification code.';
      });
      return;
    }

    await WebsiteAppStore.instance.loadCustomerData();
    if (!mounted) return;

    final target = widget.redirectRoute;
    final destination = (target != null &&
            target.startsWith('/') &&
            !target.startsWith('/login'))
        ? target
        : '/account';
    Navigator.of(context).pushReplacementNamed(destination);
  }

  void _handleCloseOrBack(BuildContext context) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushNamedAndRemoveUntil('/', (r) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;
    if (store.sessionRestored && store.isAuthenticated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pushReplacementNamed('/account');
      });
    }

    final width = MediaQuery.sizeOf(context).width;
    final height = MediaQuery.sizeOf(context).height;
    final isDesktop = width >= 920;
    final isCompact = width < 560;
    final stageMinHeight = math.max(540.0, height - 220.0);

    return WebsitePageShell(
      breadcrumbs: const [],
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: stageMinHeight),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Blurred background SALADOVA food photography with dark scrim
            Positioned.fill(
              child: ClipRect(
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
                  child: Transform.scale(
                    scale: 1.06,
                    child: Image.asset(
                      'assets/images/hero/hero_desktop_salad_bowl.png',
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF1A0A24).withValues(alpha: 0.60),
                ),
              ),
            ),

            // Clean Minimal White Centered Login Card
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 16 : (isDesktop ? 48 : 28),
                vertical: isCompact ? 32 : 56,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 448),
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(
                      isCompact ? 22 : 36,
                      isCompact ? 22 : 28,
                      isCompact ? 22 : 36,
                      isCompact ? 28 : 38,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AppColors.borderSubtle.withValues(alpha: 0.7),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.22),
                          blurRadius: 36,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: _buildCardBody(context, isCompact),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardBody(BuildContext context, bool isCompact) {
    final phoneBorderColor = _errorMessage != null
        ? AppColors.coral
        : (_phoneFocusNode.hasFocus
            ? AppColors.brandPurple
            : AppColors.borderSubtle);
    final otpBorderColor = _errorMessage != null
        ? AppColors.coral
        : (_otpFocusNode.hasFocus
            ? AppColors.brandPurple
            : AppColors.borderSubtle);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top-left Close/Back control cleanly inside card header
        Align(
          alignment: Alignment.centerLeft,
          child: Semantics(
            button: true,
            label: _otpStage ? 'Back' : 'Close sign in',
            child: InkWell(
              onTap: _isBusy
                  ? null
                  : () {
                      if (_otpStage) {
                        setState(() {
                          _otpStage = false;
                          _errorMessage = null;
                          _statusMessage = null;
                        });
                      } else {
                        _handleCloseOrBack(context);
                      }
                    },
              borderRadius: BorderRadius.circular(20),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFFAF8FC),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Icon(
                  _otpStage
                      ? Icons.arrow_back_rounded
                      : Icons.close_rounded,
                  size: 19,
                  color: AppColors.darkCharcoal,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Prominent SALADOVA Logo
        Center(
          child: Image.asset(
            'assets/images/logo/saladova_logo.png',
            width: isCompact ? 132 : 148,
            fit: BoxFit.contain,
          ),
        ),
        const SizedBox(height: 18),

        // SIGN IN Heading
        Text(
          _otpStage ? 'VERIFY OTP' : 'SIGN IN',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: isCompact ? 22 : 24,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: AppColors.darkCharcoal,
          ),
        ),
        const SizedBox(height: 8),

        if (_otpStage) ...[
          Text(
            'Enter the 6-digit verification code sent to +91 ${_phoneController.text.replaceAll(RegExp(r'\D'), '')}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13.5,
              height: 1.45,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 22),
        ] else
          const SizedBox(height: 18),

        if (_statusMessage != null && _errorMessage == null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: const Color(0xFF0F8A43).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF0F8A43).withValues(alpha: 0.28),
              ),
            ),
            child: Text(
              _statusMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F8A43),
              ),
            ),
          ),
        ],

        if (_errorMessage != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.error.withValues(alpha: 0.25),
              ),
            ),
            child: Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.error,
              ),
            ),
          ),
        ],

        if (!_otpStage) ...[
          // Clean Phone Number Input
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF8FC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: phoneBorderColor,
                width: _phoneFocusNode.hasFocus || _errorMessage != null
                    ? 1.6
                    : 1.2,
              ),
            ),
            child: Row(
              children: [
                const Text(
                  '+91',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandPurple,
                  ),
                ),
                Container(
                  width: 1.2,
                  height: 22,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: AppColors.borderSubtle,
                ),
                Expanded(
                  child: TextField(
                    controller: _phoneController,
                    focusNode: _phoneFocusNode,
                    enabled: !_isBusy,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.telephoneNumberNational],
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                    onSubmitted: (_) {
                      if (_isPhoneValid) _sendOtp();
                    },
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.darkCharcoal,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Enter your phone number',
                      hintStyle: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textMuted,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Terms & Privacy Copy with clickable links
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text.rich(
              TextSpan(
                text: 'By continuing, you agree to our ',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  height: 1.5,
                  color: AppColors.textMuted,
                ),
                children: [
                  TextSpan(
                    text: 'Terms of Use',
                    recognizer: _termsTap,
                    style: const TextStyle(
                      color: AppColors.brandPurple,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                  const TextSpan(text: ' and '),
                  TextSpan(
                    text: 'Privacy Policy',
                    recognizer: _privacyTap,
                    style: const TextStyle(
                      color: AppColors.brandPurple,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                  const TextSpan(text: '.'),
                ],
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 22),

          // Primary Coral SEND OTP Button (enabled only when phone number is valid)
          SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: (_isPhoneValid && !_isBusy) ? _sendOtp : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.coral,
                disabledBackgroundColor:
                    AppColors.coral.withValues(alpha: 0.42),
                foregroundColor: AppColors.pureWhite,
                disabledForegroundColor:
                    AppColors.pureWhite.withValues(alpha: 0.90),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isBusy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: AppColors.pureWhite,
                        strokeWidth: 2.5,
                      ),
                    )
                  : const Text(
                      'SEND OTP',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
            ),
          ),
        ] else ...[
          // 6-Digit OTP Verification Input
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF8FC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: otpBorderColor,
                width: _otpFocusNode.hasFocus || _errorMessage != null
                    ? 1.6
                    : 1.2,
              ),
            ),
            child: TextField(
              controller: _otpController,
              focusNode: _otpFocusNode,
              enabled: !_isBusy,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              onSubmitted: (_) {
                if (_isOtpValid) _verifyOtp();
              },
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: 8,
                color: AppColors.darkCharcoal,
              ),
              decoration: const InputDecoration(
                hintText: '• • • • • •',
                hintStyle: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 18,
                  letterSpacing: 6,
                  color: AppColors.textMuted,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 12),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: _isBusy
                    ? null
                    : () => setState(() {
                          _otpStage = false;
                          _errorMessage = null;
                          _statusMessage = null;
                        }),
                child: const Text(
                  'Change Number',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.brandPurple,
                  ),
                ),
              ),
              TextButton(
                onPressed:
                    (_secondsRemaining == 0 && !_isBusy) ? _sendOtp : null,
                child: Text(
                  _secondsRemaining > 0
                      ? 'Resend in 00:${_secondsRemaining.toString().padLeft(2, '0')}'
                      : 'Resend OTP',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: (_secondsRemaining == 0 && !_isBusy)
                        ? AppColors.coral
                        : AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: (_isOtpValid && !_isBusy) ? _verifyOtp : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.coral,
                disabledBackgroundColor:
                    AppColors.coral.withValues(alpha: 0.42),
                foregroundColor: AppColors.pureWhite,
                disabledForegroundColor:
                    AppColors.pureWhite.withValues(alpha: 0.90),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isBusy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: AppColors.pureWhite,
                        strokeWidth: 2.5,
                      ),
                    )
                  : const Text(
                      'VERIFY & SIGN IN',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Website Customer Account Pages:
/// `/account`, `/account/profile`, `/account/subscriptions`,
/// `/account/orders`, `/account/addresses`, `/account/saved-products`.
class WebsiteAccountPage extends StatelessWidget {
  final String activeSection; // overview | profile | subscriptions | orders | addresses | saved

  const WebsiteAccountPage({super.key, required this.activeSection});

  String _sectionTitle() {
    switch (activeSection) {
      case 'profile':
        return 'Profile / My Account';
      case 'subscriptions':
        return 'My Subscriptions';
      case 'orders':
        return 'Order History';
      case 'addresses':
        return 'Address Book';
      case 'saved':
        return 'Saved Products';
      case 'overview':
      default:
        return 'Account Overview';
    }
  }

  String _routeForSection(String key) {
    switch (key) {
      case 'profile':
        return '/account/profile';
      case 'subscriptions':
        return '/account/subscriptions';
      case 'orders':
        return '/account/orders';
      case 'addresses':
        return '/account/addresses';
      case 'saved':
        return '/account/saved-products';
      default:
        return '/account';
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;
    final session = store.sessionManager;

    return ListenableBuilder(
      listenable: Listenable.merge([store, session]),
      builder: (ctx, _) {
        final width = MediaQuery.sizeOf(ctx).width;
        final isDesktop = width >= 960;
        final horizontalPad = isDesktop ? 64.0 : (width >= 640 ? 32.0 : 20.0);

        if (!store.sessionRestored) {
          return const WebsitePageShell(
            breadcrumbs: [WebsiteBreadcrumbItem(label: 'My Account')],
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 96),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.brandPurple),
              ),
            ),
          );
        }

        if (!store.isAuthenticated) {
          final redirect = _routeForSection(activeSection);
          return WebsitePageShell(
            breadcrumbs: [WebsiteBreadcrumbItem(label: _sectionTitle())],
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 72),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Container(
                    padding: const EdgeInsets.all(36),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF8FC),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.person_outline_rounded,
                            size: 48, color: AppColors.brandPurple),
                        const SizedBox(height: 14),
                        const Text(
                          'Sign In Required',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Sign in with your mobile number to view your SALADOVA profile, subscriptions, orders, and addresses.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 22),
                        ElevatedButton(
                          onPressed: () => Navigator.of(ctx).pushReplacementNamed(
                              '/login?redirect=${Uri.encodeComponent(redirect)}'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.coral,
                            foregroundColor: AppColors.pureWhite,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 28, vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Go to Sign In',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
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

        return WebsitePageShell(
          breadcrumbs: [
            if (activeSection != 'overview')
              const WebsiteBreadcrumbItem(
                  label: 'My Account', route: '/account'),
            WebsiteBreadcrumbItem(label: _sectionTitle()),
          ],
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: isDesktop ? 48 : 28,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1240),
                child: isDesktop
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 280,
                            child: _AccountSidebar(
                              activeSection: activeSection,
                              onNavigateRoute: (r) =>
                                  Navigator.of(ctx).pushReplacementNamed(r),
                            ),
                          ),
                          const SizedBox(width: 36),
                          Expanded(child: _buildActiveContent(ctx, store)),
                        ],
                      )
                    : Column(
                        children: [
                          _MobileAccountTabs(
                            activeSection: activeSection,
                            onNavigateRoute: (r) =>
                                Navigator.of(ctx).pushReplacementNamed(r),
                          ),
                          const SizedBox(height: 20),
                          _buildActiveContent(ctx, store),
                        ],
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildActiveContent(BuildContext context, WebsiteAppStore store) {
    switch (activeSection) {
      case 'profile':
        return _AccountProfilePanel(sessionManager: store.sessionManager);
      case 'subscriptions':
        return _AccountSubscriptionsPanel(store: store);
      case 'orders':
        return _AccountOrdersPanel(apiClient: store.apiClient);
      case 'addresses':
        return _AccountAddressesPanel(store: store);
      case 'saved':
        return _AccountSavedProductsPanel(store: store);
      case 'overview':
      default:
        return _AccountOverviewPanel(store: store);
    }
  }
}

class _AccountSidebar extends StatelessWidget {
  final String activeSection;
  final ValueChanged<String> onNavigateRoute;

  const _AccountSidebar({
    required this.activeSection,
    required this.onNavigateRoute,
  });

  @override
  Widget build(BuildContext context) {
    const items = [
      ('overview', 'Overview', Icons.dashboard_outlined, '/account'),
      ('profile', 'Profile', Icons.person_outline_rounded, '/account/profile'),
      (
        'subscriptions',
        'My Subscriptions',
        Icons.autorenew_rounded,
        '/account/subscriptions'
      ),
      (
        'orders',
        'Order History',
        Icons.receipt_long_outlined,
        '/account/orders'
      ),
      (
        'addresses',
        'Address Book',
        Icons.location_on_outlined,
        '/account/addresses'
      ),
      (
        'saved',
        'Saved Products',
        Icons.favorite_border_rounded,
        '/account/saved-products'
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF9FC),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (key, label, icon, route) in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Material(
                color: activeSection == key
                    ? AppColors.brandPurple
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: () => onNavigateRoute(route),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Icon(
                          icon,
                          size: 18,
                          color: activeSection == key
                              ? AppColors.pureWhite
                              : AppColors.brandPurple,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          label,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            fontWeight: activeSection == key
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: activeSection == key
                                ? AppColors.pureWhite
                                : AppColors.darkCharcoal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MobileAccountTabs extends StatelessWidget {
  final String activeSection;
  final ValueChanged<String> onNavigateRoute;

  const _MobileAccountTabs({
    required this.activeSection,
    required this.onNavigateRoute,
  });

  @override
  Widget build(BuildContext context) {
    const items = [
      ('overview', 'Overview', '/account'),
      ('profile', 'Profile', '/account/profile'),
      ('subscriptions', 'Subscriptions', '/account/subscriptions'),
      ('orders', 'Orders', '/account/orders'),
      ('addresses', 'Addresses', '/account/addresses'),
      ('saved', 'Saved', '/account/saved-products'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: items.map((e) {
          final active = e.$1 == activeSection;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(e.$2),
              selected: active,
              onSelected: (_) => onNavigateRoute(e.$3),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _AccountOverviewPanel extends StatelessWidget {
  final WebsiteAppStore store;

  const _AccountOverviewPanel({required this.store});

  @override
  Widget build(BuildContext context) {
    final profile = store.sessionManager.profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: const Color(0xFFFAF7FD),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.selectedBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hello, ${profile?.displayName ?? 'Customer'}',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandPurple,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${profile?.phone ?? ''} ${(profile?.email ?? '').isNotEmpty ? '• ${profile!.email}' : ''}',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 18,
          runSpacing: 18,
          children: [
            _OverviewShortcutCard(
              icon: Icons.autorenew_rounded,
              title: 'My Subscriptions',
              subtitle:
                  '${store.activeSubscriptions.length} subscription(s) found',
              onTap: () => Navigator.of(context)
                  .pushReplacementNamed('/account/subscriptions'),
            ),
            _OverviewShortcutCard(
              icon: Icons.receipt_long_outlined,
              title: 'Order History',
              subtitle: 'Track past orders & receipts',
              onTap: () => Navigator.of(context)
                  .pushReplacementNamed('/account/orders'),
            ),
            _OverviewShortcutCard(
              icon: Icons.location_on_outlined,
              title: 'Address Book',
              subtitle: '${store.savedAddresses.length} saved address(es)',
              onTap: () => Navigator.of(context)
                  .pushReplacementNamed('/account/addresses'),
            ),
            _OverviewShortcutCard(
              icon: Icons.favorite_border_rounded,
              title: 'Saved Products',
              subtitle: '${store.savedProductIds.length} saved item(s)',
              onTap: () => Navigator.of(context)
                  .pushReplacementNamed('/account/saved-products'),
            ),
          ],
        ),
      ],
    );
  }
}

class _OverviewShortcutCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _OverviewShortcutCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 280,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppColors.pureWhite,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 26, color: AppColors.brandPurple),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.darkCharcoal,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountProfilePanel extends StatefulWidget {
  final CustomerSessionManager sessionManager;

  const _AccountProfilePanel({required this.sessionManager});

  @override
  State<_AccountProfilePanel> createState() => _AccountProfilePanelState();
}

class _AccountProfilePanelState extends State<_AccountProfilePanel> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late String _wellnessGoal;
  bool _saving = false;
  String? _message;

  static const _goals = [
    ('EVERYDAY_WELLNESS', 'Everyday Wellness'),
    ('PROTEIN_FOCUS', 'Protein Focus'),
    ('LIGHTER_MEALS', 'Lighter Meals'),
    ('FIBRE_FOCUS', 'Fibre Focus'),
    ('PLANT_POWERED', 'Plant Powered'),
    ('BALANCED_EATING', 'Balanced Eating'),
    ('WEIGHT_MANAGEMENT', 'Weight Management'),
    ('MY_OWN_CHOICE', 'My Own Choice'),
  ];

  @override
  void initState() {
    super.initState();
    final p = widget.sessionManager.profile;
    _nameController = TextEditingController(text: p?.fullName ?? '');
    _emailController = TextEditingController(text: p?.email ?? '');
    _wellnessGoal = p?.wellnessGoal ?? 'EVERYDAY_WELLNESS';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      await widget.sessionManager.updateProfile(
        fullName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        wellnessGoal: _wellnessGoal,
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _message = 'Profile updated successfully.';
      });
    } on SaladovaApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _message = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _message = 'Unable to update profile.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = widget.sessionManager.profile?.phone ?? '';
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Profile Details',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.darkCharcoal,
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              initialValue: phone,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'Verified Mobile Number',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Full name is required' : null,
              decoration: const InputDecoration(
                labelText: 'Full Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(
                labelText: 'Email Address (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Wellness Goal',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _goals.map((g) {
                return ChoiceChip(
                  label: Text(g.$2),
                  selected: _wellnessGoal == g.$1,
                  onSelected: (_) => setState(() => _wellnessGoal = g.$1),
                );
              }).toList(),
            ),
            if (_message != null) ...[
              const SizedBox(height: 16),
              Text(
                _message!,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.brandPurple,
                ),
              ),
            ],
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.coral,
                foregroundColor: AppColors.pureWhite,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                _saving ? 'Saving...' : 'Save Changes',
                style: const TextStyle(
                    fontFamily: 'Poppins', fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountSubscriptionsPanel extends StatelessWidget {
  final WebsiteAppStore store;

  const _AccountSubscriptionsPanel({required this.store});

  @override
  Widget build(BuildContext context) {
    final subs = store.activeSubscriptions;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'My Subscriptions',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () =>
                    Navigator.of(context).pushNamed('/subscriptions'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.coral,
                  foregroundColor: AppColors.pureWhite,
                  elevation: 0,
                ),
                child: const Text('Start New Subscription'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (store.isLoadingSubscriptions)
            const Center(
                child: CircularProgressIndicator(color: AppColors.brandPurple))
          else if (subs.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Text(
                'You do not have any subscriptions yet. Explore flexible daily meal plans to get started.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: AppColors.textMuted,
                ),
              ),
            )
          else
            for (final sub in subs)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAF9FC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (sub['plan']?['name'] ??
                                      sub['planName'] ??
                                      'Meal Subscription')
                                  .toString(),
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Status: ${(sub['status'] ?? 'ACTIVE').toString().toUpperCase()}',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13,
                                color: AppColors.brandPurple,
                              ),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => SubscriptionDetailSheet(
                              apiClient: store.apiClient,
                              subscriptionId: (sub['id'] ?? '').toString(),
                              onSubscriptionUpdated:
                                  store.loadCustomerSubscriptions,
                            ),
                          );
                        },
                        child: const Text('Manage'),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _AccountOrdersPanel extends StatefulWidget {
  final SaladovaApiClient apiClient;

  const _AccountOrdersPanel({required this.apiClient});

  @override
  State<_AccountOrdersPanel> createState() => _AccountOrdersPanelState();
}

class _AccountOrdersPanelState extends State<_AccountOrdersPanel> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _orders = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.apiClient.getCustomerOrders();
      if (!mounted) return;
      setState(() {
        _orders = list;
        _loading = false;
      });
    } on SaladovaApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load order history.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Order History',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 20),
          if (_loading)
            const Center(
                child: CircularProgressIndicator(color: AppColors.brandPurple))
          else if (_error != null)
            Text(_error!, style: const TextStyle(color: AppColors.error))
          else if (_orders.isEmpty)
            const Text(
              'You have not placed any orders yet.',
              style: TextStyle(fontFamily: 'Poppins', color: AppColors.textMuted),
            )
          else
            for (final ord in _orders)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: () => Navigator.of(context)
                      .pushNamed('/orders/${ord['id']}'),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF9FC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (ord['orderNumber'] ?? ord['id']).toString(),
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Status: ${(ord['status'] ?? 'RECEIVED').toString().toUpperCase()}',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 13,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '₹${(double.tryParse(ord['totalAmount']?.toString() ?? '0') ?? 0).toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.brandPurple,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _AccountAddressesPanel extends StatelessWidget {
  final WebsiteAppStore store;

  const _AccountAddressesPanel({required this.store});

  Future<void> _showAddAddressDialog(BuildContext context) async {
    final flatCtrl = TextEditingController();
    final streetCtrl = TextEditingController();
    final areaCtrl = TextEditingController(text: 'Horamavu');
    final pinCtrl = TextEditingController(text: '560043');
    String label = 'Home';
    bool saving = false;
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.pureWhite,
          title: const Text('Add Delivery Address'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: label,
                  items: const [
                    DropdownMenuItem(value: 'Home', child: Text('Home')),
                    DropdownMenuItem(value: 'Work', child: Text('Work')),
                    DropdownMenuItem(value: 'Other', child: Text('Other')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => label = v);
                  },
                  decoration: const InputDecoration(labelText: 'Label'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: flatCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Flat / House / Building'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: streetCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Street / Landmark'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: areaCtrl,
                  decoration: const InputDecoration(labelText: 'Area / City'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: pinCtrl,
                  decoration: const InputDecoration(labelText: 'Pincode'),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    errorText!,
                    style: TextStyle(
                      color: Colors.red.shade700,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final flat = flatCtrl.text.trim();
                      final street = streetCtrl.text.trim();
                      final area = areaCtrl.text.trim();
                      final pincode = pinCtrl.text.trim();
                      if (flat.isEmpty || street.isEmpty || pincode.isEmpty) {
                        setDialogState(() {
                          errorText =
                              'Please enter flat/house, street/landmark, and pincode.';
                        });
                        return;
                      }
                      final streetLandmark =
                          area.isEmpty ? street : '$street, $area';
                      final rawPhone =
                          (store.sessionManager.profile?.phone ?? '').trim();
                      final contactPhone =
                          rawPhone.isEmpty ? '9876543210' : rawPhone;

                      setDialogState(() {
                        saving = true;
                        errorText = null;
                      });
                      try {
                        await store.apiClient.createCustomerAddress({
                          'label': label,
                          'flatHouse': flat,
                          'streetLandmark': streetLandmark,
                          'postalCode': pincode,
                          'latitude': 13.0350,
                          'longitude': 77.6620,
                          'contactPhone': contactPhone,
                          'isDefault': store.savedAddresses.isEmpty,
                        });
                        await store.loadCustomerAddresses();
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Delivery address saved.'),
                            ),
                          );
                        }
                      } on SaladovaApiException catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            saving = false;
                            errorText = e.message;
                          });
                        }
                      } catch (_) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            saving = false;
                            errorText =
                                'Unable to save address. Please try again.';
                          });
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.coral,
                foregroundColor: AppColors.pureWhite,
              ),
              child: Text(saving ? 'Saving...' : 'Save Address'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteAddress(BuildContext context, String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Address?'),
        content: const Text('Remove this address from your Address Book?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.coral,
                foregroundColor: AppColors.pureWhite),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await store.apiClient.deleteCustomerAddress(id);
    await store.loadCustomerAddresses();
  }

  @override
  Widget build(BuildContext context) {
    final addresses = store.savedAddresses;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Address Book',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _showAddAddressDialog(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.coral,
                  foregroundColor: AppColors.pureWhite,
                  elevation: 0,
                ),
                icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                label: const Text('Add Address'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (addresses.isEmpty)
            const Text('No saved addresses yet.')
          else
            for (final addr in addresses)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAF9FC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (addr['label'] ?? 'Address').toString(),
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${addr['flatHouse'] ?? ''}, ${addr['streetLandmark'] ?? ''} (${addr['postalCode'] ?? ''})',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => store.selectDeliveryAddress(addr),
                        child: const Text('Deliver Here'),
                      ),
                      IconButton(
                        onPressed: () => _deleteAddress(
                            context, (addr['id'] ?? '').toString()),
                        icon: const Icon(Icons.delete_outline_rounded,
                            color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _AccountSavedProductsPanel extends StatelessWidget {
  final WebsiteAppStore store;

  const _AccountSavedProductsPanel({required this.store});

  @override
  Widget build(BuildContext context) {
    final saved = store.products.where(store.isProductSaved).toList();
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Saved Products',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 20),
          if (saved.isEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'You have not saved any products yet.',
                  style: TextStyle(
                      fontFamily: 'Poppins', color: AppColors.textMuted),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pushNamed('/salads'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.coral,
                    foregroundColor: AppColors.pureWhite,
                  ),
                  child: const Text('Explore Menu'),
                ),
              ],
            )
          else
            Wrap(
              spacing: 18,
              runSpacing: 18,
              children: saved.map((p) {
                final slug = WebsiteAppStore.productSlugFor(p);
                return SizedBox(
                  width: math.min(280.0, MediaQuery.sizeOf(context).width - 48),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: () => Navigator.of(context)
                              .pushNamed('/products/$slug'),
                          child: AspectRatio(
                            aspectRatio: 4 / 3,
                            child: SaladovaImage.asset(p.imagePath,
                                fit: BoxFit.cover),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Text(
                                    '₹${p.price.toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.brandPurple,
                                    ),
                                  ),
                                  const Spacer(),
                                  TextButton(
                                    onPressed: () =>
                                        store.toggleSavedProduct(p),
                                    child: const Text('Remove'),
                                  ),
                                  ElevatedButton(
                                    onPressed: () =>
                                        store.addProductToCart(p, 1),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.coral,
                                      foregroundColor: AppColors.pureWhite,
                                      elevation: 0,
                                    ),
                                    child: const Text('Add'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}

/// Dedicated Website Terms & Conditions / Privacy Policy page (`/terms`, `/privacy`).
class WebsiteLegalInfoPage extends StatelessWidget {
  final bool privacyFocused;

  const WebsiteLegalInfoPage({super.key, this.privacyFocused = false});

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (ctx, _) {
        final width = MediaQuery.sizeOf(ctx).width;
        final horizontalPad = width >= 960 ? 64.0 : 20.0;
        final heading =
            privacyFocused ? 'PRIVACY POLICY' : 'TERMS & CONDITIONS';

        return WebsitePageShell(
          breadcrumbs: [WebsiteBreadcrumbItem(label: heading)],
          child: Padding(
            padding:
                EdgeInsets.symmetric(horizontal: horizontalPad, vertical: 48),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      heading,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        color: AppColors.brandPurple,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (!privacyFocused)
                      _PolicyBlock(
                        title: SaladovaLegalDocuments.termsOfUseTitle,
                        content: store.termsOfUse,
                        fallback: SaladovaLegalDocuments.termsOfUse,
                        isDraftFallback: store.termsOfUse == null ||
                            store.termsOfUse!.trim().isEmpty,
                      ),
                    if (privacyFocused) ...[
                      _PolicyBlock(
                        title: SaladovaLegalDocuments.privacyPolicyTitle,
                        content: store.privacyPolicy,
                        fallback: SaladovaLegalDocuments.privacyPolicy,
                        isDraftFallback: store.privacyPolicy == null ||
                            store.privacyPolicy!.trim().isEmpty,
                      ),
                    ],
                    if (!privacyFocused &&
                        store.refundPolicy != null &&
                        store.refundPolicy!.trim().isNotEmpty) ...[
                      const SizedBox(height: 18),
                      _PolicyBlock(
                        title: 'Refund Policy',
                        content: store.refundPolicy,
                        fallback: '',
                        isDraftFallback: false,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PolicyBlock extends StatelessWidget {
  final String title;
  final String? content;
  final String fallback;
  final bool isDraftFallback;

  const _PolicyBlock({
    required this.title,
    required this.content,
    required this.fallback,
    this.isDraftFallback = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasText = content != null && content!.trim().isNotEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkCharcoal,
                  ),
                ),
              ),
              if (isDraftFallback)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF4E5),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE6A700)),
                  ),
                  child: const Text(
                    'DRAFT – PENDING LEGAL REVIEW',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF8A5A00),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SelectableText(
            hasText ? content! : fallback,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14.5,
              height: 1.65,
              color: AppColors.darkCharcoal,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dedicated Website Contact Us page (`/contact`).
class WebsiteContactPage extends StatelessWidget {
  const WebsiteContactPage({super.key});

  Future<void> _launch(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (ctx, _) {
        final hasChannel = store.supportPhone != null ||
            store.supportEmail != null ||
            store.supportWhatsapp != null;

        return WebsitePageShell(
          breadcrumbs: const [WebsiteBreadcrumbItem(label: 'Contact Us')],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 56),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 780),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CONTACT US',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        color: AppColors.brandPurple,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Reach our customer support team using any configured channel below.',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 28),
                    if (!hasChannel)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFAF9FC),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: const Text(
                          'Support contact channels are currently not configured on this server.',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    if (store.supportPhone != null)
                      _ContactTile(
                        icon: Icons.call_outlined,
                        label: 'Support Phone',
                        value: store.supportPhone!,
                        action: 'Call',
                        onTap: () =>
                            _launch(Uri(scheme: 'tel', path: store.supportPhone)),
                      ),
                    if (store.supportEmail != null)
                      _ContactTile(
                        icon: Icons.email_outlined,
                        label: 'Support Email',
                        value: store.supportEmail!,
                        action: 'Email',
                        onTap: () => _launch(Uri(
                          scheme: 'mailto',
                          path: store.supportEmail,
                          queryParameters: {'subject': 'SALADOVA Support'},
                        )),
                      ),
                    if (store.supportWhatsapp != null)
                      _ContactTile(
                        icon: Icons.chat_outlined,
                        label: 'WhatsApp Support',
                        value: store.supportWhatsapp!,
                        action: 'WhatsApp',
                        onTap: () {
                          final digits = store.supportWhatsapp!
                              .replaceAll(RegExp(r'\D'), '');
                          _launch(Uri.parse('https://wa.me/$digits'));
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ContactTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String action;
  final VoidCallback onTap;

  const _ContactTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.action,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: [
          Icon(icon, size: 24, color: AppColors.brandPurple),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: AppColors.textMuted)),
                Text(value,
                    style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: onTap,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: AppColors.pureWhite,
              elevation: 0,
            ),
            child: Text(action),
          ),
        ],
      ),
    );
  }
}

/// Branded 404 Website Page for unknown routes.
class WebsiteNotFoundPage extends StatelessWidget {
  final String? requestedPath;

  const WebsiteNotFoundPage({super.key, this.requestedPath});

  @override
  Widget build(BuildContext context) {
    return WebsitePageShell(
      breadcrumbs: const [WebsiteBreadcrumbItem(label: 'Not Found')],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 88),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                const Text(
                  '404',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 64,
                    fontWeight: FontWeight.w900,
                    color: AppColors.brandPurple,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Page Not Found',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkCharcoal,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  requestedPath != null
                      ? 'We could not find "$requestedPath" on SALADOVA.'
                      : 'We could not find the page you requested.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14.5,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => Navigator.of(context)
                      .pushNamedAndRemoveUntil('/', (r) => false),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.coral,
                    foregroundColor: AppColors.pureWhite,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 28, vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Return to Homepage',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
