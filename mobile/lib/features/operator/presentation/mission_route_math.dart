import 'dart:math' as math;

import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';

/// How far the operator may stray from the drawn route before a fresh
/// route is worth an ORS call.
const double routeDeviationThresholdMeters = 50;

/// Minimum gap between route fetches, even when far off-route.
const Duration routeRefetchMinInterval = Duration(seconds: 30);

/// A route is refetched this long after the last fetch regardless.
const Duration routeRefetchMaxInterval = Duration(seconds: 180);

/// Whether a new route should be fetched now.
///
/// A fallback route only refetches when it is [retryableFallback]
/// (the request failed, so a later attempt may succeed) and the long
/// interval has elapsed, or when [stale]. A missing-key fallback is
/// never retried on a timer: it cannot succeed until the app is
/// rebuilt with a key.
bool shouldRefetchRoute({
  required bool hasRoute,
  required bool isFallback,
  bool retryableFallback = false,
  required bool stale,
  required double distanceFromRouteMeters,
  required Duration? sinceLastFetch,
}) {
  if (!hasRoute || stale) return true;
  final since = sinceLastFetch;
  if (since == null) return true;
  if (isFallback) {
    return retryableFallback && since >= routeRefetchMaxInterval;
  }
  if (since >= routeRefetchMaxInterval) return true;
  return distanceFromRouteMeters > routeDeviationThresholdMeters &&
      since >= routeRefetchMinInterval;
}

/// Total length of [points], in meters.
double polylineLengthMeters(List<GeoPoint> points) {
  var total = 0.0;
  for (var i = 1; i < points.length; i++) {
    total += points[i - 1].distanceTo(points[i]);
  }
  return total;
}

/// Distance from [point] to the nearest point on any segment of
/// [points] (or to the single point, when there is only one).
double distanceToRouteMeters(List<GeoPoint> points, GeoPoint point) {
  if (points.isEmpty) return double.infinity;
  if (points.length == 1) return points.first.distanceTo(point);
  var best = double.infinity;
  for (var i = 1; i < points.length; i++) {
    final distance = _distanceToSegmentMeters(points[i - 1], points[i], point);
    if (distance < best) best = distance;
  }
  return best;
}

/// The part of [points] still ahead of [at]: the projection of [at]
/// onto its nearest segment, followed by every later point and always
/// ending at the original destination.
List<GeoPoint> trimPassedPoints(List<GeoPoint> points, GeoPoint at) {
  if (points.length < 2) return points;
  var bestIndex = 0;
  var bestT = 0.0;
  var bestDistance = double.infinity;
  for (var i = 1; i < points.length; i++) {
    final projection = _projectOntoSegment(points[i - 1], points[i], at);
    if (projection.distance < bestDistance) {
      bestDistance = projection.distance;
      bestIndex = i - 1;
      bestT = projection.t;
    }
  }
  final onRoute = _lerp(points[bestIndex], points[bestIndex + 1], bestT);
  final trimmed = [onRoute, ...points.sublist(bestIndex + 1)];
  if (trimmed.last != points.last) trimmed.add(points.last);
  return trimmed;
}

/// Length of the still-ahead part of [points] from [at], in meters.
double remainingDistanceMeters(List<GeoPoint> points, GeoPoint at) =>
    polylineLengthMeters(trimPassedPoints(points, at));

/// Heading to draw the operator marker with for [current]: the
/// device-reported heading when the fix carries one, otherwise the
/// bearing travelled from [previous], otherwise null (keep the
/// last heading).
double? missionHeadingDegrees({
  required LocationFix? previous,
  required LocationFix current,
}) {
  final deviceHeading = current.headingDegrees;
  if (deviceHeading != null) return deviceHeading;
  if (previous == null) return null;
  return bearingDegrees(previous.point, current.point);
}

/// Compass bearing from [from] to [to] in degrees (0 = north,
/// clockwise), or null when the points coincide.
double? bearingDegrees(GeoPoint from, GeoPoint to) {
  if (from == to) return null;
  final lat1 = from.latitude * math.pi / 180;
  final lat2 = to.latitude * math.pi / 180;
  final dLng = (to.longitude - from.longitude) * math.pi / 180;
  final y = math.sin(dLng) * math.cos(lat2);
  final x =
      math.cos(lat1) * math.sin(lat2) -
      math.sin(lat1) * math.cos(lat2) * math.cos(dLng);
  final degrees = math.atan2(y, x) * 180 / math.pi;
  return (degrees + 360) % 360;
}

/// Linear interpolation between two nearby points.
GeoPoint lerpGeoPoint(GeoPoint a, GeoPoint b, double t) => GeoPoint(
  latitude: a.latitude + (b.latitude - a.latitude) * t,
  longitude: a.longitude + (b.longitude - a.longitude) * t,
);

/// Interpolates a heading along the shortest circular arc.
double lerpHeadingDegrees(double from, double to, double t) {
  var delta = (to - from) % 360;
  if (delta > 180) delta -= 360;
  if (delta < -180) delta += 360;
  return (from + delta * t) % 360;
}

double _distanceToSegmentMeters(GeoPoint a, GeoPoint b, GeoPoint point) {
  final projection = _projectOntoSegment(a, b, point);
  return projection.distance;
}

/// Projection of [point] onto segment a-b in a local equirectangular
/// approximation (accurate enough at route-segment scale).
({double t, double distance}) _projectOntoSegment(
  GeoPoint a,
  GeoPoint b,
  GeoPoint point,
) {
  final latScale = math.pi / 180 * 6371000;
  final lngScale =
      latScale * math.cos(((a.latitude + b.latitude) / 2) * math.pi / 180);
  double x(GeoPoint p) => (p.longitude - a.longitude) * lngScale;
  double y(GeoPoint p) => (p.latitude - a.latitude) * latScale;
  final dx = x(b);
  final dy = y(b);
  final lengthSquared = dx * dx + dy * dy;
  var t = 0.0;
  if (lengthSquared > 0) {
    t = ((x(point) * dx + y(point) * dy) / lengthSquared).clamp(0.0, 1.0);
  }
  final projected = _lerp(a, b, t);
  return (t: t, distance: projected.distanceTo(point));
}

GeoPoint _lerp(GeoPoint a, GeoPoint b, double t) => lerpGeoPoint(a, b, t);
