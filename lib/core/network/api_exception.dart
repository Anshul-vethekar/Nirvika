/// A single, uniform error shape for the whole app.
///
/// [code] mirrors the backend error envelope where present (`VALIDATION_ERROR`,
/// `BAD_CREDENTIALS`, ...); [message] is the human-readable backend message when the
/// server sent one, otherwise a helpful client-side message.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.fieldErrors = const {},
  });

  final String code;
  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;

  /// True when the failure was purely a connectivity/timeout problem.
  bool get isConnectivityIssue =>
      code == 'CONNECT_TIMEOUT' || code == 'NETWORK_ERROR' || code == 'RECEIVE_TIMEOUT';

  bool get isUnauthorized => statusCode == 401 || code == 'UNAUTHENTICATED';

  @override
  String toString() => 'ApiException($code, status=$statusCode): $message';
}
