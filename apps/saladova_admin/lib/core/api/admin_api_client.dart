import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'admin_api_exception.dart';

/// Centralized HTTP API client dedicated exclusively to the SALADOVA Admin portal.
/// - Validates HTTP status codes on every request (`401`, `403`, `429`, `5xx`).
/// - Performs single-flight refresh via `/auth/admin/refresh-token` on `401`.
/// - Deduplicates concurrent identical `GET` requests.
/// - Triggers [onSessionExpired] if Admin session cannot be refreshed or is revoked.
class AdminApiClient {
  final String baseUrl;
  final http.Client _http;

  String? _accessToken;
  String? _refreshToken;
  Future<bool>? _refreshFuture;
  final Map<String, Future<Map<String, dynamic>>> _inFlightGets = {};
  final Map<String, ({DateTime cachedAt, Map<String, dynamic> data})> _getCache = {};
  static const Duration _getCacheTtl = Duration(minutes: 2);
  static const int _maxGetCacheEntries = 80;

  Future<void> Function(String accessToken, String refreshToken, Map<String, dynamic>? adminJson)?
      onTokensRefreshed;
  Future<void> Function()? onSessionExpired;

  static const String _configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static String get defaultBaseUrl {
    final configured = _configuredBaseUrl.trim();
    if (configured.isNotEmpty) {
      return configured.endsWith('/')
          ? configured.substring(0, configured.length - 1)
          : configured;
    }
    if (kIsWeb) return 'http://localhost:3000/api/v1';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000/api/v1';
    }
    return 'http://127.0.0.1:3000/api/v1';
  }

  AdminApiClient({String? baseUrl, http.Client? httpClient})
      : baseUrl = baseUrl ?? defaultBaseUrl,
        _http = httpClient ?? http.Client();

  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;
  bool get hasAccessToken => _accessToken != null && _accessToken!.isNotEmpty;

  void setTokens({String? accessToken, String? refreshToken}) {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
  }

  void clearTokens() {
    _accessToken = null;
    _refreshToken = null;
    invalidateCache();
  }

  void invalidateCache([String? pathPrefix]) {
    if (pathPrefix == null) {
      _getCache.clear();
      return;
    }
    _getCache.removeWhere((k, _) => k.contains(pathPrefix));
  }

  Map<String, String> get _jsonHeaders => const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  Map<String, String> get _authHeaders => {
        ..._jsonHeaders,
        if (_accessToken != null && _accessToken!.isNotEmpty)
          'Authorization': 'Bearer $_accessToken',
      };

  Map<String, dynamic> _decodeAndValidate(http.Response res) {
    dynamic decoded;
    try {
      decoded = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body);
    } catch (_) {
      final lower = res.body.toLowerCase();
      if (res.statusCode == 401 ||
          lower.contains('vercel') && lower.contains('authentication')) {
        throw AdminApiException(
          'Backend API endpoint is gated by deployment protection (HTTP ${res.statusCode}).',
          statusCode: res.statusCode,
        );
      }
      if (lower.contains('<html') || lower.contains('<!doctype')) {
        throw AdminApiException(
          'Backend API returned an HTML error page (HTTP ${res.statusCode}) instead of JSON.',
          statusCode: res.statusCode,
        );
      }
      throw AdminApiException(
        'Unexpected server response (${res.statusCode}).',
        statusCode: res.statusCode,
      );
    }

    final map = decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{'data': decoded};

    if (res.statusCode < 200 || res.statusCode >= 300) {
      final rawMsg = map['message'];
      final message = rawMsg is List
          ? rawMsg.map((e) => e.toString()).join(' ')
          : (rawMsg?.toString() ?? _defaultStatusMessage(res.statusCode));
      throw AdminApiException(message, statusCode: res.statusCode);
    }
    return map;
  }

  String _defaultStatusMessage(int code) {
    return switch (code) {
      401 => 'Admin session expired. Please sign in again.',
      403 => 'Access denied. Your role does not permit this action.',
      404 => 'Requested resource was not found.',
      429 => 'Too many requests. Please wait before trying again.',
      >= 500 => 'Server error ($code). Please try again shortly.',
      _ => 'Request failed (HTTP $code).',
    };
  }

  static const Duration _requestTimeout = Duration(seconds: 25);

  Future<bool> _tryRefreshAdminSession() {
    final pending = _refreshFuture;
    if (pending != null) return pending;

    final rt = _refreshToken;
    if (rt == null || rt.isEmpty) {
      return Future.value(false);
    }

    final completer = Completer<bool>();
    _refreshFuture = completer.future;

    () async {
      try {
        final res = await _http
            .post(
              Uri.parse('$baseUrl/auth/admin/refresh-token'),
              headers: _jsonHeaders,
              body: jsonEncode({'refreshToken': rt}),
            )
            .timeout(_requestTimeout);
        if (res.statusCode < 200 || res.statusCode >= 300) {
          clearTokens();
          if (onSessionExpired != null) await onSessionExpired!();
          completer.complete(false);
          return;
        }
        final decoded = _decodeAndValidate(res);
        final tokens = decoded['tokens'] as Map<String, dynamic>?;
        final newAccess = (tokens?['accessToken'] ?? decoded['accessToken'])?.toString();
        final newRefresh =
            (tokens?['refreshToken'] ?? decoded['refreshToken'])?.toString() ?? rt;
        if (newAccess == null || newAccess.isEmpty) {
          clearTokens();
          if (onSessionExpired != null) await onSessionExpired!();
          completer.complete(false);
          return;
        }
        setTokens(accessToken: newAccess, refreshToken: newRefresh);
        if (onTokensRefreshed != null) {
          await onTokensRefreshed!(
            newAccess,
            newRefresh,
            decoded['admin'] as Map<String, dynamic>?,
          );
        }
        completer.complete(true);
      } catch (_) {
        clearTokens();
        if (onSessionExpired != null) {
          try {
            await onSessionExpired!();
          } catch (_) {}
        }
        completer.complete(false);
      } finally {
        _refreshFuture = null;
      }
    }();

    return completer.future;
  }

  Future<Map<String, dynamic>> _authorizedRequest(
    Future<http.Response> Function() requestFn, {
    bool retryOn401 = true,
    bool invalidateGetCache = true,
  }) async {
    try {
      var res = await requestFn().timeout(_requestTimeout);
      if (res.statusCode == 401 && retryOn401) {
        final hadRefreshToken = _refreshToken != null && _refreshToken!.isNotEmpty;
        final refreshed = await _tryRefreshAdminSession();
        if (refreshed) {
          res = await requestFn().timeout(_requestTimeout);
        } else if (!hadRefreshToken && onSessionExpired != null) {
          clearTokens();
          await onSessionExpired!();
        }
      }
      final validated = _decodeAndValidate(res);
      if (invalidateGetCache) {
        _getCache.clear();
      }
      return validated;
    } on AdminApiException {
      rethrow;
    } catch (e) {
      throw AdminApiException(
        'Network error communicating with backend: $e',
        isNetworkError: true,
      );
    }
  }

  /// Synchronously returns valid cached GET response if present and fresh.
  Map<String, dynamic>? peekCachedGet(
    String path, {
    Map<String, String>? query,
  }) {
    final uri = Uri.parse('$baseUrl$path').replace(
      queryParameters: (query == null || query.isEmpty) ? null : query,
    );
    final cached = _getCache[uri.toString()];
    if (cached != null &&
        DateTime.now().difference(cached.cachedAt) < _getCacheTtl) {
      return cached.data;
    }
    return null;
  }

  Future<Map<String, dynamic>> _authorizedGet(
    String path, {
    Map<String, String>? query,
    bool forceRefresh = false,
  }) {
    final uri = Uri.parse('$baseUrl$path').replace(
      queryParameters: (query == null || query.isEmpty) ? null : query,
    );
    final key = uri.toString();

    if (!forceRefresh) {
      final cached = _getCache[key];
      if (cached != null &&
          DateTime.now().difference(cached.cachedAt) < _getCacheTtl) {
        return Future.value(cached.data);
      }
    }

    final existing = _inFlightGets[key];
    if (existing != null) return existing;

    final future = _authorizedRequest(
      () => _http.get(uri, headers: _authHeaders),
      invalidateGetCache: false,
    ).then((data) {
      if (_getCache.length >= _maxGetCacheEntries) {
        _getCache.clear();
      }
      _getCache[key] = (cachedAt: DateTime.now(), data: data);
      return data;
    }).whenComplete(() {
      _inFlightGets.remove(key);
    });
    _inFlightGets[key] = future;
    return future;
  }

  // -------------------------------------------------------------
  // AUTHENTICATION (Phone OTP ONLY)
  // -------------------------------------------------------------

  Future<Map<String, dynamic>> sendAdminOtp(String phone) async {
    try {
      final res = await _http
          .post(
            Uri.parse('$baseUrl/auth/admin/send-otp'),
            headers: _jsonHeaders,
            body: jsonEncode({'phone': phone}),
          )
          .timeout(_requestTimeout);
      return _decodeAndValidate(res);
    } on AdminApiException {
      rethrow;
    } catch (e) {
      throw AdminApiException('Unable to reach server: $e', isNetworkError: true);
    }
  }

  Future<Map<String, dynamic>> verifyAdminOtp(String phone, String otp) async {
    try {
      final res = await _http
          .post(
            Uri.parse('$baseUrl/auth/admin/verify-otp'),
            headers: _jsonHeaders,
            body: jsonEncode({'phone': phone, 'otp': otp}),
          )
          .timeout(_requestTimeout);
      final data = _decodeAndValidate(res);
      final tokens = data['tokens'] as Map<String, dynamic>?;
      final access = tokens?['accessToken']?.toString();
      final refresh = tokens?['refreshToken']?.toString();
      if (access != null && access.isNotEmpty) {
        setTokens(accessToken: access, refreshToken: refresh);
      }
      return data;
    } on AdminApiException {
      rethrow;
    } catch (e) {
      throw AdminApiException('Unable to verify OTP: $e', isNetworkError: true);
    }
  }

  Future<Map<String, dynamic>> loginAdminWithPassword(
    String email,
    String password,
  ) async {
    try {
      final res = await _http
          .post(
            Uri.parse('$baseUrl/auth/admin/login'),
            headers: _jsonHeaders,
            body: jsonEncode({
              'email': email.trim().toLowerCase(),
              'password': password,
            }),
          )
          .timeout(_requestTimeout);
      final data = _decodeAndValidate(res);
      if (data['mfaRequired'] != true) {
        final tokens = data['tokens'] as Map<String, dynamic>?;
        final access = tokens?['accessToken']?.toString();
        final refresh = tokens?['refreshToken']?.toString();
        if (access != null && access.isNotEmpty) {
          setTokens(accessToken: access, refreshToken: refresh);
        }
      }
      return data;
    } on AdminApiException {
      rethrow;
    } catch (e) {
      throw AdminApiException('Unable to reach server: $e', isNetworkError: true);
    }
  }

  Future<Map<String, dynamic>> verifyAdminMfa(
    String mfaToken,
    String code,
  ) async {
    try {
      final res = await _http
          .post(
            Uri.parse('$baseUrl/auth/admin/mfa/verify'),
            headers: _jsonHeaders,
            body: jsonEncode({'mfaToken': mfaToken, 'code': code.trim()}),
          )
          .timeout(_requestTimeout);
      final data = _decodeAndValidate(res);
      final tokens = data['tokens'] as Map<String, dynamic>?;
      final access = tokens?['accessToken']?.toString();
      final refresh = tokens?['refreshToken']?.toString();
      if (access != null && access.isNotEmpty) {
        setTokens(accessToken: access, refreshToken: refresh);
      }
      return data;
    } on AdminApiException {
      rethrow;
    } catch (e) {
      throw AdminApiException('Unable to verify MFA code: $e', isNetworkError: true);
    }
  }

  Future<Map<String, dynamic>> startAdminMfaSetup(String mfaToken) async {
    try {
      final res = await _http
          .post(
            Uri.parse('$baseUrl/auth/admin/mfa/setup/start'),
            headers: _jsonHeaders,
            body: jsonEncode({'mfaToken': mfaToken}),
          )
          .timeout(_requestTimeout);
      return _decodeAndValidate(res);
    } on AdminApiException {
      rethrow;
    } catch (e) {
      throw AdminApiException('Unable to start MFA setup: $e', isNetworkError: true);
    }
  }

  Future<Map<String, dynamic>> confirmAdminMfaSetup(
    String mfaToken,
    String code,
  ) async {
    try {
      final res = await _http
          .post(
            Uri.parse('$baseUrl/auth/admin/mfa/setup/confirm'),
            headers: _jsonHeaders,
            body: jsonEncode({'mfaToken': mfaToken, 'code': code.trim()}),
          )
          .timeout(_requestTimeout);
      final data = _decodeAndValidate(res);
      final tokens = data['tokens'] as Map<String, dynamic>?;
      final access = tokens?['accessToken']?.toString();
      final refresh = tokens?['refreshToken']?.toString();
      if (access != null && access.isNotEmpty) {
        setTokens(accessToken: access, refreshToken: refresh);
      }
      return data;
    } on AdminApiException {
      rethrow;
    } catch (e) {
      throw AdminApiException('Unable to confirm MFA setup: $e', isNetworkError: true);
    }
  }

  Future<Map<String, dynamic>> getAdminMe() => _authorizedGet('/auth/admin/me');

  Future<void> logoutAdmin() async {
    if (!hasAccessToken) return;
    try {
      await _authorizedRequest(
        () => _http.post(
          Uri.parse('$baseUrl/auth/admin/logout'),
          headers: _authHeaders,
          body: jsonEncode({}),
        ),
        retryOn401: false,
      );
    } finally {
      clearTokens();
    }
  }

  // -------------------------------------------------------------
  // DASHBOARD & REPORTING
  // -------------------------------------------------------------

  Future<Map<String, dynamic>> getAdminDashboardMetrics() async {
    final json = await _authorizedGet('/admin/dashboard/metrics');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> getAdminDashboardSummary() async {
    final json = await _authorizedGet('/admin/dashboard/summary');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> getKitchenDashboard({
    String? date,
    String? slotId,
  }) async {
    final query = <String, String>{};
    if (date != null && date.trim().isNotEmpty) query['date'] = date.trim();
    if (slotId != null && slotId.trim().isNotEmpty) query['slotId'] = slotId.trim();
    final json = await _authorizedGet('/admin/operations/kitchen/dashboard', query: query);
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> getInventoryValuation({String? division}) async {
    final query = <String, String>{};
    if (division != null && division.trim().isNotEmpty) {
      query['division'] = division.trim();
    }
    final json = await _authorizedGet('/admin/inventory/valuation', query: query);
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<List<dynamic>> getLowStockAlerts({String? division}) async {
    final query = <String, String>{};
    if (division != null && division.trim().isNotEmpty) {
      query['division'] = division.trim();
    }
    final json = await _authorizedGet('/admin/inventory/alerts/low-stock', query: query);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> getDeliveryDashboard() async {
    final json = await _authorizedGet('/admin/operations/delivery/dashboard');
    return (json['data'] as Map<String, dynamic>?) ?? json;
  }

  Future<Map<String, dynamic>> getSubscriptionDashboard() async {
    final json = await _authorizedGet('/admin/subscriptions/dashboard');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> getSalesReports({String? range}) async {
    final query = <String, String>{};
    if (range != null && range.isNotEmpty) query['range'] = range;
    final json = await _authorizedGet('/admin/reports/sales', query: query);
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  // -------------------------------------------------------------
  // CUSTOMERS & ORDERS
  // -------------------------------------------------------------

  Future<List<dynamic>> getCustomers({String? search, String? status}) async {
    final query = <String, String>{};
    if (search != null && search.trim().isNotEmpty) query['search'] = search.trim();
    if (status != null && status.trim().isNotEmpty) query['status'] = status.trim();
    final json = await _authorizedGet('/admin/customers', query: query);
    return (json['data']?['customers'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> updateCustomerStatus(
    String customerId,
    String status,
    String reason,
  ) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/customers/$customerId/status'),
        headers: _authHeaders,
        body: jsonEncode({'status': status, 'reason': reason}),
      ),
    );
  }

  Future<List<dynamic>> getOrders({String? search, String? status}) async {
    final query = <String, String>{};
    if (search != null && search.trim().isNotEmpty) query['search'] = search.trim();
    if (status != null && status.trim().isNotEmpty) query['status'] = status.trim();
    final json = await _authorizedGet('/admin/orders', query: query);
    return (json['data']?['orders'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> updateOrderStatus(
    String orderId,
    String status, {
    String? notes,
  }) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/orders/$orderId/status'),
        headers: _authHeaders,
        body: jsonEncode({'status': status, if (notes != null) 'notes': notes}),
      ),
    );
  }

  // -------------------------------------------------------------
  // KITCHEN, INVENTORY, PROCUREMENT & DELIVERY
  // -------------------------------------------------------------

  Future<Map<String, dynamic>> getKitchenQueue({String? date, String? slotId}) async {
    final query = <String, String>{};
    if (date != null) query['date'] = date;
    if (slotId != null) query['slotId'] = slotId;
    final json = await _authorizedGet('/admin/operations/kitchen/queue', query: query);
    return (json['data'] as Map<String, dynamic>?) ?? json;
  }

  Future<List<dynamic>> getKitchenBatches({
    String? date,
    String? slotId,
    String? status,
  }) async {
    final query = <String, String>{};
    if (date != null && date.trim().isNotEmpty) query['date'] = date.trim();
    if (slotId != null && slotId.trim().isNotEmpty) query['slotId'] = slotId.trim();
    if (status != null && status.trim().isNotEmpty) query['status'] = status.trim();
    final json = await _authorizedGet('/admin/operations/kitchen/batches', query: query);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> getKitchenBatchById(String batchId) async {
    final json = await _authorizedGet('/admin/operations/kitchen/batches/$batchId');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> getDailyPrepSheet({
    String? date,
    String? slotId,
  }) async {
    final query = <String, String>{};
    if (date != null && date.trim().isNotEmpty) query['date'] = date.trim();
    if (slotId != null && slotId.trim().isNotEmpty) query['slotId'] = slotId.trim();
    final json = await _authorizedGet('/admin/operations/kitchen/prep-sheet', query: query);
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<List<dynamic>> getDeliverySlots() async {
    final json = await _authorizedGet('/delivery/slots');
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> generateKitchenBatch(
    String deliveryDate,
    String deliverySlotId,
  ) {
    return _authorizedRequest(
      () => _http.post(
        Uri.parse('$baseUrl/admin/operations/kitchen/batches/generate'),
        headers: _authHeaders,
        body: jsonEncode({
          'deliveryDate': deliveryDate,
          'deliverySlotId': deliverySlotId,
        }),
      ),
    );
  }

  Future<Map<String, dynamic>> updateBatchStatus(
    String batchId,
    String status, {
    String? notes,
  }) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/operations/kitchen/batches/$batchId/status'),
        headers: _authHeaders,
        body: jsonEncode({
          'status': status,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        }),
      ),
    );
  }

  Future<List<dynamic>> getInventoryItems({
    String? division,
    String? category,
    String? search,
    bool? lowStockOnly,
  }) async {
    final query = <String, String>{};
    if (division != null && division.trim().isNotEmpty) {
      query['division'] = division.trim();
    }
    if (category != null && category.trim().isNotEmpty) {
      query['category'] = category.trim();
    }
    if (search != null && search.trim().isNotEmpty) query['search'] = search.trim();
    if (lowStockOnly == true) query['lowStockOnly'] = 'true';
    final json = await _authorizedGet('/admin/inventory/items', query: query);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> createInventoryItem(Map<String, dynamic> payload) {
    return _authorizedRequest(
      () => _http.post(
        Uri.parse('$baseUrl/admin/inventory/items'),
        headers: _authHeaders,
        body: jsonEncode(payload),
      ),
    );
  }

  Future<Map<String, dynamic>> updateInventoryItem(
    String id,
    Map<String, dynamic> payload,
  ) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/inventory/items/$id'),
        headers: _authHeaders,
        body: jsonEncode(payload),
      ),
    );
  }

  Future<List<dynamic>> getInventoryMovements({
    String? itemId,
    String? type,
    int limit = 50,
  }) async {
    final query = <String, String>{'limit': limit.toString()};
    if (itemId != null && itemId.trim().isNotEmpty) query['itemId'] = itemId.trim();
    if (type != null && type.trim().isNotEmpty) query['type'] = type.trim();
    final json = await _authorizedGet('/admin/inventory/movements', query: query);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> adjustInventoryStock(Map<String, dynamic> payload) {
    return _authorizedRequest(
      () => _http.post(
        Uri.parse('$baseUrl/admin/inventory/adjust'),
        headers: _authHeaders,
        body: jsonEncode(payload),
      ),
    );
  }

  Future<List<dynamic>> getSuppliers({
    String? search,
    String? division,
    String? isActive,
  }) async {
    final query = <String, String>{};
    if (search != null && search.trim().isNotEmpty) query['search'] = search.trim();
    if (division != null && division.trim().isNotEmpty) query['division'] = division.trim();
    if (isActive != null && isActive.trim().isNotEmpty) query['isActive'] = isActive.trim();
    final json = await _authorizedGet('/admin/operations/suppliers', query: query);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> getSupplierById(String id) async {
    final json = await _authorizedGet('/admin/operations/suppliers/$id');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> createSupplier(Map<String, dynamic> payload) {
    return _authorizedRequest(
      () => _http.post(
        Uri.parse('$baseUrl/admin/operations/suppliers'),
        headers: _authHeaders,
        body: jsonEncode(payload),
      ),
    );
  }

  Future<Map<String, dynamic>> updateSupplier(
    String id,
    Map<String, dynamic> payload,
  ) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/operations/suppliers/$id'),
        headers: _authHeaders,
        body: jsonEncode(payload),
      ),
    );
  }

  Future<List<dynamic>> getPurchaseOrders({
    String? status,
    String? supplierId,
    String? division,
    String? search,
    String? fromDate,
    String? toDate,
  }) async {
    final query = <String, String>{};
    if (status != null && status.trim().isNotEmpty) query['status'] = status.trim();
    if (supplierId != null && supplierId.trim().isNotEmpty) {
      query['supplierId'] = supplierId.trim();
    }
    if (division != null && division.trim().isNotEmpty) query['division'] = division.trim();
    if (search != null && search.trim().isNotEmpty) query['search'] = search.trim();
    if (fromDate != null && fromDate.trim().isNotEmpty) query['fromDate'] = fromDate.trim();
    if (toDate != null && toDate.trim().isNotEmpty) query['toDate'] = toDate.trim();
    final json = await _authorizedGet('/admin/operations/purchase-orders', query: query);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> createPurchaseOrder(Map<String, dynamic> payload) {
    return _authorizedRequest(
      () => _http.post(
        Uri.parse('$baseUrl/admin/operations/purchase-orders'),
        headers: _authHeaders,
        body: jsonEncode(payload),
      ),
    );
  }

  Future<Map<String, dynamic>> updatePurchaseOrder(
    String id,
    Map<String, dynamic> payload,
  ) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/operations/purchase-orders/$id'),
        headers: _authHeaders,
        body: jsonEncode(payload),
      ),
    );
  }

  Future<Map<String, dynamic>> approvePurchaseOrder(String id) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/operations/purchase-orders/$id/approve'),
        headers: _authHeaders,
        body: jsonEncode({}),
      ),
    );
  }

  Future<Map<String, dynamic>> markPoOrdered(String id) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/operations/purchase-orders/$id/order'),
        headers: _authHeaders,
        body: jsonEncode({}),
      ),
    );
  }

  Future<Map<String, dynamic>> cancelPurchaseOrder(String id) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/operations/purchase-orders/$id/cancel'),
        headers: _authHeaders,
        body: jsonEncode({}),
      ),
    );
  }

  Future<Map<String, dynamic>> receivePurchaseOrderStock(
    String id,
    Map<String, dynamic> payload,
  ) {
    return _authorizedRequest(
      () => _http.post(
        Uri.parse('$baseUrl/admin/operations/purchase-orders/$id/receive'),
        headers: _authHeaders,
        body: jsonEncode(payload),
      ),
    );
  }

  Future<List<dynamic>> getDeliveryPersonnel() async {
    final json = await _authorizedGet('/admin/operations/delivery/personnel');
    return (json['data'] as List<dynamic>?) ?? [];
  }

  // -------------------------------------------------------------
  // SUBSCRIPTIONS, NOTIFICATIONS & GOVERNANCE
  // -------------------------------------------------------------

  Future<List<dynamic>> getSubscriptions({String? status}) async {
    final query = <String, String>{};
    if (status != null && status.isNotEmpty) query['status'] = status;
    final json = await _authorizedGet('/admin/subscriptions', query: query);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> activateSubscription(String subscriptionId) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/subscriptions/$subscriptionId/activate'),
        headers: _authHeaders,
        body: jsonEncode({}),
      ),
    );
  }

  Future<List<dynamic>> getNotificationTemplates() async {
    final json = await _authorizedGet('/admin/notifications/templates');
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<List<dynamic>> getNotificationLogs() async {
    final json = await _authorizedGet('/admin/notifications/logs');
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<List<dynamic>> getRoles() async {
    final json = await _authorizedGet('/admin/roles');
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<List<dynamic>> getAdminUsers() async {
    final json = await _authorizedGet('/admin/users');
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> createAdminUser({
    required String phone,
    required String fullName,
    required String roleId,
    String? email,
  }) {
    return _authorizedRequest(
      () => _http.post(
        Uri.parse('$baseUrl/admin/users'),
        headers: _authHeaders,
        body: jsonEncode({
          'phone': phone,
          'fullName': fullName,
          'roleId': roleId,
          if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        }),
      ),
    );
  }

  Future<Map<String, dynamic>> updateAdminUserStatus(
    String adminUserId,
    bool isActive,
  ) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/users/$adminUserId/status'),
        headers: _authHeaders,
        body: jsonEncode({'isActive': isActive}),
      ),
    );
  }

  Future<List<dynamic>> getAuditLogs({int limit = 50, int offset = 0}) async {
    final json = await _authorizedGet(
      '/admin/audit-logs',
      query: {'limit': '$limit', 'offset': '$offset'},
    );
    return (json['data']?['logs'] as List<dynamic>?) ?? [];
  }

  // =========================================================================
  // PHASE 2A: UNIFIED CATALOGUE MANAGEMENT (CATEGORIES, PRODUCTS, PRICING)
  // =========================================================================

  Future<List<dynamic>> getAdminCategories({
    String? search,
    bool? isActive,
    String? division,
  }) async {
    final query = <String, String>{};
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    if (isActive != null) {
      query['isActive'] = isActive ? 'true' : 'false';
    }
    if (division != null && division.trim().isNotEmpty) {
      query['division'] = division.trim();
    }
    final json = await _authorizedGet(
      '/admin/catalog/categories',
      query: query.isEmpty ? null : query,
    );
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> createAdminCategory({
    required String code,
    required String name,
    String? description,
    String? imageUrl,
    int? displayOrder,
    bool isActive = true,
    String? division,
    String? iconKey,
  }) {
    return _authorizedRequest(
      () => _http.post(
        Uri.parse('$baseUrl/admin/catalog/categories'),
        headers: _authHeaders,
        body: jsonEncode({
          'code': code,
          'name': name,
          if (description != null) 'description': description,
          if (imageUrl != null) 'imageUrl': imageUrl,
          if (displayOrder != null) 'displayOrder': displayOrder,
          'isActive': isActive,
          if (division != null) 'division': division,
          if (iconKey != null && iconKey.isNotEmpty) 'iconKey': iconKey,
        }),
      ),
    );
  }

  Future<Map<String, dynamic>> updateAdminCategory(
    String categoryId,
    Map<String, dynamic> payload,
  ) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/catalog/categories/$categoryId'),
        headers: _authHeaders,
        body: jsonEncode(payload),
      ),
    );
  }

  Future<Map<String, dynamic>> updateAdminCategoryStatus(
    String categoryId,
    bool isActive,
  ) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/catalog/categories/$categoryId/status'),
        headers: _authHeaders,
        body: jsonEncode({'isActive': isActive}),
      ),
    );
  }

  Future<Map<String, dynamic>> deleteAdminCategory(
    String categoryId, {
    bool cascadeProducts = false,
  }) async {
    final suffix = cascadeProducts ? '?cascadeProducts=true' : '';
    final res = await _authorizedRequest(
      () => _http.delete(
        Uri.parse('$baseUrl/admin/catalog/categories/$categoryId$suffix'),
        headers: _authHeaders,
      ),
    );
    invalidateCache('/admin/catalog');
    invalidateCache('/admin/dashboard');
    return res;
  }

  Future<List<dynamic>> reorderAdminCategories(
    List<Map<String, dynamic>> items,
  ) async {
    final json = await _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/catalog/categories/reorder'),
        headers: _authHeaders,
        body: jsonEncode({'items': items}),
      ),
    );
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> getAdminProducts({
    String? search,
    String? categoryId,
    String? productType,
    bool? isActive,
    String? sortBy,
    String? sortDir,
    int page = 1,
    int limit = 25,
  }) async {
    final query = <String, String>{
      'page': '$page',
      'limit': '$limit',
    };
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    if (categoryId != null && categoryId.isNotEmpty) {
      query['categoryId'] = categoryId;
    }
    if (productType != null && productType.isNotEmpty) {
      query['productType'] = productType;
    }
    if (isActive != null) {
      query['isActive'] = isActive ? 'true' : 'false';
    }
    if (sortBy != null && sortBy.isNotEmpty) {
      query['sortBy'] = sortBy;
    }
    if (sortDir != null && sortDir.isNotEmpty) {
      query['sortDir'] = sortDir;
    }
    final json = await _authorizedGet('/admin/catalog/products', query: query);
    return (json['data'] as Map<String, dynamic>?) ??
        {'items': <dynamic>[], 'total': 0, 'page': 1, 'limit': limit, 'totalPages': 1};
  }

  Future<Map<String, dynamic>> getAdminProductDetail(String productId) async {
    final json = await _authorizedGet('/admin/catalog/products/$productId');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> getAdminProductFormContext({
    String? productId,
    String? categoryId,
  }) async {
    final String path;
    if (productId != null && productId.isNotEmpty) {
      path = '/admin/catalog/products/$productId/edit-context';
    } else if (categoryId != null && categoryId.isNotEmpty) {
      path =
          '/admin/catalog/products/form-context?categoryId=${Uri.encodeQueryComponent(categoryId)}';
    } else {
      path = '/admin/catalog/products/form-context';
    }
    final json = await _authorizedGet(path);
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> createAdminProduct(
    Map<String, dynamic> payload,
  ) async {
    final res = await _authorizedRequest(
      () => _http.post(
        Uri.parse('$baseUrl/admin/catalog/products'),
        headers: _authHeaders,
        body: jsonEncode(payload),
      ),
      invalidateGetCache: false,
    );
    invalidateCache('/admin/catalog');
    invalidateCache('/admin/dashboard');
    return res;
  }

  Future<Map<String, dynamic>> updateAdminProduct(
    String productId,
    Map<String, dynamic> payload,
  ) async {
    final res = await _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/catalog/products/$productId'),
        headers: _authHeaders,
        body: jsonEncode(payload),
      ),
      invalidateGetCache: false,
    );
    invalidateCache('/admin/catalog');
    invalidateCache('/admin/dashboard');
    return res;
  }

  Future<Map<String, dynamic>> updateAdminProductStatus(
    String productId,
    bool isActive,
  ) async {
    final res = await _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/catalog/products/$productId/status'),
        headers: _authHeaders,
        body: jsonEncode({'isActive': isActive}),
      ),
      invalidateGetCache: false,
    );
    invalidateCache('/admin/catalog');
    invalidateCache('/admin/dashboard');
    return res;
  }

  Future<Map<String, dynamic>> deleteAdminProduct(String productId) async {
    final res = await _authorizedRequest(
      () => _http.delete(
        Uri.parse('$baseUrl/admin/catalog/products/$productId'),
        headers: _authHeaders,
      ),
      invalidateGetCache: false,
    );
    invalidateCache('/admin/catalog');
    invalidateCache('/admin/dashboard');
    return res;
  }

  Future<List<dynamic>> getAdminPricingCatalog({String? search}) async {
    final query = <String, String>{};
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    final json = await _authorizedGet(
      '/admin/catalog/pricing-tiers',
      query: query.isEmpty ? null : query,
    );
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> createPricingTier(
    String productId, {
    required int minQty,
    int? maxQty,
    required double unitPrice,
  }) {
    return _authorizedRequest(
      () => _http.post(
        Uri.parse('$baseUrl/admin/catalog/products/$productId/pricing-tiers'),
        headers: _authHeaders,
        body: jsonEncode({
          'minQty': minQty,
          'maxQty': maxQty,
          'unitPrice': unitPrice,
        }),
      ),
    );
  }

  Future<Map<String, dynamic>> updatePricingTier(
    String tierId, {
    required int minQty,
    int? maxQty,
    required double unitPrice,
  }) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/catalog/pricing-tiers/$tierId'),
        headers: _authHeaders,
        body: jsonEncode({
          'minQty': minQty,
          'maxQty': maxQty,
          'unitPrice': unitPrice,
        }),
      ),
    );
  }

  Future<Map<String, dynamic>> deletePricingTier(String tierId) {
    return _authorizedRequest(
      () => _http.delete(
        Uri.parse('$baseUrl/admin/catalog/pricing-tiers/$tierId'),
        headers: _authHeaders,
      ),
    );
  }

  Future<Map<String, dynamic>> getOrderDetail(String orderId) async {
    final json = await _authorizedGet('/admin/orders/$orderId');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  // =========================================================================
  // PHASE 2B: BUILD YOUR OWN SALAD (BYOS) MANAGEMENT
  // =========================================================================

  Future<Map<String, dynamic>> getAdminByosOverview() async {
    final json = await _authorizedGet('/admin/byos/overview');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> getAdminByosSettings() async {
    final json = await _authorizedGet('/admin/byos/settings');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> updateAdminByosSettings({
    required double baseSaladPrice,
  }) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/byos/settings'),
        headers: _authHeaders,
        body: jsonEncode({'baseSaladPrice': baseSaladPrice}),
      ),
    );
  }

  // =========================================================================
  // PHASE 2C: SUPABASE MEDIA UPLOAD & WEBSITE BANNERS
  // =========================================================================

  Future<Map<String, dynamic>> getAdminMediaStatus() async {
    final json = await _authorizedGet('/admin/media/status');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> uploadAdminMedia({
    required String folder,
    required List<int> bytes,
    required String filename,
    String? replaceUrl,
  }) {
    return _authorizedRequest(() async {
      final req = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/admin/media/upload'),
      );
      if (_accessToken != null && _accessToken!.isNotEmpty) {
        req.headers['Authorization'] = 'Bearer $_accessToken';
      }
      req.fields['folder'] = folder;
      if (replaceUrl != null && replaceUrl.trim().isNotEmpty) {
        req.fields['replaceUrl'] = replaceUrl.trim();
      }
      req.files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: filename),
      );
      final streamed = await _http.send(req);
      return http.Response.fromStream(streamed);
    });
  }

  Future<Map<String, dynamic>> deleteAdminMedia(String urlOrPath) {
    return _authorizedRequest(
      () => _http.delete(
        Uri.parse('$baseUrl/admin/media/object'),
        headers: _authHeaders,
        body: jsonEncode({'urlOrPath': urlOrPath}),
      ),
    );
  }

  Future<Map<String, dynamic>> getWebsiteBanners() async {
    final json = await _authorizedGet('/admin/media/website-banners');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> updateWebsiteBanners(
    Map<String, String> payload,
  ) {
    return _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/media/website-banners'),
        headers: _authHeaders,
        body: jsonEncode(payload),
      ),
    );
  }

  Future<Map<String, dynamic>> getHeroBanners() async {
    final json = await _authorizedGet('/admin/media/hero-banners');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> updateHeroBanners({
    List<Map<String, dynamic>>? desktop,
    List<Map<String, dynamic>>? mobile,
  }) async {
    final body = <String, dynamic>{};
    if (desktop != null) body['desktop'] = desktop;
    if (mobile != null) body['mobile'] = mobile;
    final json = await _authorizedRequest(
      () => _http.put(
        Uri.parse('$baseUrl/admin/media/hero-banners'),
        headers: _authHeaders,
        body: jsonEncode(body),
      ),
    );
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> getWebsiteSections() async {
    final json = await _authorizedGet('/admin/media/website-sections');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> updateWebsiteSections(
    Map<String, dynamic> payload,
  ) async {
    final json = await _authorizedRequest(
      () => _http.put(
        Uri.parse('$baseUrl/admin/media/website-sections'),
        headers: _authHeaders,
        body: jsonEncode(payload),
      ),
    );
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<List<Map<String, dynamic>>> getPromotionalBanners() async {
    final json = await _authorizedGet('/admin/media/promotional-banners');
    return ((json['data'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  Future<List<Map<String, dynamic>>> updatePromotionalBanners(
    List<Map<String, dynamic>> banners,
  ) async {
    final json = await _authorizedRequest(
      () => _http.put(
        Uri.parse('$baseUrl/admin/media/promotional-banners'),
        headers: _authHeaders,
        body: jsonEncode({'banners': banners}),
      ),
    );
    invalidateCache('/admin/media');
    return ((json['data'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  Future<List<dynamic>> getCustomizationAddOns() async {
    final json = await _authorizedGet('/admin/catalog/addons');
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<List<dynamic>> updateCustomizationAddOns(
    List<Map<String, dynamic>> items,
  ) async {
    final json = await _authorizedRequest(
      () => _http.put(
        Uri.parse('$baseUrl/admin/catalog/addons'),
        headers: _authHeaders,
        body: jsonEncode({'items': items}),
      ),
    );
    invalidateCache('/admin/catalog');
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> getCategoryAddOns(String categoryId) async {
    final json = await _authorizedGet('/admin/catalog/categories/$categoryId/addons');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> updateCategoryAddOns(
    String categoryId,
    List<Map<String, dynamic>> items,
  ) async {
    final json = await _authorizedRequest(
      () => _http.put(
        Uri.parse('$baseUrl/admin/catalog/categories/$categoryId/addons'),
        headers: _authHeaders,
        body: jsonEncode({'items': items}),
      ),
    );
    invalidateCache('/admin/catalog');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<List<dynamic>> getCatalogInventoryItems() async {
    final json = await _authorizedGet('/admin/catalog/inventory-items');
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<List<Map<String, dynamic>>> getIngredientLibraryCategories() async {
    final json =
        await _authorizedGet('/admin/catalog/ingredient-library/categories');
    return ((json['data'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  Future<Map<String, dynamic>> getIngredientLibrary({
    String? categoryId,
    bool includeHidden = true,
  }) async {
    final query = <String, String>{};
    if (categoryId != null && categoryId.trim().isNotEmpty) {
      query['categoryId'] = categoryId.trim();
    }
    if (!includeHidden) {
      query['includeHidden'] = 'false';
    }
    final json = await _authorizedGet(
      '/admin/catalog/ingredient-library',
      query: query.isEmpty ? null : query,
    );
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> duplicateIngredientLibrary({
    String? sourceCategoryId,
    required String targetCategoryId,
  }) async {
    final json = await _authorizedRequest(
      () => _http.post(
        Uri.parse('$baseUrl/admin/catalog/ingredient-library/duplicate'),
        headers: _authHeaders,
        body: jsonEncode({
          if (sourceCategoryId != null && sourceCategoryId.trim().isNotEmpty)
            'sourceCategoryId': sourceCategoryId.trim(),
          'targetCategoryId': targetCategoryId.trim(),
        }),
      ),
    );
    invalidateCache('/admin/catalog');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> addIngredientLibraryGroup(
    String label, {
    String? categoryId,
  }) async {
    final json = await _authorizedRequest(
      () => _http.post(
        Uri.parse('$baseUrl/admin/catalog/ingredient-library/groups'),
        headers: _authHeaders,
        body: jsonEncode({
          'label': label,
          if (categoryId != null && categoryId.trim().isNotEmpty)
            'categoryId': categoryId.trim(),
        }),
      ),
    );
    invalidateCache('/admin/catalog');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> renameIngredientLibraryGroup(
    String groupKey,
    String label, {
    String? categoryId,
  }) async {
    final json = await _authorizedRequest(
      () => _http.patch(
        Uri.parse(
          '$baseUrl/admin/catalog/ingredient-library/groups/${Uri.encodeComponent(groupKey)}',
        ),
        headers: _authHeaders,
        body: jsonEncode({
          'label': label,
          if (categoryId != null && categoryId.trim().isNotEmpty)
            'categoryId': categoryId.trim(),
        }),
      ),
    );
    invalidateCache('/admin/catalog');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> deleteIngredientLibraryGroup(
    String groupKey, {
    String? categoryId,
  }) async {
    final uri = Uri.parse(
      '$baseUrl/admin/catalog/ingredient-library/groups/${Uri.encodeComponent(groupKey)}',
    ).replace(
      queryParameters: (categoryId != null && categoryId.trim().isNotEmpty)
          ? {'categoryId': categoryId.trim()}
          : null,
    );
    final json = await _authorizedRequest(
      () => _http.delete(uri, headers: _authHeaders),
    );
    invalidateCache('/admin/catalog');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> addIngredientLibraryItem({
    required String name,
    required String groupKey,
    required String imagePath,
    double? price,
    int? grams,
    String? categoryId,
    String? inventoryItemId,
    String? unitOfMeasure,
  }) async {
    final json = await _authorizedRequest(
      () => _http.post(
        Uri.parse('$baseUrl/admin/catalog/ingredient-library/items'),
        headers: _authHeaders,
        body: jsonEncode({
          'name': name,
          'groupKey': groupKey,
          'imagePath': imagePath,
          if (price != null) 'price': price,
          if (grams != null) 'grams': grams,
          if (categoryId != null && categoryId.trim().isNotEmpty)
            'categoryId': categoryId.trim(),
          if (inventoryItemId != null && inventoryItemId.trim().isNotEmpty)
            'inventoryItemId': inventoryItemId.trim(),
          if (unitOfMeasure != null && unitOfMeasure.trim().isNotEmpty)
            'unitOfMeasure': unitOfMeasure.trim(),
        }),
      ),
    );
    invalidateCache('/admin/catalog');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> updateIngredientLibraryItem(
    String itemId, {
    required String name,
    required String imagePath,
    bool? isVisible,
    double? price,
    int? grams,
    String? categoryId,
    String? inventoryItemId,
    bool clearInventoryLink = false,
    String? unitOfMeasure,
  }) async {
    final payload = <String, dynamic>{
      'name': name,
      'imagePath': imagePath,
    };
    if (isVisible != null) {
      payload['isVisible'] = isVisible;
    }
    if (price != null) {
      payload['price'] = price;
    }
    if (grams != null) {
      payload['grams'] = grams;
    }
    if (categoryId != null && categoryId.trim().isNotEmpty) {
      payload['categoryId'] = categoryId.trim();
    }
    if (clearInventoryLink) {
      payload['inventoryItemId'] = null;
    } else if (inventoryItemId != null && inventoryItemId.trim().isNotEmpty) {
      payload['inventoryItemId'] = inventoryItemId.trim();
    }
    if (unitOfMeasure != null && unitOfMeasure.trim().isNotEmpty) {
      payload['unitOfMeasure'] = unitOfMeasure.trim();
    }
    final json = await _authorizedRequest(
      () => _http.patch(
        Uri.parse('$baseUrl/admin/catalog/ingredient-library/items/$itemId'),
        headers: _authHeaders,
        body: jsonEncode(payload),
      ),
    );
    invalidateCache('/admin/catalog');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> deleteIngredientLibraryItem(
    String itemId, {
    String? categoryId,
  }) async {
    final uri = Uri.parse(
      '$baseUrl/admin/catalog/ingredient-library/items/$itemId',
    ).replace(
      queryParameters: (categoryId != null && categoryId.trim().isNotEmpty)
          ? {'categoryId': categoryId.trim()}
          : null,
    );
    final json = await _authorizedRequest(
      () => _http.delete(uri, headers: _authHeaders),
    );
    invalidateCache('/admin/catalog');
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }
}
