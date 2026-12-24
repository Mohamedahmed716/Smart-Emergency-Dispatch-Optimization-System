import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/operator_remote_data_source.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.respond);

  ResponseBody Function(RequestOptions options) respond;
  RequestOptions? lastRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object? body, {int statusCode = 200}) =>
    ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

Map<String, Object?> _operatorJson() => {
  'userId': 7,
  'name': 'Sam Operator',
  'email': 'sam@example.com',
  'status': 'available',
  'lat': 24.713552,
  'lng': 46.675297,
  'updatedAt': null,
  'activeAssignmentId': null,
  'activeIncidentId': null,
};

void main() {
  late Dio dio;
  late _FakeAdapter adapter;
  late OperatorRemoteDataSource source;

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'http://test.local'));
    adapter = _FakeAdapter((_) => _json(_operatorJson()));
    dio.httpClientAdapter = adapter;
    source = OperatorRemoteDataSource(dio);
  });

  tearDown(() => dio.close());

  test('GETs the current operator', () async {
    final dto = await source.getMe();

    final request = adapter.lastRequest!;
    expect(request.method, 'GET');
    expect(request.uri.toString(), 'http://test.local/api/operators/me');
    expect(dto.userId, 7);
    expect(dto.status, 'available');
  });

  test('rejects an empty getMe response body', () async {
    adapter.respond = (_) => _json(null);

    await expectLater(source.getMe(), throwsFormatException);
  });

  test('PATCHes the duty status and parses the returned operator', () async {
    final dto = await source.setStatus('off_duty');

    final request = adapter.lastRequest!;
    expect(request.method, 'PATCH');
    expect(request.uri.path, '/api/operators/me/status');
    expect(request.data, {'status': 'off_duty'});
    expect(dto.userId, 7);
  });

  test('rejects an empty setStatus response body', () async {
    adapter.respond = (_) => _json(null);

    await expectLater(source.setStatus('available'), throwsFormatException);
  });

  test('PATCHes the location coordinates and accepts 204', () async {
    adapter.respond = (_) => _json(null, statusCode: 204);

    await source.sendLocation(lat: 24.713552, lng: 46.675297);

    final request = adapter.lastRequest!;
    expect(request.method, 'PATCH');
    expect(request.uri.path, '/api/operators/me/location');
    expect(request.data, {'lat': 24.713552, 'lng': 46.675297});
  });
}
