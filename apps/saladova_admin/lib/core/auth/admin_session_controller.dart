import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../api/admin_api_client.dart';
import 'admin_role.dart';
import 'admin_user.dart';

class AdminSessionController extends ChangeNotifier {
  static const _accessKey = 'saladova_admin_access_token_v1';
  static const _refreshKey = 'saladova_admin_refresh_token_v1';
  static const _userKey = 'saladova_admin_user_v1';

  final AdminApiClient apiClient;
  final FlutterSecureStorage _storage;

  bool _isBootstrapping = true;
  AdminUser? _currentUser;
  String? _sessionNotice;

  AdminSessionController({
    AdminApiClient? apiClient,
    FlutterSecureStorage? storage,
  })  : apiClient = apiClient ?? AdminApiClient(),
        _storage = storage ?? const FlutterSecureStorage() {
    this.apiClient.onTokensRefreshed = _handleTokensRefreshed;
    this.apiClient.onSessionExpired = _handleSessionExpired;
  }

  bool get isBootstrapping => _isBootstrapping;
  bool get isAuthenticated =>
      _currentUser != null && _currentUser!.isActive && apiClient.hasAccessToken;
  AdminUser? get currentUser => _currentUser;
  AdminRoleType? get currentRole => _currentUser?.role;
  String? get sessionNotice => _sessionNotice;

  void clearSessionNotice() {
    if (_sessionNotice != null) {
      _sessionNotice = null;
      notifyListeners();
    }
  }

  Future<String?> _safeStorageRead(String key) async {
    try {
      return await _storage.read(key: key).timeout(const Duration(seconds: 2));
    } catch (_) {
      return null;
    }
  }

  Future<void> bootstrap({bool skipStorage = false}) async {
    if (skipStorage) {
      _isBootstrapping = false;
      notifyListeners();
      return;
    }

    _isBootstrapping = true;
    notifyListeners();

    var completed = false;
    final watchdog = Timer(const Duration(seconds: 8), () {
      if (!completed && _isBootstrapping) {
        completed = true;
        apiClient.clearTokens();
        _currentUser = null;
        _isBootstrapping = false;
        notifyListeners();
      }
    });

    try {
      // Sequential reads avoid WebCrypto/IndexedDB concurrency hangs on Flutter Web
      final access = await _safeStorageRead(_accessKey);
      if (completed) return;

      if (access == null || access.isEmpty) {
        await _clearLocalSession();
        return;
      }

      final refresh = await _safeStorageRead(_refreshKey);
      final rawUser = await _safeStorageRead(_userKey);
      if (completed) return;

      apiClient.setTokens(accessToken: access, refreshToken: refresh);
      if (rawUser != null && rawUser.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawUser);
          if (decoded is Map<String, dynamic>) {
            _currentUser = AdminUser.fromJson(decoded);
          }
        } catch (_) {
          // Ignore corrupted cached user JSON; backend /me will refresh or reject
        }
      }

      // Validate live session & active admin status against backend with bounded timeout
      final me = await apiClient
          .getAdminMe()
          .timeout(const Duration(seconds: 6));
      if (completed) return;

      final adminJson = me['admin'] as Map<String, dynamic>?;
      if (adminJson == null) {
        await _clearLocalSession();
        return;
      }
      _currentUser = AdminUser.fromJson(adminJson);
      try {
        await _storage
            .write(
              key: _userKey,
              value: jsonEncode(_currentUser!.toJson()),
            )
            .timeout(const Duration(seconds: 2));
      } catch (_) {}
    } catch (_) {
      await _clearLocalSession();
    } finally {
      watchdog.cancel();
      if (!completed) {
        completed = true;
        _isBootstrapping = false;
        notifyListeners();
      }
    }
  }

  Future<void> completeOtpSignIn(Map<String, dynamic> verifyResponse) async {
    final tokens = verifyResponse['tokens'] as Map<String, dynamic>?;
    final access = tokens?['accessToken']?.toString();
    final refresh = tokens?['refreshToken']?.toString();
    final adminJson = verifyResponse['admin'] as Map<String, dynamic>?;

    if (access == null || access.isEmpty || adminJson == null) {
      throw StateError('Invalid OTP verification response payload.');
    }

    _currentUser = AdminUser.fromJson(adminJson);
    _sessionNotice = null;
    apiClient.setTokens(accessToken: access, refreshToken: refresh);

    try {
      await Future.wait([
        _storage
            .write(key: _accessKey, value: access)
            .timeout(const Duration(seconds: 2)),
        if (refresh != null && refresh.isNotEmpty)
          _storage
              .write(key: _refreshKey, value: refresh)
              .timeout(const Duration(seconds: 2)),
        _storage
            .write(
              key: _userKey,
              value: jsonEncode(_currentUser!.toJson()),
            )
            .timeout(const Duration(seconds: 2)),
      ]);
    } catch (_) {
      // Proceed with in-memory session if web storage is slow/unavailable
    }
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await apiClient.logoutAdmin();
    } catch (_) {
      // Clear local session regardless if server call fails
    }
    await _clearLocalSession();
    notifyListeners();
  }

  Future<void> _handleTokensRefreshed(
    String accessToken,
    String refreshToken,
    Map<String, dynamic>? adminJson,
  ) async {
    await _storage.write(key: _accessKey, value: accessToken);
    await _storage.write(key: _refreshKey, value: refreshToken);
    if (adminJson != null) {
      _currentUser = AdminUser.fromJson(adminJson);
      await _storage.write(
        key: _userKey,
        value: jsonEncode(_currentUser!.toJson()),
      );
      notifyListeners();
    }
  }

  Future<void> _handleSessionExpired() async {
    final wasSignedIn = _currentUser != null;
    await _clearLocalSession();
    if (wasSignedIn) {
      _sessionNotice = 'Your Admin session expired or was revoked. Please sign in with OTP.';
    }
    notifyListeners();
  }

  Future<void> _clearLocalSession() async {
    apiClient.clearTokens();
    _currentUser = null;
    try {
      await Future.wait([
        _storage.delete(key: _accessKey),
        _storage.delete(key: _refreshKey),
        _storage.delete(key: _userKey),
      ]).timeout(const Duration(seconds: 3));
    } catch (_) {}
  }
}
