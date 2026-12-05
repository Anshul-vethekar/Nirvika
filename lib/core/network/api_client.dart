import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../services/secure_storage.dart';
import 'api_exception.dart';

/// Thin, well-behaved wrapper around a single [Dio] instance.
///
/// Responsibilities:
///  * prefix every call with `/api/v1`,
///  * attach `Authorization: Bearer <accessToken>`,
///  * transparently refresh-and-retry once on a 401,
///  * normalise every failure into an [ApiException] carrying the backend `message`.
class ApiClient {
  ApiClient({
    required TokenStore tokenStore,
    Dio? dio,
    String? baseUrl,
    this.onAuthFailure,
  })  : _tokens = tokenStore,
        _dio = dio ?? Dio(),
        _baseUrl = baseUrl ?? AppConfig.apiBaseUrl {
    _dio.options = _dio.options.copyWith(
      baseUrl: _baseUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      responseType: ResponseType.json,
      headers: {'Accept': 'application/json'},
    );
    _dio.interceptors.add(_AuthInterceptor(this));
  }

  final TokenStore _tokens;
  final Dio _dio;
  final String _baseUrl;

  /// Invoked when the session can no longer be refreshed, so the app can log out.
  final void Function()? onAuthFailure;

  static const String apiPrefix = '/api/v1';

  TokenStore get tokens => _tokens;

  /// A bare client (no interceptors) used for the refresh exchange itself.
  Dio refreshClient() => Dio(BaseOptions(
        baseUrl: _baseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        responseType: ResponseType.json,
        headers: {'Accept': 'application/json'},
      ));

  String _url(String path) => '$_baseUrl$apiPrefix$path';

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _run(() => _dio.get<dynamic>(_url(path), queryParameters: query));

  Future<dynamic> post(String path, {Object? data, Map<String, dynamic>? query}) =>
      _run(() => _dio.post<dynamic>(_url(path), data: data, queryParameters: query));

  Future<dynamic> put(String path, {Object? data}) =>
      _run(() => _dio.put<dynamic>(_url(path), data: data));

  Future<dynamic> patch(String path, {Object? data}) =>
      _run(() => _dio.patch<dynamic>(_url(path), data: data));

  Future<dynamic> delete(String path, {Object? data}) =>
      _run(() => _dio.delete<dynamic>(_url(path), data: data));

  Future<dynamic> _run(Future<Response<dynamic>> Function() action) async {
    try {
      final response = await action();
      return response.data;
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  /// Maps a raw [DioException] to a uniform [ApiException].
  static ApiException mapDioError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiException(
          code: 'CONNECT_TIMEOUT',
          message: 'The server took too long to respond. Check your connection.',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          code: 'NETWORK_ERROR',
          message: 'Backend unreachable. Check your connection or the server address.',
        );
      case DioExceptionType.badCertificate:
        return const ApiException(
          code: 'BAD_CERTIFICATE',
          message: 'The server certificate could not be verified.',
        );
      case DioExceptionType.cancel:
        return const ApiException(code: 'CANCELLED', message: 'Request cancelled.');
      case DioExceptionType.badResponse:
        return _fromResponse(e.response);
      case DioExceptionType.unknown:
        return ApiException(
          code: 'NETWORK_ERROR',
          message: e.message ?? 'Backend unreachable.',
        );
    }
  }

  static ApiException _fromResponse(Response<dynamic>? response) {
    final status = response?.statusCode;
    final data = response?.data;
    if (data is Map) {
      final code = data['code'] as String? ?? 'HTTP_$status';
      final message = data['message'] as String? ?? _fallbackMessage(status);
      final fields = <String, String>{};
      final rawFields = data['fieldErrors'];
      if (rawFields is Map) {
        rawFields.forEach((k, v) => fields['$k'] = '$v');
      }
      return ApiException(
        code: code,
        message: message,
        statusCode: status,
        fieldErrors: fields,
      );
    }
    return ApiException(
      code: 'HTTP_$status',
      message: _fallbackMessage(status),
      statusCode: status,
    );
  }

  static String _fallbackMessage(int? status) {
    switch (status) {
      case 400:
        return 'One or more fields are invalid.';
      case 401:
        return 'Authentication is required.';
      case 403:
        return 'You do not have permission to do that.';
      case 404:
        return 'The requested resource was not found.';
      case 409:
        return 'That conflicts with an existing record.';
      case 500:
        return 'Something went wrong on the server.';
      default:
        return 'Request failed${status == null ? '' : ' (HTTP $status)'}.';
    }
  }
}

/// Attaches the bearer token and performs a single refresh-and-retry on 401.
class _AuthInterceptor extends Interceptor {
  _AuthInterceptor(this._client);

  final ApiClient _client;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    final token = await _client.tokens.readAccessToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final status = err.response?.statusCode;
    final alreadyRetried = err.requestOptions.extra['retried'] == true;
    final isAuthEndpoint = err.requestOptions.path.contains('/auth/');

    if (status != 401 || alreadyRetried || isAuthEndpoint) {
      handler.next(err);
      return;
    }

    final refreshed = await _tryRefresh();
    if (!refreshed) {
      _client.onAuthFailure?.call();
      handler.next(err);
      return;
    }

    final options = err.requestOptions;
    options.extra['retried'] = true;
    final token = await _client.tokens.readAccessToken();
    options.headers['Authorization'] = 'Bearer $token';
    try {
      final response = await _client.refreshClient().fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  Future<bool> _tryRefresh() async {
    final refresh = await _client.tokens.readRefreshToken();
    if (refresh == null || refresh.isEmpty) return false;
    try {
      final response = await _client.refreshClient().post<dynamic>(
            '${ApiClient.apiPrefix}/auth/refresh',
            data: {'refreshToken': refresh},
          );
      final data = response.data;
      if (data is Map && data['accessToken'] is String) {
        await _client.tokens.saveTokens(
          accessToken: data['accessToken'] as String,
          refreshToken: data['refreshToken'] as String? ?? refresh,
        );
        return true;
      }
      return false;
    } on DioException {
      return false;
    }
  }
}
