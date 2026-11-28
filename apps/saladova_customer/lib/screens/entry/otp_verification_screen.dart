import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../main.dart';
import '../../services/phone_auth_service.dart';

/// Minimal Pure White 6-digit OTP verification screen visually consistent with
/// PhoneLoginScreen (underline digit slots, countdown resend, coral VERIFY OTP).
class OtpVerificationScreen extends StatefulWidget {
  final PhoneAuthProvider authProvider;
  final CountryDialCode country;
  final String phoneNumber;
  final int initialCountdownSeconds;

  const OtpVerificationScreen({
    super.key,
    required this.authProvider,
    required this.country,
    required this.phoneNumber,
    this.initialCountdownSeconds = 30,
  });

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  final TextEditingController _otpController = TextEditingController();
  final FocusNode _otpFocusNode = FocusNode();

  Timer? _countdownTimer;
  Timer? _successNavTimer;
  late int _secondsRemaining;
  bool _isVerifying = false;
  bool _isResending = false;
  bool _isVerified = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _secondsRemaining = widget.initialCountdownSeconds;
    _otpFocusNode.addListener(_handleFocusChange);
    _startCountdown();
  }

  void _handleFocusChange() {
    if (mounted) setState(() {});
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    if (_secondsRemaining <= 0) return;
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

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _successNavTimer?.cancel();
    _otpFocusNode.removeListener(_handleFocusChange);
    _otpController.dispose();
    _otpFocusNode.dispose();
    super.dispose();
  }

  void _handleBack() {
    if (_isVerifying || _isVerified) return;
    _otpFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    Navigator.of(context).maybePop();
  }

  Future<void> _handleResendOtp() async {
    if (_secondsRemaining > 0 || _isResending || _isVerifying || _isVerified) {
      return;
    }
    setState(() {
      _isResending = true;
      _errorMessage = null;
    });

    final result = await widget.authProvider.sendOtp(
      country: widget.country,
      phoneNumber: widget.phoneNumber,
    );

    if (!mounted) return;
    setState(() => _isResending = false);

    if (!result.success) {
      setState(() {
        _errorMessage = result.errorMessage ?? 'Unable to resend OTP.';
      });
      return;
    }

    _otpController.clear();
    setState(() {
      _secondsRemaining = widget.initialCountdownSeconds;
    });
    _startCountdown();
    _otpFocusNode.requestFocus();
  }

  Future<void> _verifyOtp() async {
    if (_isVerifying || _isVerified) return;
    FocusScope.of(context).unfocus();

    final code = _otpController.text.trim();
    if (code.length != 6) {
      setState(() {
        _errorMessage = 'Please enter the 6-digit verification code.';
      });
      return;
    }

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    final result = await widget.authProvider.verifyOtp(
      country: widget.country,
      phoneNumber: widget.phoneNumber,
      otp: code,
    );

    if (!mounted) return;
    if (!result.success) {
      setState(() {
        _isVerifying = false;
        _errorMessage = result.errorMessage ?? 'Invalid verification code.';
      });
      return;
    }

    setState(() {
      _isVerifying = false;
      _isVerified = true;
      _errorMessage = null;
    });

    _successNavTimer = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => const MainLayoutScreen(),
        ),
        (route) => false,
      );
    });
  }

  String _formatCountdown(int seconds) {
    final secs = seconds.clamp(0, 99).toString().padLeft(2, '0');
    return '00:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final hasError = _errorMessage != null;
    final otpText = _otpController.text;
    final canVerify = otpText.trim().length == 6 && !_isVerifying && !_isVerified;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          FocusManager.instance.primaryFocus?.unfocus();
          SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: AppColors.pureWhite,
          resizeToAvoidBottomInset: true,
          body: GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            behavior: HitTestBehavior.translucent,
            child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.space6,
                    AppSpacing.space4,
                    AppSpacing.space6,
                    AppSpacing.space6,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Minimal back button matching PhoneLoginScreen
                      GestureDetector(
                        onTap: _handleBack,
                        behavior: HitTestBehavior.opaque,
                        child: Semantics(
                          button: true,
                          label: 'Edit phone number',
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.borderSubtle,
                                width: 1.2,
                              ),
                            ),
                            child: const Icon(
                              Icons.arrow_back_rounded,
                              size: 20,
                              color: AppColors.darkCharcoal,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: AppSpacing.space8),

                      // Bold Poppins VERIFY OTP heading
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'VERIFY OTP',
                          maxLines: 1,
                          softWrap: false,
                          style: AppTypography.display1.copyWith(
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            height: 1.1,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                      ),

                      const SizedBox(height: AppSpacing.space4),

                      Text(
                        'Welcome Back!',
                        style: AppTypography.heading2.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Enter the 6-digit verification code sent to your mobile number.',
                        style: AppTypography.bodyBase.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textMuted,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.space2),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          Text(
                            '${widget.country.dialCode} ${widget.phoneNumber}',
                            style: AppTypography.bodyLarge.copyWith(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkCharcoal,
                            ),
                          ),
                          InkWell(
                            onTap: _isVerifying || _isVerified
                                ? null
                                : _handleBack,
                            borderRadius: BorderRadius.circular(4),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 2,
                              ),
                              child: Text(
                                'Change Number',
                                style: AppTypography.bodySmall.copyWith(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.coral,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: AppSpacing.space8),

                      // Clean minimal 6-position underline OTP input
                      GestureDetector(
                        onTap: () => _otpFocusNode.requestFocus(),
                        behavior: HitTestBehavior.opaque,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Row(
                              children: List.generate(6, (index) {
                                final char =
                                    index < otpText.length ? otpText[index] : '';
                                final isFocusedSlot = !_isVerified &&
                                    _otpFocusNode.hasFocus &&
                                    (index == otpText.length ||
                                        (otpText.length == 6 && index == 5));
                                final underlineColor = _isVerified
                                    ? AppColors.success
                                    : hasError
                                        ? AppColors.coral
                                        : isFocusedSlot
                                            ? AppColors.brandPurple
                                            : char.isNotEmpty
                                                ? AppColors.darkCharcoal
                                                : AppColors.borderSubtle;

                                return Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      right: index == 5 ? 0 : 10,
                                    ),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 140),
                                      height: 52,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        border: Border(
                                          bottom: BorderSide(
                                            color: underlineColor,
                                            width: isFocusedSlot ||
                                                    hasError ||
                                                    _isVerified
                                                ? 2.2
                                                : 1.4,
                                          ),
                                        ),
                                      ),
                                      child: char.isNotEmpty
                                          ? Text(
                                              char,
                                              style: AppTypography.heading1
                                                  .copyWith(
                                                fontSize: 24,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.darkCharcoal,
                                              ),
                                            )
                                          : (isFocusedSlot
                                              ? Container(
                                                  width: 2,
                                                  height: 24,
                                                  color: AppColors.brandPurple,
                                                )
                                              : const SizedBox.shrink()),
                                    ),
                                  ),
                                );
                              }),
                            ),
                            Positioned.fill(
                              child: Opacity(
                                opacity: 0.0,
                                child: TextField(
                                  controller: _otpController,
                                  focusNode: _otpFocusNode,
                                  autofocus: true,
                                  enabled: !_isVerifying && !_isVerified,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: const [
                                    AutofillHints.oneTimeCode,
                                  ],
                                  enableInteractiveSelection: false,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(6),
                                  ],
                                  onChanged: (_) {
                                    setState(() => _errorMessage = null);
                                  },
                                  onSubmitted: (_) => _verifyOtp(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (hasError) ...[
                        const SizedBox(height: AppSpacing.space3),
                        Text(
                          _errorMessage!,
                          style: AppTypography.bodySmall.copyWith(
                            fontSize: 12.5,
                            color: AppColors.coralDark,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],

                      if (_isVerified) ...[
                        const SizedBox(height: AppSpacing.space3),
                        Row(
                          children: [
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 17,
                              color: AppColors.success,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Verified! Opening SALADOVA...',
                                style: AppTypography.bodySmall.copyWith(
                                  color: AppColors.darkCharcoal,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],

                      const SizedBox(height: AppSpacing.space5),

                      // Didn't receive the code? Resend OTP + countdown
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Text(
                            "Didn't receive the code?",
                            style: AppTypography.bodySmall.copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textMuted,
                            ),
                          ),
                          GestureDetector(
                            onTap: _secondsRemaining == 0 &&
                                    !_isResending &&
                                    !_isVerified
                                ? _handleResendOtp
                                : null,
                            behavior: HitTestBehavior.opaque,
                            child: Text(
                              _isResending
                                  ? 'Sending...'
                                  : _secondsRemaining > 0
                                      ? 'Resend OTP (${_formatCountdown(_secondsRemaining)})'
                                      : 'Resend OTP',
                              style: AppTypography.bodySmall.copyWith(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: _secondsRemaining == 0 && !_isVerified
                                    ? AppColors.coral
                                    : AppColors.textMuted,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: AppSpacing.space6),

                      // Prominent VERIFY OTP button matching PhoneLoginScreen CTA proportions
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          onPressed: canVerify ? _verifyOtp : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isVerified
                                ? AppColors.success
                                : AppColors.coral,
                            foregroundColor: AppColors.pureWhite,
                            disabledBackgroundColor: _isVerified
                                ? AppColors.success
                                : const Color(0xFFFFC5B8),
                            disabledForegroundColor: AppColors.pureWhite,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _isVerifying
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      AppColors.pureWhite,
                                    ),
                                  ),
                                )
                              : Text(
                                  _isVerified ? 'VERIFIED' : 'VERIFY OTP',
                                  style: AppTypography.buttonText.copyWith(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.4,
                                    color: AppColors.pureWhite,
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
          ),
        ),
      ),
    );
  }
}
