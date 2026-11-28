import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';

class AdminLoginScreen extends StatefulWidget {
  final AdminSessionController session;

  const AdminLoginScreen({super.key, required this.session});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  bool _otpRequested = false;
  bool _isSubmitting = false;
  String? _normalizedPhone;
  String? _errorMessage;
  String? _infoMessage;
  String? _devOtpNotice;

  int _expirySecondsRemaining = 0;
  int _cooldownSecondsRemaining = 0;
  Timer? _countdownTimer;

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _startTimers({required int expirySeconds, required int cooldownSeconds}) {
    _countdownTimer?.cancel();
    setState(() {
      _expirySecondsRemaining = expirySeconds;
      _cooldownSecondsRemaining = cooldownSeconds;
    });
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_expirySecondsRemaining > 0) _expirySecondsRemaining--;
        if (_cooldownSecondsRemaining > 0) _cooldownSecondsRemaining--;
      });
      if (_expirySecondsRemaining == 0 && _cooldownSecondsRemaining == 0) {
        timer.cancel();
      }
    });
  }

  String _formatCountdown(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  String? _validateIndianMobile(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final local = digits.length == 12 && digits.startsWith('91')
        ? digits.substring(2)
        : (digits.length == 11 && digits.startsWith('0')
            ? digits.substring(1)
            : digits);
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(local)) {
      return 'Enter a valid 10-digit registered Indian mobile number.';
    }
    return null;
  }

  Future<void> _sendOtp() async {
    final rawPhone = _phoneController.text.trim();
    final validationError = _validateIndianMobile(rawPhone);
    if (validationError != null) {
      setState(() {
        _errorMessage = validationError;
        _infoMessage = null;
      });
      return;
    }

    widget.session.clearSessionNotice();
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _infoMessage = null;
      _devOtpNotice = null;
    });

    try {
      final res = await widget.session.apiClient.sendAdminOtp(rawPhone);
      if (!mounted) return;
      final phoneDisplay = (res['phone'] ?? rawPhone).toString();
      final expiresIn = (res['expiresInSeconds'] as num?)?.toInt() ?? 300;
      final cooldown = (res['cooldownSeconds'] as num?)?.toInt() ?? 30;
      final smsDelivered = res['smsDelivered'] == true;
      final devOtp = res['devOtp']?.toString();

      setState(() {
        _otpRequested = true;
        _normalizedPhone = phoneDisplay;
        _otpController.clear();
        _infoMessage = smsDelivered
            ? 'OTP dispatched via SMS to $phoneDisplay.'
            : (res['message']?.toString() ?? 'OTP challenge created.');
        _devOtpNotice = (!smsDelivered && devOtp != null && devOtp.isNotEmpty)
            ? 'SMS provider (Fast2SMS) not configured. Local dev OTP: $devOtp'
            : null;
      });
      _startTimers(expirySeconds: expiresIn, cooldownSeconds: cooldown);
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to request OTP: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _verifyAndSignIn() async {
    final phone = _normalizedPhone ?? _phoneController.text.trim();
    final otp = _otpController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
      setState(() => _errorMessage = 'Enter the 6-digit OTP.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final res = await widget.session.apiClient.verifyAdminOtp(phone, otp);
      await widget.session.completeOtpSignIn(res);
      _countdownTimer?.cancel();
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Verification failed: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _resetToPhoneEntry() {
    _countdownTimer?.cancel();
    setState(() {
      _otpRequested = false;
      _otpController.clear();
      _errorMessage = null;
      _infoMessage = null;
      _devOtpNotice = null;
      _expirySecondsRemaining = 0;
      _cooldownSecondsRemaining = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sessionNotice = widget.session.sessionNotice;

    return Scaffold(
      backgroundColor: const Color(0xFFFAF8FC),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.space6),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: AppColors.pureWhite,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.borderSubtle),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1427033F),
                    blurRadius: 32,
                    offset: Offset(0, 14),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.brandPurple,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'SALADOVA',
                          style: TextStyle(
                            color: AppColors.pureWhite,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.electricLime,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'ADMIN',
                          style: TextStyle(
                            color: AppColors.brandPurple,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    _otpRequested ? 'Verify Admin OTP' : 'Admin Sign In',
                    textAlign: TextAlign.center,
                    style: AppTypography.heading2.copyWith(
                      color: AppColors.darkCharcoal,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _otpRequested
                        ? 'Enter the 6-digit OTP sent to ${_normalizedPhone ?? _phoneController.text.trim()}.'
                        : 'Sign in with your pre-authorised mobile number via OTP.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (sessionNotice != null) ...[
                    _noticeBox(
                      message: sessionNotice,
                      background: const Color(0xFFFFF7ED),
                      border: const Color(0xFFFED7AA),
                      foreground: const Color(0xFF9A3412),
                      icon: Icons.info_outline,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_errorMessage != null) ...[
                    _noticeBox(
                      message: _errorMessage!,
                      background: const Color(0xFFFEF2F2),
                      border: const Color(0xFFFECACA),
                      foreground: const Color(0xFF991B1B),
                      icon: Icons.error_outline,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_infoMessage != null) ...[
                    _noticeBox(
                      message: _infoMessage!,
                      background: const Color(0xFFF0FDF4),
                      border: const Color(0xFFBBF7D0),
                      foreground: const Color(0xFF166534),
                      icon: Icons.check_circle_outline,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_devOtpNotice != null) ...[
                    _noticeBox(
                      message: _devOtpNotice!,
                      background: const Color(0xFFFFFBEB),
                      border: const Color(0xFFFDE68A),
                      foreground: const Color(0xFF92400E),
                      icon: Icons.developer_mode,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (!_otpRequested) ...[
                    const Text(
                      'Registered Mobile Number',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: AppColors.darkCharcoal,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      enabled: !_isSubmitting,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d+\s-]')),
                        LengthLimitingTextInputFormatter(14),
                      ],
                      onSubmitted: (_) => _sendOtp(),
                      decoration: InputDecoration(
                        prefixText: '+91 ',
                        prefixStyle: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.brandPurple,
                        ),
                        hintText: '9876540000',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: AppColors.brandPurple,
                            width: 1.6,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _isSubmitting ? null : _sendOtp,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.brandPurple,
                          foregroundColor: AppColors.pureWhite,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'SEND OTP',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                ),
                              ),
                      ),
                    ),
                  ] else ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '6-Digit OTP',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                        Text(
                          _expirySecondsRemaining > 0
                              ? 'Expires in ${_formatCountdown(_expirySecondsRemaining)}'
                              : 'OTP expired',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _expirySecondsRemaining > 0
                                ? AppColors.brandPurple
                                : AppColors.coral,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _otpController,
                      keyboardType: TextInputType.number,
                      enabled: !_isSubmitting,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 8,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      onSubmitted: (_) => _verifyAndSignIn(),
                      decoration: InputDecoration(
                        hintText: '••••••',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: AppColors.brandPurple,
                            width: 1.6,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _isSubmitting ? null : _verifyAndSignIn,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.brandPurple,
                          foregroundColor: AppColors.pureWhite,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'VERIFY & SIGN IN',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: _isSubmitting ? null : _resetToPhoneEntry,
                          child: const Text('Change Number'),
                        ),
                        TextButton(
                          onPressed: (_isSubmitting || _cooldownSecondsRemaining > 0)
                              ? null
                              : _sendOtp,
                          child: Text(
                            _cooldownSecondsRemaining > 0
                                ? 'Resend in ${_cooldownSecondsRemaining}s'
                                : 'Resend OTP',
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: AppColors.borderSubtle),
                  const SizedBox(height: 14),
                  const Text(
                    'Access restricted to active Owner/Admin & Staff mobile accounts.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _noticeBox({
    required String message,
    required Color background,
    required Color border,
    required Color foreground,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                color: foreground,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
