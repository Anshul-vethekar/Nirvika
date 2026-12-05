import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirvika_mobile/core/network/api_client.dart';
import 'package:nirvika_mobile/core/network/api_exception.dart';

/// The error mapping is the contract that guarantees the UI always has a real
/// backend `message` (or an honest client-side one) to show — never a silent failure.
void main() {
  group('ApiClient.mapDioError', () {
    test('maps a connection timeout to CONNECT_TIMEOUT', () {
      final e = DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.connectionTimeout,
      );
      final api = ApiClient.mapDioError(e);
      expect(api.code, 'CONNECT_TIMEOUT');
      expect(api.isConnectivityIssue, isTrue);
    });

    test('maps a connection error to NETWORK_ERROR with an unreachable message', () {
      final e = DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.connectionError,
      );
      final api = ApiClient.mapDioError(e);
      expect(api.code, 'NETWORK_ERROR');
      expect(api.message.toLowerCase(), contains('unreachable'));
    });

    test('surfaces backend code, message and fieldErrors on a bad response', () {
      final req = RequestOptions(path: '/x');
      final e = DioException(
        requestOptions: req,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: req,
          statusCode: 400,
          data: {
            'code': 'VALIDATION_ERROR',
            'message': 'Phone number is invalid',
            'fieldErrors': {'phone': 'invalid'},
          },
        ),
      );
      final api = ApiClient.mapDioError(e);
      expect(api.code, 'VALIDATION_ERROR');
      expect(api.message, 'Phone number is invalid');
      expect(api.statusCode, 400);
      expect(api.fieldErrors['phone'], 'invalid');
    });

    test('falls back to HTTP_<status> when the body is not a map', () {
      final req = RequestOptions(path: '/x');
      final e = DioException(
        requestOptions: req,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: req,
          statusCode: 500,
          data: 'internal error',
        ),
      );
      expect(ApiClient.mapDioError(e).code, 'HTTP_500');
    });
  });

  group('ApiException', () {
    test('flags a 401 as unauthorized', () {
      const api = ApiException(code: 'UNAUTHENTICATED', message: 'x', statusCode: 401);
      expect(api.isUnauthorized, isTrue);
    });

    test('does not treat a validation error as a connectivity issue', () {
      const api = ApiException(
        code: 'VALIDATION_ERROR',
        message: 'x',
        statusCode: 400,
      );
      expect(api.isConnectivityIssue, isFalse);
    });
  });
}
