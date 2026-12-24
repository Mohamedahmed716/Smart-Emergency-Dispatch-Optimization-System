import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/core/network/debug_logging_interceptor.dart';

class _RecordingErrorHandler extends ErrorInterceptorHandler {
  DioException? error;

  @override
  void next(DioException err) => error = err;
}

void main() {
  final originalDebugPrint = debugPrint;
  late List<String> messages;

  setUp(() {
    messages = <String>[];
    debugPrint = (message, {wrapWidth}) => messages.add(message ?? '');
  });

  tearDown(() => debugPrint = originalDebugPrint);

  String output() => messages.join('\n');

  test('redacts credentials in request headers', () {
    final options = RequestOptions(
      path: '/api/auth/me',
      method: 'GET',
      headers: <String, dynamic>{
        'Authorization': 'Bearer request-secret',
        'authorization': 'Bearer lowercase-secret',
        'X-Request-Id': 'req-1',
      },
    );

    const DebugLoggingInterceptor().onRequest(
      options,
      RequestInterceptorHandler(),
    );

    expect(output(), contains('GET'));
    expect(output(), contains('/api/auth/me'));
    expect(output(), contains('[redacted]'));
    expect(output(), contains('req-1'));
    expect(output(), isNot(contains('request-secret')));
    expect(output(), isNot(contains('lowercase-secret')));
  });

  test('logs only the response summary', () {
    final options = RequestOptions(path: '/api/incidents', method: 'GET');
    final response = Response(
      requestOptions: options,
      statusCode: 200,
      data: <String, Object?>{'password': 'body-secret'},
    );

    const DebugLoggingInterceptor().onResponse(
      response,
      ResponseInterceptorHandler(),
    );

    expect(output(), contains('200 GET /api/incidents'));
    expect(output(), isNot(contains('body-secret')));
  });

  test('redacts credentials in error headers', () {
    final options = RequestOptions(
      path: '/api/incidents',
      method: 'POST',
      headers: <String, dynamic>{'Authorization': 'Bearer error-secret'},
    );
    final error = DioException(
      requestOptions: options,
      type: DioExceptionType.badResponse,
      response: Response(requestOptions: options, statusCode: 401),
    );

    final handler = _RecordingErrorHandler();
    const DebugLoggingInterceptor().onError(error, handler);

    expect(handler.error, same(error));
    expect(output(), contains('badResponse (401)'));
    expect(output(), contains('[redacted]'));
    expect(output(), isNot(contains('error-secret')));
  });
}
