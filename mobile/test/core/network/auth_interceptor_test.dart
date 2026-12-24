import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/error/dio_failure_mapper.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/network/auth_interceptor.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';

class MockTokenStore extends Mock implements TokenStore {}

class _FakeAdapter implements HttpClientAdapter {
  int statusCode = 200;
  String body = '{}';
  RequestOptions? lastRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    return ResponseBody.fromString(
      body,
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late MockTokenStore tokenStore;
  late _FakeAdapter adapter;
  late Dio dio;
  late int expirations;

  setUp(() {
    tokenStore = MockTokenStore();
    adapter = _FakeAdapter();
    expirations = 0;
    dio = Dio()..httpClientAdapter = adapter;
    dio.interceptors.add(
      AuthInterceptor(
        tokenStore: tokenStore,
        onSessionExpired: () {
          expirations++;
        },
      ),
    );
  });

  test('adds the Bearer token to protected requests', () async {
    when(() => tokenStore.read()).thenAnswer((_) async => 'jwt-token');

    await dio.get<dynamic>('/api/auth/me');

    expect(adapter.lastRequest?.headers['Authorization'], 'Bearer jwt-token');
  });

  test('leaves public requests without a token', () async {
    when(() => tokenStore.read()).thenAnswer((_) async => 'jwt-token');

    await dio.get<dynamic>(
      '/api/auth/login',
      options: Options(extra: {'public': true}),
    );

    expect(adapter.lastRequest?.headers['Authorization'], isNull);
    verifyNever(() => tokenStore.read());
  });

  test('marks sign-in requests as public and skips token attachment', () async {
    when(() => tokenStore.read()).thenAnswer((_) async => 'jwt-token');

    await dio.post<dynamic>(
      '/api/auth/login',
      data: {'email': 'a@b.com', 'password': 'secret12'},
      options: Options(extra: {'public': true}),
    );

    expect(adapter.lastRequest?.extra['public'], isTrue);
    expect(adapter.lastRequest?.headers['Authorization'], isNull);
    verifyNever(() => tokenStore.read());
  });

  test('marks sign-up requests as public and skips token attachment', () async {
    when(() => tokenStore.read()).thenAnswer((_) async => 'jwt-token');

    await dio.post<dynamic>(
      '/api/auth/register',
      data: {
        'name': 'Sara',
        'email': 'a@b.com',
        'password': 'secret12',
        'role': 'citizen',
      },
      options: Options(extra: {'public': true}),
    );

    expect(adapter.lastRequest?.extra['public'], isTrue);
    expect(adapter.lastRequest?.headers['Authorization'], isNull);
    verifyNever(() => tokenStore.read());
  });

  test('ends the session on a 401 for a protected request', () async {
    when(() => tokenStore.read()).thenAnswer((_) async => 'jwt-token');
    adapter.statusCode = 401;

    await expectLater(
      dio.get<dynamic>('/api/auth/me'),
      throwsA(isA<DioException>()),
    );

    expect(expirations, 1);
  });

  test('does not end the session on a public 401', () async {
    adapter.statusCode = 401;

    await expectLater(
      dio.get<dynamic>(
        '/api/auth/login',
        options: Options(extra: {'public': true}),
      ),
      throwsA(isA<DioException>()),
    );

    expect(expirations, 0);
  });

  test('maps a public INVALID_CREDENTIALS 401 without ending the session', () async {
    adapter.statusCode = 401;
    adapter.body =
        '{"error":{"code":"INVALID_CREDENTIALS","message":"Wrong password."}}';

    DioException? thrown;
    try {
      await dio.post<dynamic>(
        '/api/auth/login',
        options: Options(extra: {'public': true}),
      );
    } on DioException catch (e) {
      thrown = e;
    }

    expect(thrown, isNotNull);
    expect(mapDioExceptionToFailure(thrown!), isA<InvalidCredentialsFailure>());
    expect(expirations, 0);
  });

  test('does not end the session on a public sign-up 409', () async {
    adapter.statusCode = 409;
    adapter.body =
        '{"error":{"code":"EMAIL_EXISTS","message":"Email already exists."}}';

    await expectLater(
      dio.post<dynamic>(
        '/api/auth/register',
        options: Options(extra: {'public': true}),
      ),
      throwsA(isA<DioException>()),
    );

    expect(expirations, 0);
  });
}
