import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';

/// A location fix with its estimated horizontal accuracy.
final class LocationFix {
  factory LocationFix({
    required GeoPoint point,
    required double accuracyInMeters,
  }) {
    if (!accuracyInMeters.isFinite || accuracyInMeters < 0) {
      throw FormatException('Invalid accuracy: $accuracyInMeters');
    }
    return LocationFix._(point, accuracyInMeters);
  }

  const LocationFix._(this.point, this.accuracyInMeters);

  final GeoPoint point;
  final double accuracyInMeters;

  @override
  bool operator ==(Object other) =>
      other is LocationFix &&
      other.point == point &&
      other.accuracyInMeters == accuracyInMeters;

  @override
  int get hashCode => Object.hash(point, accuracyInMeters);
}
