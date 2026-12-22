import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/open_route_service_data_source.dart';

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

// The classic encoded-polyline example:
// (38.5, -120.2), (40.7, -120.95), (43.252, -126.453).
const _geometry = '_p~iF~ps|U_ulLnnqC_mqNvxq`@';

Map<String, Object?> _orsJson() => {
  'routes': [
    {
      'geometry': _geometry,
      'summary': {'distance': 1234.5, 'duration': 600},
      'segments': <Object?>[],
      'way_points': [0, 2],
    },
  ],
  'bbox': [0, 0, 0, 0],
  'metadata': {},
};

void main() {
  late Dio dio;
  late _FakeAdapter adapter;
  late OpenRouteServiceDataSource source;

  final from = GeoPoint(latitude: 24.713552, longitude: 46.675297);
  final to = GeoPoint(latitude: 24.723552, longitude: 46.685297);

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'https://api.heigit.org/openrouteservice'));
    adapter = _FakeAdapter((_) => _json(_orsJson()));
    dio.httpClientAdapter = adapter;
    source = OpenRouteServiceDataSource(dio, 'ors-secret-key');
  });

  tearDown(() => dio.close());

  test('POSTs lng/lat coordinates with the raw key as Authorization', () async {
    await source.getRoute(from: from, to: to);

    final request = adapter.lastRequest!;
    expect(request.method, 'POST');
    expect(
      request.uri.toString(),
      'https://api.heigit.org/openrouteservice/v2/directions/driving-car',
    );
    expect(request.headers['Authorization'], 'ors-secret-key');
    expect(request.data, {
      'coordinates': [
        [46.675297, 24.713552],
        [46.685297, 24.723552],
      ],
    });
  });

  test('decodes geometry and summary', () async {
    final route = await source.getRoute(from: from, to: to);

    expect(route.distanceMeters, 1234.5);
    expect(route.durationSeconds, 600);
    expect(route.points, hasLength(3));
    expect(route.points[0].latitude, closeTo(38.5, 1e-9));
    expect(route.points[0].longitude, closeTo(-120.2, 1e-9));
    expect(route.points[1].latitude, closeTo(40.7, 1e-9));
    expect(route.points[2].longitude, closeTo(-126.453, 1e-9));
  });

  test('rejects a response with no routes', () async {
    adapter.respond = (_) => _json({'routes': <Object?>[]});

    await expectLater(
      source.getRoute(from: from, to: to),
      throwsFormatException,
    );
  });

  test('rejects a response without geometry', () async {
    adapter.respond = (_) => _json({
      'routes': [
        {
          'summary': {'distance': 1, 'duration': 2},
        },
      ],
    });

    await expectLater(
      source.getRoute(from: from, to: to),
      throwsFormatException,
    );
  });

  test('rejects a truncated polyline', () async {
    adapter.respond = (_) => _json({
      'routes': [
        {
          'geometry': '_p~iF',
          'summary': {'distance': 1, 'duration': 2},
        },
      ],
    });

    await expectLater(
      source.getRoute(from: from, to: to),
      throwsFormatException,
    );
  });
}
