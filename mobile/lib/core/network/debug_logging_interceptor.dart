import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Prints request summaries in debug builds only.
///
/// Headers are redacted where they carry credentials. Bodies are never logged:
/// incident descriptions and locations are personal data.
final class DebugLoggingInterceptor extends Interceptor {
  const DebugLoggingInterceptor();

  static const String _redacted = '[redacted]';
  static const Set<String> _sensitiveHeaders = {
    'authorization',
    'cookie',
    'set-cookie',
  };

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    debugPrint('→ ${options.method} ${options.uri}');
    debugPrint('  headers: ${_safeHeaders(options.headers)}');
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final request = response.requestOptions;
    debugPrint('← ${response.statusCode} ${request.method} ${request.uri}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final request = err.requestOptions;
    final status = err.response?.statusCode;
    debugPrint(
      '! ${err.type.name}${status == null ? '' : ' ($status)'} '
      '${request.method} ${request.uri}',
    );
    debugPrint('  headers: ${_safeHeaders(request.headers)}');
    handler.next(err);
  }

  Map<String, Object?> _safeHeaders(Map<String, Object?> headers) =>
      headers.map(
        (key, value) => MapEntry(
          key,
          _sensitiveHeaders.contains(key.toLowerCase()) ? _redacted : value,
        ),
      );
}
