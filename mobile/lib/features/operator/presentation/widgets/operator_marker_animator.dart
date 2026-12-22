import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/mission_route_math.dart';

/// Interpolates the operator marker between location fixes instead of
/// letting it jump. A retarget mid-animation starts from the position
/// currently displayed, so fixes arriving faster than the animation
/// never snap the marker backwards.
final class OperatorMarkerAnimator {
  OperatorMarkerAnimator({
    this.duration = const Duration(milliseconds: 800),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final Duration duration;
  final DateTime Function() _now;

  GeoPoint? _from;
  GeoPoint? _to;
  double? _headingFrom;
  double? _headingTo;
  DateTime? _startedAt;

  /// The latest target, if any fix has been seen.
  GeoPoint? get target => _to;

  /// Moves the animation toward [next], starting from wherever the
  /// marker is displayed right now.
  void retarget(GeoPoint next, {double? headingDegrees}) {
    _from = positionNow() ?? next;
    _to = next;
    _headingFrom = headingNow() ?? headingDegrees;
    _headingTo = headingDegrees ?? _headingFrom;
    _startedAt = _now();
  }

  /// The point to draw now, or null before the first fix.
  GeoPoint? positionNow() {
    final from = _from;
    final to = _to;
    if (to == null) return null;
    if (from == null) return to;
    return lerpGeoPoint(from, to, _progress());
  }

  /// The heading to draw now, along the shortest circular arc.
  double? headingNow() {
    final from = _headingFrom;
    final to = _headingTo;
    if (to == null) return null;
    if (from == null) return to;
    return lerpHeadingDegrees(from, to, _progress());
  }

  double _progress() {
    final startedAt = _startedAt;
    if (startedAt == null) return 1;
    final elapsed = _now().difference(startedAt);
    if (duration <= Duration.zero) return 1;
    return (elapsed.inMicroseconds / duration.inMicroseconds).clamp(0.0, 1.0);
  }
}
