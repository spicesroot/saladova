import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../services/phone_auth_service.dart';
import 'otp_verification_screen.dart';

/// Minimal Pure White Phone Login screen with circular back outline,
/// heavy dark navy `Welcome Back` heading, underline `+91 | Enter mobile number`
/// input, and validation-aware coral `Send OTP` button.
class PhoneLoginScreen extends StatefulWidget {
  final PhoneAuthProvider? authProvider;

  const PhoneLoginScreen({
    super.key,
    this.authProvider,
  });

  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final FocusNode _phoneFocusNode = FocusNode();

  static const CountryDialCode _defaultCountry = CountryDialCode.india;
  late final PhoneAuthProvider _authProvider;
  String? _errorMessage;
  bool _isSending = false;

  bool get _isPhoneValid =>
      _authProvider.validatePhoneNumber(
        _defaultCountry,
        _phoneController.text,
      ) ==
      null;

  @override
  void initState() {
    super.initState();
    _authProvider = widget.authProvider ?? BackendPhoneAuthProvider();
    _phoneFocusNode.addListener(_handleFocusChange);
  }

  void _handleFocusChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _phoneFocusNode.removeListener(_handleFocusChange);
    _phoneController.dispose();
    _phoneFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submitPhone() async {
    if (_isSending) return;
    FocusScope.of(context).unfocus();

    final phone = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    final localValidation = _authProvider.validatePhoneNumber(
      _defaultCountry,
      phone,
    );
    if (localValidation != null) {
      setState(() => _errorMessage = localValidation);
      return;
    }

    setState(() {
      _isSending = true;
      _errorMessage = null;
    });

    final result = await _authProvider.sendOtp(
      country: _defaultCountry,
      phoneNumber: phone,
    );

    if (!mounted) return;
    setState(() => _isSending = false);

    if (!result.success) {
      setState(() {
        _errorMessage =
            result.errorMessage ?? 'Could not send OTP. Please try again.';
      });
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OtpVerificationScreen(
          authProvider: _authProvider,
          country: _defaultCountry,
          phoneNumber: phone,
        ),
      ),
    );
  }

  void _handleBack() {
    _phoneFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final hasError = _errorMessage != null;
    final isFocused = _phoneFocusNode.hasFocus;
    final canSubmit = _isPhoneValid && !_isSending;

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
                  // Top-left back arrow inside thin subtle circular outline
                  GestureDetector(
                    onTap: _handleBack,
                    behavior: HitTestBehavior.opaque,
                    child: Semantics(
                      button: true,
                      label: 'Back to onboarding',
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

                  const SizedBox(height: AppSpacing.space10),

                  // Large heavy single-line Poppins dark navy heading
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Welcome Back',
                      maxLines: 1,
                      softWrap: false,
                      style: AppTypography.display1.copyWith(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        height: 1.12,
                        color: AppColors.darkCharcoal,
                      ),
                    ),
                  ),

                  const SizedBox(height: AppSpacing.space2),

                  Text(
                    'Enter your mobile number to continue.',
                    style: AppTypography.bodyLarge.copyWith(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textMuted,
                    ),
                  ),

                  const SizedBox(height: AppSpacing.space10),

                  // Single-line underline mobile number input (+91  |  Enter mobile number)
                  Container(
                    padding: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: hasError
                              ? AppColors.coral
                              : isFocused
                                  ? AppColors.brandPurple
                                  : AppColors.borderSubtle,
                          width: isFocused || hasError ? 1.8 : 1.2,
                        ),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          _defaultCountry.dialCode,
                          style: AppTypography.heading2.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                        Container(
                          width: 1.2,
                          height: 22,
                          margin: const EdgeInsets.symmetric(horizontal: 14),
                          color: AppColors.borderSubtle,
                        ),
                        Expanded(
                          child: TextField(
                            controller: _phoneController,
                            focusNode: _phoneFocusNode,
                            enabled: !_isSending,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [
                              AutofillHints.telephoneNumberNational,
                            ],
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(
                                _defaultCountry.maxLength,
                              ),
                            ],
                            onChanged: (_) {
                              setState(() {
                                if (_errorMessage != null) {
                                  _errorMessage = null;
                                }
                              });
                            },
                            onSubmitted: (_) => _submitPhone(),
                            style: AppTypography.heading2.copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkCharcoal,
                              letterSpacing: 0.8,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Enter mobile number',
                              hintStyle: AppTypography.bodyLarge.copyWith(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFFA79FB5),
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              disabledBorder: InputBorder.none,
                              errorBorder: InputBorder.none,
                              filled: false,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (hasError) ...[
                    const SizedBox(height: AppSpacing.space2),
                    Text(
                      _errorMessage!,
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 12.5,
                        color: AppColors.coralDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],

                  const SizedBox(height: AppSpacing.space8),

                  // Prominent coral Send OTP CTA with validation-driven enabled/disabled state
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: canSubmit ? _submitPhone : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.coral,
                        foregroundColor: AppColors.pureWhite,
                        disabledBackgroundColor: const Color(0xFFFFC5B8),
                        disabledForegroundColor: AppColors.pureWhite,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _isSending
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
                              'Send OTP',
                              style: AppTypography.buttonText.copyWith(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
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
