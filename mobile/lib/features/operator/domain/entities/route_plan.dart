import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';

/// A route from the operator to the incident.
///
/// [isFallback] marks the straight line used when no routing key is
/// configured or the routing request failed; [durationSeconds] is null
/// then, because a straight line has no travel-time estimate.
/// [retryableFallback] distinguishes the two fallback causes: a
/// missing-key fallback will never succeed on retry, while a
/// failed-request fallback may recover later.
final class RoutePlan {
  const RoutePlan({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.isFallback,
    this.retryableFallback = false,
  });

  final List<GeoPoint> points;
  final double distanceMeters;
  final double? durationSeconds;
  final bool isFallback;
  final bool retryableFallback;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RoutePlan &&
          _pointsEqual(points, other.points) &&
          distanceMeters == other.distanceMeters &&
          durationSeconds == other.durationSeconds &&
          isFallback == other.isFallback &&
          retryableFallback == other.retryableFallback;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(points),
    distanceMeters,
    durationSeconds,
    isFallback,
    retryableFallback,
  );

  static bool _pointsEqual(List<GeoPoint> a, List<GeoPoint> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
