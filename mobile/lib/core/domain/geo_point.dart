import 'dart:math' as math;

/// A WGS84 coordinate pair accepted by the backend.
final class GeoPoint {
  factory GeoPoint({required double latitude, required double longitude}) {
    if (!latitude.isFinite || latitude < -90 || latitude > 90) {
      throw FormatException('Latitude out of range: $latitude');
    }
    if (!longitude.isFinite || longitude < -180 || longitude > 180) {
      throw FormatException('Longitude out of range: $longitude');
    }
    return GeoPoint._(latitude, longitude);
  }

  const GeoPoint._(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  /// Great-circle distance to [other], in meters.
  double distanceTo(GeoPoint other) {
    const earthRadiusMeters = 6371000.0;
    final lat1 = latitude * math.pi / 180;
    final lat2 = other.latitude * math.pi / 180;
    final dLat = (other.latitude - latitude) * math.pi / 180;
    final dLng = (other.longitude - longitude) * math.pi / 180;
    final h =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * earthRadiusMeters * math.asin(math.sqrt(h.clamp(0.0, 1.0)));
  }

  @override
  bool operator ==(Object other) =>
      other is GeoPoint &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);
}
