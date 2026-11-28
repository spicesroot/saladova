import 'package:flutter/foundation.dart';
import 'package:saladova_core/saladova_core.dart';
import 'customer_session_service.dart';

/// Supported country dialing metadata for phone login.
class CountryDialCode {
  final String isoCode;
  final String name;
  final String dialCode;
  final String flagEmoji;
  final int minLength;
  final int maxLength;
  final String sampleHint;

  const CountryDialCode({
    required this.isoCode,
    required this.name,
    required this.dialCode,
    required this.flagEmoji,
    required this.minLength,
    required this.maxLength,
    required this.sampleHint,
  });

  static const CountryDialCode india = CountryDialCode(
    isoCode: 'IN',
    name: 'India',
    dialCode: '+91',
    flagEmoji: '🇮🇳',
    minLength: 10,
    maxLength: 10,
    sampleHint: '9876543210',
  );

  static const List<CountryDialCode> supported = [
    india,
    CountryDialCode(
      isoCode: 'AE',
      name: 'United Arab Emirates',
      dialCode: '+971',
      flagEmoji: '🇦🇪',
      minLength: 9,
      maxLength: 9,
      sampleHint: '501234567',
    ),
    CountryDialCode(
      isoCode: 'US',
      name: 'United States',
      dialCode: '+1',
      flagEmoji: '🇺🇸',
      minLength: 10,
      maxLength: 10,
      sampleHint: '4155550199',
    ),
    CountryDialCode(
      isoCode: 'GB',
      name: 'United Kingdom',
      dialCode: '+44',
      flagEmoji: '🇬🇧',
      minLength: 10,
      maxLength: 10,
      sampleHint: '7700900123',
    ),
    CountryDialCode(
      isoCode: 'SG',
      name: 'Singapore',
      dialCode: '+65',
      flagEmoji: '🇸🇬',
      minLength: 8,
      maxLength: 8,
      sampleHint: '81234567',
    ),
  ];
}

class OtpSendResult {
  final bool success;
  final String? errorMessage;

  const OtpSendResult({
    required this.success,
    this.errorMessage,
  });
}

class OtpVerifyResult {
  final bool success;
  final String? errorMessage;
  final String? authenticatedPhone;

  const OtpVerifyResult({
    required this.success,
    this.errorMessage,
    this.authenticatedPhone,
  });
}

/// Abstract authentication contract so a real SMS OTP provider can replace
/// local verification later without modifying the login or OTP UI screens.
abstract class PhoneAuthProvider {
  bool get isDevOtpMode;

  /// Returns a temporary OTP hint exclusively in development/debug builds.
  String? get devTestOtpHint;

  String? validatePhoneNumber(CountryDialCode country, String rawInput);

  Future<OtpSendResult> sendOtp({
    required CountryDialCode country,
    required String phoneNumber,
  });

  Future<OtpVerifyResult> verifyOtp({
    required CountryDialCode country,
    required String phoneNumber,
    required String otp,
  });
}

/// Isolated local/development phone OTP configuration.
///
/// Temporary OTP (`123456`) is confined to this class and only exposed in
/// debug mode (`kDebugMode`). Release builds must plug in a production SMS provider.
class LocalDevPhoneAuthProvider implements PhoneAuthProvider {
  static const String _devFixedOtp = '123456';

  final Duration simulatedLatency;

  const LocalDevPhoneAuthProvider({
    this.simulatedLatency = const Duration(milliseconds: 250),
  });

  @override
  bool get isDevOtpMode => kDebugMode;

  @override
  String? get devTestOtpHint => kDebugMode ? _devFixedOtp : null;

  @override
  String? validatePhoneNumber(CountryDialCode country, String rawInput) {
    final digits = rawInput.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      return 'Please enter your mobile number.';
    }
    if (digits.length < country.minLength || digits.length > country.maxLength) {
      return country.minLength == country.maxLength
          ? 'Enter a valid ${country.maxLength}-digit mobile number.'
          : 'Enter a valid ${country.minLength}-${country.maxLength} digit mobile number.';
    }
    if (RegExp(r'^0+$').hasMatch(digits)) {
      return 'Enter a valid mobile number.';
    }
    return null;
  }

  @override
  Future<OtpSendResult> sendOtp({
    required CountryDialCode country,
    required String phoneNumber,
  }) async {
    final validationError = validatePhoneNumber(country, phoneNumber);
    if (validationError != null) {
      return OtpSendResult(success: false, errorMessage: validationError);
    }
    if (simulatedLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLatency);
    }
    if (!kDebugMode) {
      return const OtpSendResult(
        success: false,
        errorMessage: 'SMS verification provider is not configured for production builds.',
      );
    }
    return const OtpSendResult(success: true);
  }

  @override
  Future<OtpVerifyResult> verifyOtp({
    required CountryDialCode country,
    required String phoneNumber,
    required String otp,
  }) async {
    final sanitizedOtp = otp.trim();
    if (sanitizedOtp.length != 6 || !RegExp(r'^\d{6}$').hasMatch(sanitizedOtp)) {
      return const OtpVerifyResult(
        success: false,
        errorMessage: 'Please enter the 6-digit verification code.',
      );
    }
    if (simulatedLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLatency);
    }
    if (!kDebugMode) {
      return const OtpVerifyResult(
        success: false,
        errorMessage: 'SMS verification provider is not configured for production builds.',
      );
    }
    if (sanitizedOtp != _devFixedOtp) {
      return const OtpVerifyResult(
        success: false,
        errorMessage: 'Invalid verification code. Please check and try again.',
      );
    }
    return OtpVerifyResult(
      success: true,
      authenticatedPhone: '${country.dialCode} ${phoneNumber.trim()}',
    );
  }
}

/// Real backend-integrated OTP provider connected to `/api/v1/auth/customer/*`
/// and persisting JWT tokens + CustomerProfile in [CustomerSessionManager].
///
/// Preserves development OTP compatibility (`123456` or backend `devOtp` in debug mode).
class BackendPhoneAuthProvider implements PhoneAuthProvider {
  final CustomerSessionManager sessionManager;
  String? _lastBackendDevOtp;

  BackendPhoneAuthProvider({CustomerSessionManager? sessionManager})
      : sessionManager = sessionManager ?? CustomerSessionManager.instance;

  String _formatPhone(CountryDialCode country, String rawInput) {
    final digits = rawInput.replaceAll(RegExp(r'\D'), '');
    return '${country.dialCode}$digits';
  }

  @override
  bool get isDevOtpMode => kDebugMode;

  @override
  String? get devTestOtpHint =>
      kDebugMode ? (_lastBackendDevOtp ?? '123456') : null;

  @override
  String? validatePhoneNumber(CountryDialCode country, String rawInput) {
    return const LocalDevPhoneAuthProvider().validatePhoneNumber(country, rawInput);
  }

  @override
  Future<OtpSendResult> sendOtp({
    required CountryDialCode country,
    required String phoneNumber,
  }) async {
    final validationError = validatePhoneNumber(country, phoneNumber);
    if (validationError != null) {
      return OtpSendResult(success: false, errorMessage: validationError);
    }

    try {
      final formattedPhone = _formatPhone(country, phoneNumber);
      final res = await sessionManager.apiClient.sendOtp(formattedPhone);
      _lastBackendDevOtp = res['devOtp']?.toString();
      return const OtpSendResult(success: true);
    } on SaladovaApiException catch (e) {
      return OtpSendResult(success: false, errorMessage: e.message);
    } catch (_) {
      return const OtpSendResult(
        success: false,
        errorMessage: 'Unable to reach SALADOVA authentication service. Please retry.',
      );
    }
  }

  @override
  Future<OtpVerifyResult> verifyOtp({
    required CountryDialCode country,
    required String phoneNumber,
    required String otp,
  }) async {
    final sanitizedOtp = otp.trim();
    if (sanitizedOtp.length != 6 || !RegExp(r'^\d{6}$').hasMatch(sanitizedOtp)) {
      return const OtpVerifyResult(
        success: false,
        errorMessage: 'Please enter the 6-digit verification code.',
      );
    }

    try {
      final formattedPhone = _formatPhone(country, phoneNumber);
      final res = await sessionManager.apiClient.verifyOtp(
        formattedPhone,
        sanitizedOtp,
      );
      await sessionManager.persistAuthResponse(res);
      return OtpVerifyResult(
        success: true,
        authenticatedPhone: '${country.dialCode} ${phoneNumber.trim()}',
      );
    } on SaladovaApiException catch (e) {
      return OtpVerifyResult(success: false, errorMessage: e.message);
    } catch (_) {
      return const OtpVerifyResult(
        success: false,
        errorMessage: 'Unable to verify OTP right now. Please try again.',
      );
    }
  }
}
