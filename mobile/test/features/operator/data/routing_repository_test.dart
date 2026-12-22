import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/open_route_service_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/ors_route_dto.dart';
import 'package:smart_dispatch_mobile/features/operator/data/repositories/routing_repository_impl.dart';

class MockOrsDataSource extends Mock implements OpenRouteServiceDataSource {}

void main() {
  late MockOrsDataSource remote;
  final from = GeoPoint(latitude: 0, longitude: 0);
  final to = GeoPoint(latitude: 0, longitude: 1);

  setUpAll(() {
    registerFallbackValue(GeoPoint(latitude: 0, longitude: 0));
  });

  setUp(() => remote = MockOrsDataSource());

  DioException dioError(int statusCode) => DioException(
    requestOptions: RequestOptions(path: '/v2/directions/driving-car'),
    response: Response<dynamic>(
      requestOptions: RequestOptions(path: '/v2/directions/driving-car'),
      statusCode: statusCode,
    ),
    type: DioExceptionType.badResponse,
  );

  test('returns the straight line without any HTTP call when no key', () async {
    final repository = RoutingRepositoryImpl(remote, hasKey: false);

    final plan = await repository.getRoute(from: from, to: to);

    verifyNever(
      () => remote.getRoute(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    );
    expect(plan.isFallback, isTrue);
    expect(plan.retryableFallback, isFalse);
    expect(plan.durationSeconds, isNull);
    expect(plan.points, [from, to]);
    // One degree of longitude at the equator.
    expect(plan.distanceMeters, closeTo(111195, 500));
  });

  test('maps a successful ORS response', () async {
    when(
      () => remote.getRoute(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer(
      (_) async => OrsRouteDto(
        points: [from, to],
        distanceMeters: 5000,
        durationSeconds: 900,
      ),
    );
    final repository = RoutingRepositoryImpl(remote, hasKey: true);

    final plan = await repository.getRoute(from: from, to: to);

    expect(plan.isFallback, isFalse);
    expect(plan.distanceMeters, 5000);
    expect(plan.durationSeconds, 900);
    expect(plan.points, [from, to]);
  });

  for (final statusCode in [401, 403, 429, 500]) {
    test('falls back on ORS $statusCode instead of throwing', () async {
      when(
        () => remote.getRoute(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      ).thenThrow(dioError(statusCode));
      final repository = RoutingRepositoryImpl(remote, hasKey: true);

      final plan = await repository.getRoute(from: from, to: to);

      expect(plan.isFallback, isTrue);
      expect(plan.retryableFallback, isTrue);
      expect(plan.points, [from, to]);
      expect(plan.durationSeconds, isNull);
    });
  }

  test('falls back on a timeout', () async {
    when(
      () => remote.getRoute(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/v2/directions/driving-car'),
        type: DioExceptionType.receiveTimeout,
      ),
    );
    final repository = RoutingRepositoryImpl(remote, hasKey: true);

    final plan = await repository.getRoute(from: from, to: to);

    expect(plan.isFallback, isTrue);
    expect(plan.retryableFallback, isTrue);
  });

  test('falls back on a malformed response', () async {
    when(
      () => remote.getRoute(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenThrow(const FormatException('bad geometry'));
    final repository = RoutingRepositoryImpl(remote, hasKey: true);

    final plan = await repository.getRoute(from: from, to: to);

    expect(plan.isFallback, isTrue);
    expect(plan.retryableFallback, isTrue);
  });

  test('falls back when the decoded route has fewer than 2 points', () async {
    when(
      () => remote.getRoute(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer(
      (_) async =>
          OrsRouteDto(points: [from], distanceMeters: 0, durationSeconds: 0),
    );
    final repository = RoutingRepositoryImpl(remote, hasKey: true);

    final plan = await repository.getRoute(from: from, to: to);

    expect(plan.isFallback, isTrue);
    expect(plan.points, [from, to]);
  });
}
