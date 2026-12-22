import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/assignment_remote_data_source.dart';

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

Map<String, Object?> _assignmentJson() => {
  'id': 11,
  'incidentId': 12,
  'operatorId': 7,
  'operatorName': 'Sam Operator',
  'status': 'assigned',
  'assignedAt': '2026-12-21T10:16:00Z',
  'arrivedAt': null,
  'resolvedAt': null,
  'incident': {
    'id': 12,
    'citizenId': 3,
    'lat': 24.713552,
    'lng': 46.675297,
    'severity': 4,
    'description': 'Car crash',
    'status': 'assigned',
    'createdAt': '2026-12-21T10:15:30.123Z',
  },
};

void main() {
  late Dio dio;
  late _FakeAdapter adapter;
  late AssignmentRemoteDataSource source;

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'http://test.local'));
    adapter = _FakeAdapter((_) => _json(_assignmentJson()));
    dio.httpClientAdapter = adapter;
    source = AssignmentRemoteDataSource(dio);
  });

  tearDown(() => dio.close());

  test('GETs the active assignment and parses it', () async {
    final dto = await source.getActive();

    expect(adapter.lastRequest!.method, 'GET');
    expect(
      adapter.lastRequest!.uri.toString(),
      'http://test.local/api/assignments/active',
    );
    expect(dto!.id, 11);
    expect(dto.incident.id, 12);
  });

  test('returns null on 204 when idle', () async {
    adapter.respond = (_) => _json(null, statusCode: 204);

    expect(await source.getActive(), isNull);
  });

  test('rejects an empty 200 body', () async {
    adapter.respond = (_) => _json(null);

    await expectLater(source.getActive(), throwsFormatException);
  });
}
