import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';

/// A location fix with its estimated horizontal accuracy, and the
/// device-reported heading when the platform provides a trustworthy
/// one (degrees, 0 = north, clockwise).
final class LocationFix {
  factory LocationFix({
    required GeoPoint point,
    required double accuracyInMeters,
    double? headingDegrees,
  }) {
    if (!accuracyInMeters.isFinite || accuracyInMeters < 0) {
      throw FormatException('Invalid accuracy: $accuracyInMeters');
    }
    if (headingDegrees != null &&
        (!headingDegrees.isFinite ||
            headingDegrees < 0 ||
            headingDegrees >= 360)) {
      throw FormatException('Invalid heading: $headingDegrees');
    }
    return LocationFix._(point, accuracyInMeters, headingDegrees);
  }

  const LocationFix._(this.point, this.accuracyInMeters, this.headingDegrees);

  final GeoPoint point;
  final double accuracyInMeters;

  /// Device heading while moving, or null when the platform has no
  /// trustworthy heading for this fix (e.g. stationary).
  final double? headingDegrees;

  @override
  bool operator ==(Object other) =>
      other is LocationFix &&
      other.point == point &&
      other.accuracyInMeters == accuracyInMeters &&
      other.headingDegrees == headingDegrees;

  @override
  int get hashCode => Object.hash(point, accuracyInMeters, headingDegrees);
}
