import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';

void main() {
  group('GeoPoint', () {
    test('accepts boundaries and stores coordinates', () {
      final point = GeoPoint(latitude: 24.713552, longitude: 46.675297);
      expect(point.latitude, 24.713552);
      expect(point.longitude, 46.675297);

      expect(GeoPoint(latitude: -90, longitude: -180).latitude, -90);
      expect(GeoPoint(latitude: 90, longitude: 180).longitude, 180);
    });

    test('rejects out-of-range latitude', () {
      expect(
        () => GeoPoint(latitude: -90.0001, longitude: 0),
        throwsFormatException,
      );
      expect(
        () => GeoPoint(latitude: 90.0001, longitude: 0),
        throwsFormatException,
      );
    });

    test('rejects out-of-range longitude', () {
      expect(
        () => GeoPoint(latitude: 0, longitude: -180.0001),
        throwsFormatException,
      );
      expect(
        () => GeoPoint(latitude: 0, longitude: 180.0001),
        throwsFormatException,
      );
    });

    test('rejects non-finite coordinates', () {
      expect(
        () => GeoPoint(latitude: double.nan, longitude: 0),
        throwsFormatException,
      );
      expect(
        () => GeoPoint(latitude: double.infinity, longitude: 0),
        throwsFormatException,
      );
      expect(
        () => GeoPoint(latitude: 0, longitude: double.negativeInfinity),
        throwsFormatException,
      );
    });

    test('compares by value', () {
      final a = GeoPoint(latitude: 1.5, longitude: 2.5);
      final b = GeoPoint(latitude: 1.5, longitude: 2.5);
      final c = GeoPoint(latitude: 1.5, longitude: 2.6);

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
    });
  });
}
