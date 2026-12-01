import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';

enum _AdminAuthTab { passwordMfa, otp }

enum _PasswordMfaStep { credentials, verifyTotp, enrollQr, recoveryBackup }

class AdminLoginScreen extends StatefulWidget {
  final AdminSessionController session;

  const AdminLoginScreen({super.key, required this.session});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  // Password + TOTP MFA controllers
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  final _totpController = TextEditingController();

  // OTP controllers (preserved for Preview QA OTP / SMS OTP)
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  _AdminAuthTab _authTab = _AdminAuthTab.passwordMfa;
  _PasswordMfaStep _mfaStep = _PasswordMfaStep.credentials;
  bool _obscurePassword = true;

  String? _mfaToken;
  String? _otpauthUri;
  String? _manualSecret;
  List<String> _recoveryCodes = const [];
  Map<String, dynamic>? _pendingSessionPayload;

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
    _identifierController.dispose();
    _passwordController.dispose();
    _totpController.dispose();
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

  // ---------------------------------------------------------------------------
  // PASSWORD + TOTP MFA FLOW
  // ---------------------------------------------------------------------------

  Future<void> _submitPasswordLogin() async {
    final identifier = _identifierController.text.trim();
    final password = _passwordController.text;
    if (identifier.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = 'Enter your registered email or mobile number and password.';
      });
      return;
    }

    widget.session.clearSessionNotice();
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      final res =
          await widget.session.apiClient.loginAdminWithPassword(identifier, password);
      if (!mounted) return;
      final token = res['mfaToken']?.toString();
      final mfaEnrolled = res['mfaEnrolled'] == true;
      if (token == null || token.isEmpty) {
        setState(() => _errorMessage = 'Unexpected MFA challenge response.');
        return;
      }

      if (mfaEnrolled) {
        setState(() {
          _mfaToken = token;
          _mfaStep = _PasswordMfaStep.verifyTotp;
          _totpController.clear();
          _infoMessage =
              'Password verified. Enter your 6-digit authenticator code or recovery code.';
        });
      } else {
        final setup = await widget.session.apiClient.startAdminMfaSetup(token);
        if (!mounted) return;
        setState(() {
          _mfaToken = token;
          _otpauthUri = setup['otpauthUri']?.toString();
          _manualSecret = setup['secret']?.toString();
          _mfaStep = _PasswordMfaStep.enrollQr;
          _totpController.clear();
          _infoMessage =
              'Scan the QR code in your authenticator app and enter the 6-digit code to enable MFA.';
        });
      }
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Sign-in failed: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _submitMfaVerify() async {
    final token = _mfaToken;
    final code = _totpController.text.trim();
    if (token == null || code.isEmpty) {
      setState(() => _errorMessage = 'Enter your 6-digit authenticator or recovery code.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final res = await widget.session.apiClient.verifyAdminMfa(token, code);
      await widget.session.completeOtpSignIn(res);
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'MFA verification failed: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _submitMfaSetupConfirm() async {
    final token = _mfaToken;
    final code = _totpController.text.trim();
    if (token == null || !RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _errorMessage = 'Enter the 6-digit code from your authenticator app.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final res = await widget.session.apiClient.confirmAdminMfaSetup(token, code);
      if (!mounted) return;
      final codes = (res['recoveryCodes'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList();
      setState(() {
        _recoveryCodes = codes;
        _pendingSessionPayload = res;
        _mfaStep = _PasswordMfaStep.recoveryBackup;
        _infoMessage =
            'MFA enabled! Save these single-use recovery codes securely before continuing.';
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'MFA setup failed: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _finishRecoveryAndEnterDashboard() async {
    final payload = _pendingSessionPayload;
    if (payload == null) return;
    await widget.session.completeOtpSignIn(payload);
  }

  void _resetPasswordMfaFlow() {
    setState(() {
      _mfaStep = _PasswordMfaStep.credentials;
      _mfaToken = null;
      _otpauthUri = null;
      _manualSecret = null;
      _recoveryCodes = const [];
      _pendingSessionPayload = null;
      _totpController.clear();
      _errorMessage = null;
      _infoMessage = null;
    });
  }

  // ---------------------------------------------------------------------------
  // MOBILE OTP FLOW (Preview QA OTP / SMS OTP)
  // ---------------------------------------------------------------------------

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

    String heading = 'Admin Sign In';
    String subtitle = 'Sign in with your registered Admin email or mobile number and password.';
    if (_authTab == _AdminAuthTab.passwordMfa) {
      if (_mfaStep == _PasswordMfaStep.verifyTotp) {
        heading = 'Two-Factor Verification';
        subtitle = 'Enter the 6-digit code from your authenticator app or a recovery code.';
      } else if (_mfaStep == _PasswordMfaStep.enrollQr) {
        heading = 'Set Up Authenticator MFA';
        subtitle = 'Scan this QR code with Google Authenticator, 1Password, or Authy.';
      } else if (_mfaStep == _PasswordMfaStep.recoveryBackup) {
        heading = 'Save Recovery Codes';
        subtitle = 'Store these 8 single-use codes in a safe place for emergency access.';
      }
    } else {
      heading = _otpRequested ? 'Verify Admin OTP' : 'Admin OTP Sign In';
      subtitle = _otpRequested
          ? 'Enter the 6-digit OTP sent to ${_normalizedPhone ?? _phoneController.text.trim()}.'
          : 'Sign in with your pre-authorised mobile number via OTP (Preview / SMS).';
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFAF8FC),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.space6),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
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
                  const SizedBox(height: 20),
                  // Auth mode switcher
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3EFF8),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _modeTabButton(
                            label: 'Password + MFA',
                            selected: _authTab == _AdminAuthTab.passwordMfa,
                            onTap: _isSubmitting
                                ? null
                                : () {
                                    setState(() {
                                      _authTab = _AdminAuthTab.passwordMfa;
                                      _errorMessage = null;
                                      _infoMessage = null;
                                    });
                                  },
                          ),
                        ),
                        Expanded(
                          child: _modeTabButton(
                            label: 'Mobile OTP',
                            selected: _authTab == _AdminAuthTab.otp,
                            onTap: _isSubmitting
                                ? null
                                : () {
                                    setState(() {
                                      _authTab = _AdminAuthTab.otp;
                                      _errorMessage = null;
                                      _infoMessage = null;
                                    });
                                  },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    heading,
                    textAlign: TextAlign.center,
                    style: AppTypography.heading2.copyWith(
                      color: AppColors.darkCharcoal,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (sessionNotice != null) ...[
                    _noticeBox(
                      message: sessionNotice,
                      background: const Color(0xFFFFF7ED),
                      border: const Color(0xFFFED7AA),
                      foreground: const Color(0xFF9A3412),
                      icon: Icons.info_outline,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (_errorMessage != null) ...[
                    _noticeBox(
                      message: _errorMessage!,
                      background: const Color(0xFFFEF2F2),
                      border: const Color(0xFFFECACA),
                      foreground: const Color(0xFF991B1B),
                      icon: Icons.error_outline,
                    ),
                    const SizedBox(height: 14),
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
                    const SizedBox(height: 14),
                  ],
                  if (_authTab == _AdminAuthTab.passwordMfa)
                    ..._buildPasswordMfaBody()
                  else
                    ..._buildOtpBody(),
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: AppColors.borderSubtle),
                  const SizedBox(height: 14),
                  const Text(
                    'Access restricted to active Owner/Admin & Staff accounts.',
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

  List<Widget> _buildPasswordMfaBody() {
    switch (_mfaStep) {
      case _PasswordMfaStep.credentials:
        return [
          const Text(
            'Email or Mobile Number',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: AppColors.darkCharcoal,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _identifierController,
            enabled: !_isSubmitting,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              hintText: 'admin@saladova.com or 9876540000',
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
          const SizedBox(height: 16),
          const Text(
            'Password',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: AppColors.darkCharcoal,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _passwordController,
            enabled: !_isSubmitting,
            obscureText: _obscurePassword,
            onSubmitted: (_) => _submitPasswordLogin(),
            decoration: InputDecoration(
              hintText: 'Enter your password',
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
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility_off : Icons.visibility,
                  size: 18,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _submitPasswordLogin,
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
                        strokeWidth: 2.2,
                        color: AppColors.pureWhite,
                      ),
                    )
                  : const Text(
                      'CONTINUE',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
            ),
          ),
        ];

      case _PasswordMfaStep.verifyTotp:
        return [
          const Text(
            'Authenticator Code (6 digits) or Recovery Code',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: AppColors.darkCharcoal,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _totpController,
            enabled: !_isSubmitting,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: 4,
            ),
            onSubmitted: (_) => _submitMfaVerify(),
            decoration: InputDecoration(
              hintText: '000000',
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
          const SizedBox(height: 18),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _submitMfaVerify,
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
                        strokeWidth: 2.2,
                        color: AppColors.pureWhite,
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
          const SizedBox(height: 10),
          TextButton(
            onPressed: _isSubmitting ? null : _resetPasswordMfaFlow,
            child: const Text('Back to Password Login'),
          ),
        ];

      case _PasswordMfaStep.enrollQr:
        return [
          if (_otpauthUri != null)
            Center(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: QrImageView(
                  data: _otpauthUri!,
                  version: QrVersions.auto,
                  size: 180,
                ),
              ),
            ),
          if (_manualSecret != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F7FA),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Column(
                children: [
                  const Text(
                    'Manual Setup Key',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    _manualSecret!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          const Text(
            'Enter 6-Digit Authenticator Code to Confirm',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: AppColors.darkCharcoal,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _totpController,
            enabled: !_isSubmitting,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            onSubmitted: (_) => _submitMfaSetupConfirm(),
            decoration: InputDecoration(
              hintText: '000000',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _submitMfaSetupConfirm,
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
                        strokeWidth: 2.2,
                        color: AppColors.pureWhite,
                      ),
                    )
                  : const Text(
                      'CONFIRM & ENABLE MFA',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: _isSubmitting ? null : _resetPasswordMfaFlow,
            child: const Text('Cancel'),
          ),
        ];

      case _PasswordMfaStep.recoveryBackup:
        return [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F7FA),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              children: _recoveryCodes
                  .map(
                    (c) => SelectableText(
                      c,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _recoveryCodes.join('\n')));
              setState(() => _infoMessage = 'Recovery codes copied to clipboard.');
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copy Recovery Codes'),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _finishRecoveryAndEnterDashboard,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandPurple,
                foregroundColor: AppColors.pureWhite,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'I SAVED MY CODES — CONTINUE',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ),
        ];
    }
  }

  List<Widget> _buildOtpBody() {
    if (!_otpRequested) {
      return [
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
                      strokeWidth: 2.2,
                      color: AppColors.pureWhite,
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
      ];
    }

    return [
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
                : 'OTP Expired',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _expirySecondsRemaining > 0
                  ? AppColors.brandPurple
                  : const Color(0xFF991B1B),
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
          fontWeight: FontWeight.w700,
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
                    strokeWidth: 2.2,
                    color: AppColors.pureWhite,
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
    ];
  }

  Widget _modeTabButton({
    required String label,
    required bool selected,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.pureWhite : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x10000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.brandPurple : AppColors.textMuted,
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
