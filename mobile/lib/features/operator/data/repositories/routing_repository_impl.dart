import 'package:dio/dio.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/open_route_service_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/route_plan.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/repositories/routing_repository.dart';

final class RoutingRepositoryImpl implements RoutingRepository {
  const RoutingRepositoryImpl(this._remote, {required this.hasKey});

  final OpenRouteServiceDataSource _remote;
  final bool hasKey;

  @override
  Future<RoutePlan> getRoute({
    required GeoPoint from,
    required GeoPoint to,
  }) async {
    if (!hasKey) return _fallback(from, to, retryable: false);
    try {
      final dto = await _remote.getRoute(from: from, to: to);
      if (dto.points.length < 2) return _fallback(from, to, retryable: true);
      return RoutePlan(
        points: dto.points,
        distanceMeters: dto.distanceMeters,
        durationSeconds: dto.durationSeconds,
        isFallback: false,
      );
    } on DioException {
      // Deliberately not mapped through guardRequest: an ORS 401/429/5xx
      // is not a backend session/server failure and must never surface
      // as one. The straight line is the graceful degradation.
      return _fallback(from, to, retryable: true);
    } on FormatException {
      return _fallback(from, to, retryable: true);
    } on TypeError {
      return _fallback(from, to, retryable: true);
    }
  }

  RoutePlan _fallback(GeoPoint from, GeoPoint to, {required bool retryable}) =>
      RoutePlan(
        points: [from, to],
        distanceMeters: from.distanceTo(to),
        durationSeconds: null,
        isFallback: true,
        retryableFallback: retryable,
      );
}
