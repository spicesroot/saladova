class AdminApiException implements Exception {
  final String message;
  final int? statusCode;
  final bool isNetworkError;

  const AdminApiException(
    this.message, {
    this.statusCode,
    this.isNetworkError = false,
  });

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isRateLimited => statusCode == 429;
  bool get isServerError => statusCode != null && statusCode! >= 500;

  @override
  String toString() => message;
}
