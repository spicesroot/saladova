import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:saladova_core/saladova_core.dart';

/// Persisted customer authentication and profile state manager shared across
/// entry flows, Home, Cart/Checkout, Subscriptions, and the Account module.
class CustomerSessionManager extends ChangeNotifier {
  static const String _accessTokenKey = 'saladova_customer_access_token';
  static const String _refreshTokenKey = 'saladova_customer_refresh_token';
  static const String _profileJsonKey = 'saladova_customer_profile_json';

  static final CustomerSessionManager instance = CustomerSessionManager();

  final FlutterSecureStorage _storage;
  final SaladovaApiClient apiClient;

  CustomerProfile? _profile;
  bool _isRestored = false;
  bool _isLoadingProfile = false;
  String? _profileError;

  CustomerSessionManager({
    FlutterSecureStorage? storage,
    SaladovaApiClient? apiClient,
  })  : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            ),
        apiClient = apiClient ?? SaladovaApiClient() {
    this.apiClient.onTokensRefreshed = (access, refresh) async {
      await _writeStorage(_accessTokenKey, access);
      await _writeStorage(_refreshTokenKey, refresh);
      notifyListeners();
    };
    this.apiClient.onSessionExpired = () async {
      await clearLocalSession();
    };
  }

  CustomerProfile? get profile => _profile;
  bool get isRestored => _isRestored;
  bool get isLoadingProfile => _isLoadingProfile;
  String? get profileError => _profileError;
  bool get hasAuthenticatedSession =>
      apiClient.accessToken != null && apiClient.accessToken!.isNotEmpty;

  Future<String?> _readStorage(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[CustomerSessionManager] secure storage read failed ($key): $e');
      }
      return null;
    }
  }

  Future<void> _writeStorage(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[CustomerSessionManager] secure storage write failed ($key): $e');
      }
    }
  }

  Future<void> _deleteStorage(String key) async {
    try {
      await _storage.delete(key: key);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[CustomerSessionManager] secure storage delete failed ($key): $e');
      }
    }
  }

  /// Restores persisted tokens from secure storage and validates/refreshes the session.
  Future<bool> restoreSession() async {
    if (_isRestored && hasAuthenticatedSession) {
      return true;
    }

    final access = await _readStorage(_accessTokenKey);
    final refresh = await _readStorage(_refreshTokenKey);
    final rawProfile = await _readStorage(_profileJsonKey);

    if (rawProfile != null && rawProfile.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawProfile);
        if (decoded is Map<String, dynamic>) {
          _profile = CustomerProfile.fromJson(decoded);
        }
      } catch (_) {}
    }

    if ((access == null || access.isEmpty) &&
        (refresh == null || refresh.isEmpty)) {
      _isRestored = true;
      notifyListeners();
      return false;
    }

    apiClient.setTokens(accessToken: access, refreshToken: refresh);

    try {
      final freshProfile = await apiClient.getCustomerProfile();
      _profile = freshProfile;
      _profileError = null;
      await _writeStorage(_profileJsonKey, jsonEncode(freshProfile.toJson()));
      _isRestored = true;
      notifyListeners();
      return true;
    } on SaladovaApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        await clearLocalSession();
        _isRestored = true;
        return false;
      }
      // Transient backend/network error: keep restored tokens if access token exists
      _profileError = e.message;
      _isRestored = true;
      notifyListeners();
      return hasAuthenticatedSession;
    } catch (_) {
      _isRestored = true;
      notifyListeners();
      return hasAuthenticatedSession;
    }
  }

  Future<void> persistAuthResponse(Map<String, dynamic> response) async {
    final tokens = response['tokens'];
    if (tokens is Map<String, dynamic>) {
      final access = tokens['accessToken']?.toString();
      final refresh = tokens['refreshToken']?.toString();
      if (access != null && access.isNotEmpty) {
        apiClient.setTokens(accessToken: access, refreshToken: refresh);
        await _writeStorage(_accessTokenKey, access);
        if (refresh != null && refresh.isNotEmpty) {
          await _writeStorage(_refreshTokenKey, refresh);
        }
      }
    }

    final customerRaw = response['customer'];
    if (customerRaw is Map<String, dynamic>) {
      final profile = CustomerProfile.fromJson(customerRaw);
      _profile = profile;
      _profileError = null;
      await _writeStorage(_profileJsonKey, jsonEncode(profile.toJson()));
    }
    _isRestored = true;
    notifyListeners();
  }

  Future<void> refreshProfile() async {
    if (!hasAuthenticatedSession) return;
    _isLoadingProfile = true;
    _profileError = null;
    notifyListeners();

    try {
      final fresh = await apiClient.getCustomerProfile();
      _profile = fresh;
      _profileError = null;
      await _writeStorage(_profileJsonKey, jsonEncode(fresh.toJson()));
    } catch (e) {
      _profileError = e.toString();
    } finally {
      _isLoadingProfile = false;
      notifyListeners();
    }
  }

  Future<CustomerProfile> updateProfile({
    required String fullName,
    String? email,
    String? wellnessGoal,
  }) async {
    final updated = await apiClient.updateCustomerProfile(
      fullName: fullName,
      email: email,
      wellnessGoal: wellnessGoal,
    );
    _profile = updated;
    _profileError = null;
    await _writeStorage(_profileJsonKey, jsonEncode(updated.toJson()));
    notifyListeners();
    return updated;
  }

  Future<void> logout() async {
    try {
      await apiClient.logoutCustomer();
    } catch (_) {
      // Clear local credentials even if network request fails
    }
    await clearLocalSession();
  }

  Future<void> clearLocalSession() async {
    apiClient.setTokens(accessToken: null, refreshToken: null);
    _profile = null;
    _profileError = null;
    _isLoadingProfile = false;
    await _deleteStorage(_accessTokenKey);
    await _deleteStorage(_refreshTokenKey);
    await _deleteStorage(_profileJsonKey);
    notifyListeners();
  }
}
