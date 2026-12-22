import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';

void main() {
  final point = GeoPoint(latitude: 24.7, longitude: 46.6);

  test('accepts a valid heading and includes it in equality', () {
    final a = LocationFix(
      point: point,
      accuracyInMeters: 10,
      headingDegrees: 359.5,
    );
    final b = LocationFix(
      point: point,
      accuracyInMeters: 10,
      headingDegrees: 359.5,
    );
    final noHeading = LocationFix(point: point, accuracyInMeters: 10);

    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(noHeading));
    expect(noHeading.headingDegrees, isNull);
  });

  test('rejects out-of-range headings', () {
    for (final heading in [-1.0, 360.0, double.nan, double.infinity]) {
      expect(
        () => LocationFix(
          point: point,
          accuracyInMeters: 10,
          headingDegrees: heading,
        ),
        throwsFormatException,
        reason: 'heading $heading',
      );
    }
  });
}
