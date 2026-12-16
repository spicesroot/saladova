import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/delivery_config.dart';
import '../domain/customer_profile.dart';

class SaladovaApiException implements Exception {
  final String message;
  final int? statusCode;

  const SaladovaApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class SaladovaApiClient {
  final String baseUrl;
  String? _accessToken;
  String? _refreshToken;
  Future<void> Function(String accessToken, String refreshToken)? onTokensRefreshed;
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
    if (kIsWeb) {
      return 'http://localhost:3000/api/v1';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000/api/v1';
    }
    return 'http://127.0.0.1:3000/api/v1';
  }

  SaladovaApiClient({String? baseUrl}) : baseUrl = baseUrl ?? defaultBaseUrl;

  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;

  void setAccessToken(String? token) {
    _accessToken = token;
  }

  void setTokens({String? accessToken, String? refreshToken}) {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (_accessToken != null && _accessToken!.isNotEmpty)
          'Authorization': 'Bearer $_accessToken',
      };

  Map<String, dynamic> _decodeResponseMap(http.Response res) {
    dynamic decoded;
    try {
      decoded = jsonDecode(res.body);
    } catch (_) {
      throw SaladovaApiException(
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
          : (rawMsg?.toString() ?? 'Request failed (${res.statusCode}).');
      throw SaladovaApiException(message, statusCode: res.statusCode);
    }
    return map;
  }

  Future<bool> _tryRefreshCustomerSession() async {
    final rt = _refreshToken;
    if (rt == null || rt.isEmpty) return false;
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/customer/refresh-token'),
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'refreshToken': rt}),
      );
      if (res.statusCode < 200 || res.statusCode >= 300) {
        if (onSessionExpired != null) await onSessionExpired!();
        return false;
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final newAccess = data['accessToken']?.toString();
      final newRefresh = data['refreshToken']?.toString() ?? rt;
      if (newAccess == null || newAccess.isEmpty) return false;
      _accessToken = newAccess;
      _refreshToken = newRefresh;
      if (onTokensRefreshed != null) {
        await onTokensRefreshed!(newAccess, newRefresh);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> _authorizedRequest(
    Future<http.Response> Function() requestFn,
  ) async {
    http.Response res = await requestFn();
    if (res.statusCode == 401 && await _tryRefreshCustomerSession()) {
      res = await requestFn();
    }
    return _decodeResponseMap(res);
  }

  // Auth
  Future<Map<String, dynamic>> sendOtp(String phone) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/customer/send-otp'),
      headers: _headers,
      body: jsonEncode({'phone': phone}),
    );
    return _decodeResponseMap(res);
  }

  Future<Map<String, dynamic>> verifyOtp(String phone, String otp) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/customer/verify-otp'),
      headers: _headers,
      body: jsonEncode({'phone': phone, 'otp': otp}),
    );
    final data = _decodeResponseMap(res);
    if (data['tokens'] is Map<String, dynamic>) {
      final tokens = data['tokens'] as Map<String, dynamic>;
      final access = tokens['accessToken']?.toString();
      final refresh = tokens['refreshToken']?.toString();
      if (access != null && access.isNotEmpty) {
        setTokens(accessToken: access, refreshToken: refresh);
      }
    }
    return data;
  }

  Future<Map<String, dynamic>> refreshCustomerToken(String refreshToken) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/customer/refresh-token'),
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({'refreshToken': refreshToken}),
    );
    final data = _decodeResponseMap(res);
    final access = data['accessToken']?.toString();
    final nextRefresh = data['refreshToken']?.toString() ?? refreshToken;
    if (access != null && access.isNotEmpty) {
      setTokens(accessToken: access, refreshToken: nextRefresh);
    }
    return data;
  }

  Future<CustomerProfile> getCustomerProfile() async {
    final map = await _authorizedRequest(
      () => http.get(Uri.parse('$baseUrl/auth/customer/me'), headers: _headers),
    );
    final customerJson = map['customer'];
    if (customerJson is! Map<String, dynamic>) {
      throw const SaladovaApiException('Invalid customer profile payload.');
    }
    return CustomerProfile.fromJson(customerJson);
  }

  Future<CustomerProfile> updateCustomerProfile({
    required String fullName,
    String? email,
    String? wellnessGoal,
  }) async {
    final trimmedEmail = email?.trim();
    final map = await _authorizedRequest(
      () => http.patch(
        Uri.parse('$baseUrl/auth/customer/profile'),
        headers: _headers,
        body: jsonEncode({
          'fullName': fullName.trim(),
          'email': (trimmedEmail == null || trimmedEmail.isEmpty) ? null : trimmedEmail,
          if (wellnessGoal != null && wellnessGoal.isNotEmpty) 'wellnessGoal': wellnessGoal,
        }),
      ),
    );
    final customerJson = map['customer'];
    if (customerJson is! Map<String, dynamic>) {
      throw const SaladovaApiException('Invalid updated profile payload.');
    }
    return CustomerProfile.fromJson(customerJson);
  }

  Future<void> logoutCustomer() async {
    if (_accessToken == null || _accessToken!.isEmpty) return;
    await _authorizedRequest(
      () => http.post(
        Uri.parse('$baseUrl/auth/customer/logout'),
        headers: _headers,
        body: jsonEncode({}),
      ),
    );
  }

  // Public Legal & Support Info
  Future<Map<String, dynamic>> getPublicConfigInfo() async {
    final res = await http.get(
      Uri.parse('$baseUrl/config/public-info'),
      headers: _headers,
    );
    final map = _decodeResponseMap(res);
    return (map['data'] as Map<String, dynamic>?) ?? {};
  }

  // Global Visibility Engine
  Future<Map<String, dynamic>> getVisibilitySchema({String? platform}) async {
    final uri = Uri.parse('$baseUrl/config/visibility${platform != null ? '?platform=$platform' : ''}');
    final res = await http.get(uri, headers: _headers);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // Hero Banners (Desktop Website + Mobile Web/App)
  Future<Map<String, dynamic>> getHeroBanners() async {
    final res = await http.get(Uri.parse('$baseUrl/media/hero-banners'), headers: _headers);
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return (json['data'] as Map<String, dynamic>?) ?? <String, dynamic>{};
  }

  // Website Homepage Sections (Choose Your Favorites, Subscription Banner, Hot Picks, Natural Showcase)
  Future<Map<String, dynamic>> getWebsiteSections() async {
    final res = await http.get(Uri.parse('$baseUrl/media/website-sections'), headers: _headers);
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return (json['data'] as Map<String, dynamic>?) ?? <String, dynamic>{};
  }

  Future<List<dynamic>> getPromotionalBanners() async {
    final res = await http.get(Uri.parse('$baseUrl/media/promotional-banners'), headers: _headers);
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return (json['data'] as List<dynamic>?) ?? <dynamic>[];
  }

  // Customize Your Salad Add-Ons
  Future<List<dynamic>> getCustomizationAddOns() async {
    final res = await http.get(Uri.parse('$baseUrl/catalog/addons'), headers: _headers);
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return (json['data'] as List<dynamic>?) ?? <dynamic>[];
  }

  // Catalog
  Future<List<dynamic>> getCategories() async {
    final res = await http.get(Uri.parse('$baseUrl/catalog/categories'), headers: _headers);
    final json = jsonDecode(res.body);
    return json['data'] as List<dynamic>;
  }

  Future<List<dynamic>> getProducts({String? category, String? search}) async {
    final query = <String, String>{};
    if (category != null) query['category'] = category;
    if (search != null) query['search'] = search;

    final uri = Uri.parse('$baseUrl/catalog/products').replace(queryParameters: query.isEmpty ? null : query);
    final res = await http.get(uri, headers: _headers);
    final json = jsonDecode(res.body);
    return json['data'] as List<dynamic>;
  }

  // BYOS
  Future<List<dynamic>> getByosConfig() async {
    final res = await http.get(Uri.parse('$baseUrl/byos/config'), headers: _headers);
    final json = jsonDecode(res.body);
    return json['data'] as List<dynamic>;
  }

  Future<Map<String, dynamic>> getByosConfigBundle({String? platform}) async {
    final uri = Uri.parse('$baseUrl/byos/config').replace(
      queryParameters: (platform != null && platform.isNotEmpty)
          ? {'platform': platform}
          : null,
    );
    final res = await http.get(uri, headers: _headers);
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return {
      'baseSaladPrice': (json['baseSaladPrice'] as num?)?.toDouble() ?? 249.0,
      'categories': (json['data'] as List<dynamic>?) ?? <dynamic>[],
    };
  }

  Future<Map<String, dynamic>> calculateByos(List<Map<String, dynamic>> selections) async {
    final res = await http.post(
      Uri.parse('$baseUrl/byos/calculate'),
      headers: _headers,
      body: jsonEncode({'selections': selections}),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // Delivery
  Future<Map<String, dynamic>> getActiveKitchen() async {
    final res = await http.get(Uri.parse('$baseUrl/delivery/active-kitchen'), headers: _headers);
    final json = jsonDecode(res.body);
    return json['data'] as Map<String, dynamic>;
  }

  Future<DeliveryConfig> getDeliveryConfig() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/delivery/config'), headers: _headers);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final json = jsonDecode(res.body);
        final data = (json is Map<String, dynamic> && json['data'] is Map<String, dynamic>)
            ? json['data'] as Map<String, dynamic>
            : (json is Map<String, dynamic> ? json : <String, dynamic>{});
        return DeliveryConfig.fromJson(data);
      }
    } catch (_) {}
    return const DeliveryConfig();
  }

  Future<Map<String, dynamic>> validateEligibility(double latitude, double longitude) async {
    final res = await http.post(
      Uri.parse('$baseUrl/delivery/validate-eligibility'),
      headers: _headers,
      body: jsonEncode({'latitude': latitude, 'longitude': longitude}),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // Coupon Validation
  Future<Map<String, dynamic>> validateCoupon(String code, double subtotal) async {
    final res = await http.post(
      Uri.parse('$baseUrl/orders/validate-coupon'),
      headers: _headers,
      body: jsonEncode({'code': code, 'subtotal': subtotal}),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // Subscriptions Engine
  Future<List<dynamic>> getSubscriptionPlans() async {
    final res = await http.get(Uri.parse('$baseUrl/subscriptions/plans'), headers: _headers);
    final json = jsonDecode(res.body);
    return json['data'] as List<dynamic>;
  }

  Future<List<dynamic>> getWellnessGoals() async {
    final res = await http.get(Uri.parse('$baseUrl/subscriptions/wellness-goals'), headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> calculateSubscriptionPrice(String planId, {String? couponCode}) async {
    final res = await http.post(
      Uri.parse('$baseUrl/subscriptions/calculate-price'),
      headers: _headers,
      body: jsonEncode({
        'planId': planId,
        if (couponCode != null) 'couponCode': couponCode,
      }),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> previewSubscriptionSchedule(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$baseUrl/subscriptions/preview-schedule'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createSubscription(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$baseUrl/subscriptions/create'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<List<dynamic>> getCustomerSubscriptions() async {
    final json = await _authorizedRequest(
      () => http.get(
        Uri.parse('$baseUrl/subscriptions/my-subscriptions'),
        headers: _headers,
      ),
    );
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> getSubscriptionSchedule(String subscriptionId) async {
    return _authorizedRequest(
      () => http.get(
        Uri.parse('$baseUrl/subscriptions/$subscriptionId/schedule'),
        headers: _headers,
      ),
    );
  }

  Future<Map<String, dynamic>> mutateSubscriptionDelivery(
    String subscriptionId,
    String dateStr,
    String action, {
    Map<String, dynamic>? newMealSnapshot,
  }) async {
    return _authorizedRequest(
      () => http.patch(
        Uri.parse('$baseUrl/subscriptions/$subscriptionId/deliveries/$dateStr'),
        headers: _headers,
        body: jsonEncode({
          'action': action,
          if (newMealSnapshot != null) 'newMealSnapshot': newMealSnapshot,
        }),
      ),
    );
  }

  Future<Map<String, dynamic>> pauseSubscription(
    String subscriptionId,
    String startDate,
    String endDate, {
    String? reason,
  }) async {
    return _authorizedRequest(
      () => http.post(
        Uri.parse('$baseUrl/subscriptions/$subscriptionId/pause'),
        headers: _headers,
        body: jsonEncode({
          'startDate': startDate,
          'endDate': endDate,
          if (reason != null) 'reason': reason,
        }),
      ),
    );
  }

  Future<Map<String, dynamic>> resumeSubscription(String subscriptionId) async {
    return _authorizedRequest(
      () => http.post(
        Uri.parse('$baseUrl/subscriptions/$subscriptionId/resume'),
        headers: _headers,
        body: jsonEncode({}),
      ),
    );
  }

  Future<Map<String, dynamic>> skipSubscriptionDelivery(
    String subscriptionId,
    String deliveryDate, {
    String? reason,
  }) async {
    return _authorizedRequest(
      () => http.post(
        Uri.parse('$baseUrl/subscriptions/$subscriptionId/skip'),
        headers: _headers,
        body: jsonEncode({
          'deliveryDate': deliveryDate,
          if (reason != null) 'reason': reason,
        }),
      ),
    );
  }

  Future<Map<String, dynamic>> getRenewalEligibility(String subscriptionId) async {
    return _authorizedRequest(
      () => http.get(
        Uri.parse('$baseUrl/subscriptions/$subscriptionId/renewal-eligibility'),
        headers: _headers,
      ),
    );
  }

  Future<Map<String, dynamic>> renewSubscription(
    String subscriptionId, {
    String? planId,
    String? paymentMethod,
  }) async {
    return _authorizedRequest(
      () => http.post(
        Uri.parse('$baseUrl/subscriptions/$subscriptionId/renew'),
        headers: _headers,
        body: jsonEncode({
          if (planId != null) 'planId': planId,
          if (paymentMethod != null) 'paymentMethod': paymentMethod,
        }),
      ),
    );
  }

  // Customer Address Book
  Future<List<Map<String, dynamic>>> getCustomerAddresses() async {
    final json = await _authorizedRequest(
      () => http.get(Uri.parse('$baseUrl/delivery/addresses'), headers: _headers),
    );
    final raw = (json['data'] as List<dynamic>?) ?? [];
    return raw.whereType<Map<String, dynamic>>().toList();
  }

  Future<Map<String, dynamic>> createCustomerAddress(Map<String, dynamic> payload) async {
    final json = await _authorizedRequest(
      () => http.post(
        Uri.parse('$baseUrl/delivery/addresses'),
        headers: _headers,
        body: jsonEncode(payload),
      ),
    );
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> updateCustomerAddress(String id, Map<String, dynamic> payload) async {
    final json = await _authorizedRequest(
      () => http.patch(
        Uri.parse('$baseUrl/delivery/addresses/$id'),
        headers: _headers,
        body: jsonEncode(payload),
      ),
    );
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<void> deleteCustomerAddress(String id) async {
    await _authorizedRequest(
      () => http.delete(
        Uri.parse('$baseUrl/delivery/addresses/$id'),
        headers: _headers,
      ),
    );
  }

  // Customer Saved Products
  Future<List<Map<String, dynamic>>> getSavedProducts() async {
    final json = await _authorizedRequest(
      () => http.get(Uri.parse('$baseUrl/customer/saved-products'), headers: _headers),
    );
    final raw = (json['data'] as List<dynamic>?) ?? [];
    return raw.whereType<Map<String, dynamic>>().toList();
  }

  Future<Map<String, dynamic>> saveProduct(String productId) async {
    final json = await _authorizedRequest(
      () => http.post(
        Uri.parse('$baseUrl/customer/saved-products'),
        headers: _headers,
        body: jsonEncode({'productId': productId}),
      ),
    );
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<void> removeSavedProduct(String productId) async {
    await _authorizedRequest(
      () => http.delete(
        Uri.parse('$baseUrl/customer/saved-products/${Uri.encodeComponent(productId)}'),
        headers: _headers,
      ),
    );
  }

  // Admin Subscriptions
  Future<Map<String, dynamic>> getAdminSubscriptionDashboard() async {
    final res = await http.get(Uri.parse('$baseUrl/admin/subscriptions/dashboard'), headers: _headers);
    final json = jsonDecode(res.body);
    return json['data'] as Map<String, dynamic>;
  }

  Future<List<dynamic>> getAdminSubscriptions({String? status, String? search}) async {
    final query = <String, String>{};
    if (status != null) query['status'] = status;
    if (search != null) query['search'] = search;
    final uri = Uri.parse('$baseUrl/admin/subscriptions').replace(queryParameters: query.isEmpty ? null : query);
    final res = await http.get(uri, headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> activateAdminSubscription(String subscriptionId) async {
    final res = await http.patch(
      Uri.parse('$baseUrl/admin/subscriptions/$subscriptionId/activate'),
      headers: _headers,
      body: jsonEncode({}),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // Delivery Slots & Order Delivery Options
  Future<List<dynamic>> getDeliverySlots() async {
    final res = await http.get(Uri.parse('$baseUrl/delivery/slots'), headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> getOrderDeliveryOptions({String? date}) async {
    final query = <String, String>{};
    if (date != null && date.isNotEmpty) query['date'] = date;
    final uri = Uri.parse('$baseUrl/delivery/options')
        .replace(queryParameters: query.isEmpty ? null : query);
    final res = await http.get(uri, headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  // Orders
  Future<Map<String, dynamic>> createOrder(Map<String, dynamic> payload) async {
    return _authorizedRequest(
      () => http.post(
        Uri.parse('$baseUrl/orders/create'),
        headers: _headers,
        body: jsonEncode(payload),
      ),
    );
  }

  Future<List<Map<String, dynamic>>> getCustomerOrders() async {
    final json = await _authorizedRequest(
      () => http.get(Uri.parse('$baseUrl/orders/my-orders'), headers: _headers),
    );
    final raw = (json['data'] as List<dynamic>?) ?? [];
    return raw.whereType<Map<String, dynamic>>().toList();
  }

  Future<Map<String, dynamic>> getCustomerOrderById(String orderId) async {
    final json = await _authorizedRequest(
      () => http.get(Uri.parse('$baseUrl/orders/$orderId'), headers: _headers),
    );
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  // -------------------------------------------------------------
  // DAY 4 ADMIN & OPERATIONS API EXTENSIONS
  // -------------------------------------------------------------

  // Customers
  Future<Map<String, dynamic>> getAdminCustomers({String? status, String? search, int? page}) async {
    final query = <String, String>{};
    if (status != null) query['status'] = status;
    if (search != null) query['search'] = search;
    if (page != null) query['page'] = page.toString();
    final uri = Uri.parse('$baseUrl/admin/customers').replace(queryParameters: query.isEmpty ? null : query);
    final res = await http.get(uri, headers: _headers);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getAdminCustomerById(String id) async {
    final res = await http.get(Uri.parse('$baseUrl/admin/customers/$id'), headers: _headers);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateAdminCustomerStatus(String id, String status, String reason) async {
    final res = await http.patch(
      Uri.parse('$baseUrl/admin/customers/$id/status'),
      headers: _headers,
      body: jsonEncode({'status': status, 'reason': reason}),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // Admin Orders
  Future<Map<String, dynamic>> getAdminOrders({String? status, String? search, String? date, String? slotId, int? page}) async {
    final query = <String, String>{};
    if (status != null) query['status'] = status;
    if (search != null) query['search'] = search;
    if (date != null) query['date'] = date;
    if (slotId != null) query['slotId'] = slotId;
    if (page != null) query['page'] = page.toString();
    final uri = Uri.parse('$baseUrl/admin/orders').replace(queryParameters: query.isEmpty ? null : query);
    final res = await http.get(uri, headers: _headers);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getAdminOrderById(String orderId) async {
    final res = await http.get(Uri.parse('$baseUrl/admin/orders/$orderId'), headers: _headers);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateAdminOrderStatus(String orderId, String status, {String? notes}) async {
    final res = await http.patch(
      Uri.parse('$baseUrl/admin/orders/$orderId/status'),
      headers: _headers,
      body: jsonEncode({'status': status, if (notes != null) 'notes': notes}),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // Kitchen Operations
  Future<Map<String, dynamic>> getAdminKitchenDashboard() async {
    final res = await http.get(Uri.parse('$baseUrl/admin/operations/kitchen/dashboard'), headers: _headers);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getAdminKitchenQueue({String? date, String? slotId, String? status}) async {
    final query = <String, String>{};
    if (date != null) query['date'] = date;
    if (slotId != null) query['slotId'] = slotId;
    if (status != null) query['status'] = status;
    final uri = Uri.parse('$baseUrl/admin/operations/kitchen/queue').replace(queryParameters: query.isEmpty ? null : query);
    final res = await http.get(uri, headers: _headers);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> generateAdminKitchenBatch(String deliveryDate, String deliverySlotId) async {
    final res = await http.post(
      Uri.parse('$baseUrl/admin/operations/kitchen/batches/generate'),
      headers: _headers,
      body: jsonEncode({'deliveryDate': deliveryDate, 'deliverySlotId': deliverySlotId}),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<List<dynamic>> getAdminKitchenBatches({String? date}) async {
    final query = <String, String>{};
    if (date != null) query['date'] = date;
    final uri = Uri.parse('$baseUrl/admin/operations/kitchen/batches').replace(queryParameters: query.isEmpty ? null : query);
    final res = await http.get(uri, headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> updateAdminBatchStatus(String batchId, String status, {String? notes}) async {
    final res = await http.patch(
      Uri.parse('$baseUrl/admin/operations/kitchen/batches/$batchId/status'),
      headers: _headers,
      body: jsonEncode({'status': status, if (notes != null) 'notes': notes}),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // Inventory
  Future<List<dynamic>> getAdminInventoryItems({String? category, String? search, bool? lowStockOnly}) async {
    final query = <String, String>{};
    if (category != null) query['category'] = category;
    if (search != null) query['search'] = search;
    if (lowStockOnly == true) query['lowStockOnly'] = 'true';
    final uri = Uri.parse('$baseUrl/admin/inventory/items').replace(queryParameters: query.isEmpty ? null : query);
    final res = await http.get(uri, headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> createAdminInventoryItem(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$baseUrl/admin/inventory/items'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> adjustAdminInventoryStock(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$baseUrl/admin/inventory/adjust'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<List<dynamic>> getAdminInventoryMovements({String? itemId, String? type, int? limit}) async {
    final query = <String, String>{};
    if (itemId != null) query['itemId'] = itemId;
    if (type != null) query['type'] = type;
    if (limit != null) query['limit'] = limit.toString();
    final uri = Uri.parse('$baseUrl/admin/inventory/movements').replace(queryParameters: query.isEmpty ? null : query);
    final res = await http.get(uri, headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> getAdminInventoryValuation() async {
    final res = await http.get(Uri.parse('$baseUrl/admin/inventory/valuation'), headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  // Suppliers & Purchase Orders
  Future<List<dynamic>> getAdminSuppliers() async {
    final res = await http.get(Uri.parse('$baseUrl/admin/operations/suppliers'), headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> createAdminSupplier(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$baseUrl/admin/operations/suppliers'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<List<dynamic>> getAdminPurchaseOrders({String? status}) async {
    final query = <String, String>{};
    if (status != null) query['status'] = status;
    final uri = Uri.parse('$baseUrl/admin/operations/purchase-orders').replace(queryParameters: query.isEmpty ? null : query);
    final res = await http.get(uri, headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> createAdminPurchaseOrder(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$baseUrl/admin/operations/purchase-orders'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> approveAdminPurchaseOrder(String id) async {
    final res = await http.patch(
      Uri.parse('$baseUrl/admin/operations/purchase-orders/$id/approve'),
      headers: _headers,
      body: jsonEncode({}),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> receiveAdminPurchaseOrderStock(String id, Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$baseUrl/admin/operations/purchase-orders/$id/receive'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // Delivery Management
  Future<Map<String, dynamic>> getAdminDeliveryDashboard() async {
    final res = await http.get(Uri.parse('$baseUrl/admin/operations/delivery/dashboard'), headers: _headers);
    final json = jsonDecode(res.body);
    return json['data'] != null ? json['data'] as Map<String, dynamic> : json as Map<String, dynamic>;
  }

  Future<List<dynamic>> getAdminDeliveryPersonnel() async {
    final res = await http.get(Uri.parse('$baseUrl/admin/operations/delivery/personnel'), headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> assignAdminDelivery(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$baseUrl/admin/operations/delivery/assign'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateAdminDeliveryStatus(String assignmentId, String status, {String? failureReason, String? deliveryNotes}) async {
    final res = await http.patch(
      Uri.parse('$baseUrl/admin/operations/delivery/assignments/$assignmentId/status'),
      headers: _headers,
      body: jsonEncode({
        'status': status,
        if (failureReason != null) 'failureReason': failureReason,
        if (deliveryNotes != null) 'deliveryNotes': deliveryNotes,
      }),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // Notifications
  Future<List<dynamic>> getAdminNotificationTemplates() async {
    final res = await http.get(Uri.parse('$baseUrl/admin/notifications/templates'), headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<List<dynamic>> getAdminNotificationLogs({String? eventCode, String? customerId}) async {
    final query = <String, String>{};
    if (eventCode != null) query['eventCode'] = eventCode;
    if (customerId != null) query['customerId'] = customerId;
    final uri = Uri.parse('$baseUrl/admin/notifications/logs').replace(queryParameters: query.isEmpty ? null : query);
    final res = await http.get(uri, headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  // Reports
  Future<Map<String, dynamic>> getAdminSalesReports({String? range}) async {
    final query = <String, String>{};
    if (range != null) query['range'] = range;
    final uri = Uri.parse('$baseUrl/admin/reports/sales').replace(queryParameters: query.isEmpty ? null : query);
    final res = await http.get(uri, headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> getAdminInventoryReports() async {
    final res = await http.get(Uri.parse('$baseUrl/admin/reports/inventory'), headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as Map<String, dynamic>?) ?? {};
  }

  // RBAC Roles & Audit Logs
  Future<List<dynamic>> getAdminRoles() async {
    final res = await http.get(Uri.parse('$baseUrl/admin/roles'), headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<List<dynamic>> getAdminUsers() async {
    final res = await http.get(Uri.parse('$baseUrl/admin/users'), headers: _headers);
    final json = jsonDecode(res.body);
    return (json['data'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> getAdminAuditLogs({int? limit, int? offset}) async {
    final query = <String, String>{};
    if (limit != null) query['limit'] = limit.toString();
    if (offset != null) query['offset'] = offset.toString();
    final uri = Uri.parse('$baseUrl/admin/audit-logs').replace(queryParameters: query.isEmpty ? null : query);
    final res = await http.get(uri, headers: _headers);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // OpenStreetMap Nominatim Forward Search & Reverse Geocoding
  Future<List<Map<String, dynamic>>> searchAddressLocations(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': trimmed,
      'format': 'jsonv2',
      'addressdetails': '1',
      'limit': '6',
    });
    final res = await http.get(uri, headers: {
      'Accept': 'application/json',
      if (!kIsWeb) 'User-Agent': 'SaladovaCustomerApp/1.0',
    });
    if (res.statusCode < 200 || res.statusCode >= 300) return [];
    final decoded = jsonDecode(res.body);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(_normalizeNominatimResult)
        .toList();
  }

  Future<Map<String, dynamic>?> reverseGeocodeLocation(
    double latitude,
    double longitude,
  ) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'lat': latitude.toString(),
      'lon': longitude.toString(),
      'format': 'jsonv2',
      'addressdetails': '1',
    });
    final res = await http.get(uri, headers: {
      'Accept': 'application/json',
      if (!kIsWeb) 'User-Agent': 'SaladovaCustomerApp/1.0',
    });
    if (res.statusCode < 200 || res.statusCode >= 300) return null;
    final decoded = jsonDecode(res.body);
    if (decoded is! Map<String, dynamic>) return null;
    return _normalizeNominatimResult(decoded);
  }

  Map<String, dynamic> _normalizeNominatimResult(Map<String, dynamic> item) {
    final addr = (item['address'] as Map<String, dynamic>?) ?? const {};
    final road = (addr['road'] ?? addr['pedestrian'] ?? addr['residential'] ?? '')
        .toString()
        .trim();
    final neighbourhood = (addr['neighbourhood'] ??
            addr['suburb'] ??
            addr['city_district'] ??
            addr['quarter'] ??
            addr['hamlet'] ??
            '')
        .toString()
        .trim();
    final city = (addr['city'] ??
            addr['town'] ??
            addr['village'] ??
            addr['state_district'] ??
            addr['county'] ??
            '')
        .toString()
        .trim();
    final state = (addr['state'] ?? '').toString().trim();
    final postalCode = (addr['postcode'] ?? '').toString().trim();
    final displayName = (item['display_name'] ?? '').toString().trim();

    final lat = double.tryParse(item['lat']?.toString() ?? '') ?? 0.0;
    final lng = double.tryParse(item['lon']?.toString() ?? '') ?? 0.0;

    final resolvedArea = neighbourhood.isNotEmpty
        ? neighbourhood
        : (road.isNotEmpty
            ? road
            : (city.isNotEmpty ? city : 'Selected Location'));
    final resolvedStreet = road.isNotEmpty
        ? road
        : (neighbourhood.isNotEmpty ? neighbourhood : displayName.split(',').first.trim());

    return {
      'latitude': lat,
      'longitude': lng,
      'displayName': displayName,
      'area': resolvedArea,
      'streetLandmark': resolvedStreet,
      'city': city.isNotEmpty ? city : 'Bengaluru',
      'state': state.isNotEmpty ? state : 'Karnataka',
      'postalCode': postalCode,
    };
  }
}
