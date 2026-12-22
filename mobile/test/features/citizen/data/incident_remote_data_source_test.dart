import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/data_sources/incident_remote_data_source.dart';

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

Map<String, Object?> _incidentJson({int id = 12}) => {
  'id': id,
  'citizenId': 3,
  'lat': 24.713552,
  'lng': 46.675297,
  'severity': 4,
  'description': 'Car crash at the intersection',
  'status': 'pending',
  'effectivePriority': 10.5,
  'createdAt': '2026-12-21T10:15:30.123Z',
  'assignedAt': null,
  'arrivedAt': null,
  'resolvedAt': null,
  'assignment': null,
};

void main() {
  late Dio dio;
  late _FakeAdapter adapter;
  late IncidentRemoteDataSource source;

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'http://test.local'));
    adapter = _FakeAdapter((_) => _json(_incidentJson(), statusCode: 201));
    dio.httpClientAdapter = adapter;
    source = IncidentRemoteDataSource(dio);
  });

  tearDown(() => dio.close());

  test('POSTs the report body and parses the 201 incident', () async {
    final dto = await source.report(
      lat: 24.713552,
      lng: 46.675297,
      severity: 4,
      description: 'Car crash at the intersection',
    );

    final request = adapter.lastRequest!;
    expect(request.method, 'POST');
    expect(request.uri.toString(), 'http://test.local/api/incidents');
    expect(request.data, {
      'lat': 24.713552,
      'lng': 46.675297,
      'severity': 4,
      'description': 'Car crash at the intersection',
    });
    expect(dto.id, 12);
    expect(dto.status, 'pending');
    expect(dto.severity, 4);
  });

  test('rejects an empty report response body', () async {
    adapter.respond = (_) => _json(null, statusCode: 201);

    await expectLater(
      source.report(
        lat: 24.713552,
        lng: 46.675297,
        severity: 4,
        description: 'Car crash',
      ),
      throwsFormatException,
    );
  });

  test(
    'throws FormatException when the report body has missing fields',
    () async {
      adapter.respond = (_) => _json({'id': 12}, statusCode: 201);

      await expectLater(
        source.report(
          lat: 24.713552,
          lng: 46.675297,
          severity: 4,
          description: 'Car crash',
        ),
        throwsA(isA<CheckedFromJsonException>()),
      );
    },
  );

  test('GETs the caller incidents with paging parameters', () async {
    adapter.respond = (_) => _json({
      'items': [_incidentJson(id: 12), _incidentJson(id: 9)],
      'page': 2,
      'limit': 5,
      'total': 6,
    });

    final page = await source.getMine(page: 2, limit: 5);

    final request = adapter.lastRequest!;
    expect(request.method, 'GET');
    expect(request.uri.path, '/api/incidents/mine');
    expect(request.queryParameters, {'page': 2, 'limit': 5});
    expect(page.items.map((item) => item.id), [12, 9]);
    expect(page.page, 2);
    expect(page.limit, 5);
    expect(page.total, 6);
  });

  test('sends the default paging parameters', () async {
    adapter.respond = (_) =>
        _json({'items': <Object?>[], 'page': 1, 'limit': 20, 'total': 0});

    await source.getMine();

    expect(adapter.lastRequest!.queryParameters, {'page': 1, 'limit': 20});
  });

  test('rejects an empty incidents response body', () async {
    adapter.respond = (_) => _json(null);

    await expectLater(source.getMine(), throwsFormatException);
  });

  test('sends the status filter only when one is given', () async {
    adapter.respond = (_) =>
        _json({'items': <Object?>[], 'page': 1, 'limit': 20, 'total': 0});

    await source.getMine(status: 'assigned');

    expect(adapter.lastRequest!.queryParameters, {
      'page': 1,
      'limit': 20,
      'status': 'assigned',
    });

    await source.getMine();

    expect(adapter.lastRequest!.queryParameters, {'page': 1, 'limit': 20});
  });

  test('GETs one incident by id and parses it', () async {
    adapter.respond = (_) => _json(_incidentJson(id: 42));

    final dto = await source.getById(42);

    final request = adapter.lastRequest!;
    expect(request.method, 'GET');
    expect(request.uri.path, '/api/incidents/42');
    expect(dto.id, 42);
    expect(dto.assignment, isNull);
  });

  test('rejects an empty getById response body', () async {
    adapter.respond = (_) => _json(null);

    await expectLater(source.getById(42), throwsFormatException);
  });
}
