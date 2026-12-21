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

  @override
  bool operator ==(Object other) =>
      other is GeoPoint &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);
}
