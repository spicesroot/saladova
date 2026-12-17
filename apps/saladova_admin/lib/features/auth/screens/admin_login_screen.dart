import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';

enum _LoginStep { credentials, verifyTotp }

class AdminLoginScreen extends StatefulWidget {
  final AdminSessionController session;

  const AdminLoginScreen({super.key, required this.session});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _totpController = TextEditingController();

  _LoginStep _step = _LoginStep.credentials;
  bool _obscurePassword = true;
  bool _isSubmitting = false;

  String? _mfaToken;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _totpController.dispose();
    super.dispose();
  }

  bool _isValidEmail(String raw) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(raw.trim());
  }

  Future<void> _submitEmailPasswordLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (!_isValidEmail(email)) {
      setState(() {
        _errorMessage = 'Enter a valid registered Admin email address.';
        _infoMessage = null;
      });
      return;
    }
    if (password.isEmpty) {
      setState(() {
        _errorMessage = 'Enter your Admin password.';
        _infoMessage = null;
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
          await widget.session.apiClient.loginAdminWithPassword(email, password);
      if (!mounted) return;

      if (res['mfaRequired'] == true) {
        final token = res['mfaToken']?.toString();
        if (token == null || token.isEmpty) {
          setState(() => _errorMessage = 'Unexpected MFA challenge response.');
          return;
        }
        setState(() {
          _mfaToken = token;
          _step = _LoginStep.verifyTotp;
          _totpController.clear();
          _infoMessage =
              'Password verified. Enter your 6-digit authenticator code or recovery code.';
        });
        return;
      }

      await widget.session.completeOtpSignIn(res);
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
      setState(
        () => _errorMessage = 'Enter your 6-digit authenticator or recovery code.',
      );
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

  void _backToCredentials() {
    setState(() {
      _step = _LoginStep.credentials;
      _mfaToken = null;
      _totpController.clear();
      _errorMessage = null;
      _infoMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sessionNotice = widget.session.sessionNotice;

    final heading = _step == _LoginStep.verifyTotp
        ? 'Two-Factor Verification'
        : 'Admin Sign In';
    final subtitle = _step == _LoginStep.verifyTotp
        ? 'Enter the 6-digit code from your authenticator app or a recovery code.'
        : 'Sign in with your registered Admin email address and password.';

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
                          'COMMERCE ADMIN',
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
                  const SizedBox(height: 22),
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
                    const SizedBox(height: 14),
                  ],
                  if (_step == _LoginStep.credentials)
                    ..._buildCredentialsForm()
                  else
                    ..._buildTotpForm(),
                  const SizedBox(height: 16),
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

  List<Widget> _buildCredentialsForm() {
    return [
      const Text(
        'Registered Admin Email',
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 13,
          color: AppColors.darkCharcoal,
        ),
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _emailController,
        enabled: !_isSubmitting,
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        decoration: InputDecoration(
          hintText: 'admin@saladova.com',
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
        autofillHints: const [AutofillHints.password],
        onSubmitted: (_) => _submitEmailPasswordLogin(),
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
          onPressed: _isSubmitting ? null : _submitEmailPasswordLogin,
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
                  'SIGN IN',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
        ),
      ),
    ];
  }

  List<Widget> _buildTotpForm() {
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
        onPressed: _isSubmitting ? null : _backToCredentials,
        child: const Text('Back to Email Sign In'),
      ),
    ];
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
