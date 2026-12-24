import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/route_plan.dart';

/// Directions from the operator to the incident.
abstract interface class RoutingRepository {
  /// Returns the route from [from] to [to].
  ///
  /// Never throws for a missing routing key or a failed routing
  /// request: those return a straight-line fallback plan
  /// (`RoutePlan.isFallback`), so the mission map can always draw
  /// something and note that it is approximate.
  Future<RoutePlan> getRoute({required GeoPoint from, required GeoPoint to});
}
