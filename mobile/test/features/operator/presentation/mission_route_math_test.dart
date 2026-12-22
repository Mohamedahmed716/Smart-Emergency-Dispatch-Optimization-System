import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/mission_route_math.dart';

GeoPoint _pt(double lat, double lng) => GeoPoint(latitude: lat, longitude: lng);

void main() {
  group('shouldRefetchRoute', () {
    test('always fetches when there is no route yet', () {
      expect(
        shouldRefetchRoute(
          hasRoute: false,
          isFallback: false,
          stale: false,
          distanceFromRouteMeters: 0,
          sinceLastFetch: null,
        ),
        isTrue,
      );
    });

    test('fetches when stale even with a route', () {
      expect(
        shouldRefetchRoute(
          hasRoute: true,
          isFallback: true,
          stale: true,
          distanceFromRouteMeters: 0,
          sinceLastFetch: const Duration(seconds: 5),
        ),
        isTrue,
      );
    });

    test('does not refetch near the route', () {
      expect(
        shouldRefetchRoute(
          hasRoute: true,
          isFallback: false,
          stale: false,
          distanceFromRouteMeters: 10,
          sinceLastFetch: const Duration(hours: 1),
        ),
        isTrue,
      );
      expect(
        shouldRefetchRoute(
          hasRoute: true,
          isFallback: false,
          stale: false,
          distanceFromRouteMeters: 10,
          sinceLastFetch: const Duration(seconds: 60),
        ),
        isFalse,
      );
    });

    test('refetches far off-route only after the minimum interval', () {
      expect(
        shouldRefetchRoute(
          hasRoute: true,
          isFallback: false,
          stale: false,
          distanceFromRouteMeters: 200,
          sinceLastFetch: const Duration(seconds: 10),
        ),
        isFalse,
      );
      expect(
        shouldRefetchRoute(
          hasRoute: true,
          isFallback: false,
          stale: false,
          distanceFromRouteMeters: 200,
          sinceLastFetch: const Duration(seconds: 31),
        ),
        isTrue,
      );
    });

    test('refetches after the long interval regardless of distance', () {
      expect(
        shouldRefetchRoute(
          hasRoute: true,
          isFallback: false,
          stale: false,
          distanceFromRouteMeters: 0,
          sinceLastFetch: const Duration(seconds: 181),
        ),
        isTrue,
      );
    });

    test('never refetches a missing-key fallback on a timer', () {
      expect(
        shouldRefetchRoute(
          hasRoute: true,
          isFallback: true,
          stale: false,
          distanceFromRouteMeters: 9999,
          sinceLastFetch: const Duration(hours: 2),
        ),
        isFalse,
      );
    });

    test('retries a failed-request fallback after the long interval', () {
      expect(
        shouldRefetchRoute(
          hasRoute: true,
          isFallback: true,
          retryableFallback: true,
          stale: false,
          distanceFromRouteMeters: 9999,
          sinceLastFetch: const Duration(seconds: 60),
        ),
        isFalse,
      );
      expect(
        shouldRefetchRoute(
          hasRoute: true,
          isFallback: true,
          retryableFallback: true,
          stale: false,
          distanceFromRouteMeters: 0,
          sinceLastFetch: const Duration(seconds: 181),
        ),
        isTrue,
      );
    });
  });

  group('distance and trimming', () {
    // A meridian route: segments of about 1112 m each (0.01 degrees).
    final route = [_pt(24.70, 46.67), _pt(24.71, 46.67), _pt(24.72, 46.67)];

    test('distance to the route is zero on a point and small nearby', () {
      expect(distanceToRouteMeters(route, _pt(24.71, 46.67)), closeTo(0, 1));
      // 0.0001 degrees east is about 10 m.
      expect(distanceToRouteMeters(route, _pt(24.71, 46.6701)), lessThan(20));
      // 0.01 degrees east is about 1 km away.
      expect(distanceToRouteMeters(route, _pt(24.71, 46.68)), greaterThan(900));
    });

    test('trimming drops passed points and keeps the destination', () {
      final trimmed = trimPassedPoints(route, _pt(24.711, 46.67));

      expect(trimmed.first.latitude, closeTo(24.711, 1e-6));
      expect(trimmed.last, _pt(24.72, 46.67));
      expect(trimmed, hasLength(2));
    });

    test('trimming at the destination keeps just the destination', () {
      final trimmed = trimPassedPoints(route, _pt(24.722, 46.67));
      expect(trimmed.last, _pt(24.72, 46.67));
      expect(remainingDistanceMeters(route, _pt(24.722, 46.67)), lessThan(300));
    });

    test('remaining distance shrinks as the operator advances', () {
      final start = remainingDistanceMeters(route, _pt(24.70, 46.67));
      final mid = remainingDistanceMeters(route, _pt(24.715, 46.67));

      expect(mid, lessThan(start));
      expect(mid, closeTo(start / 4, 200));
    });

    test('polyline length sums segments', () {
      expect(polylineLengthMeters(route), closeTo(2224, 50));
      expect(polylineLengthMeters([_pt(0, 0)]), 0);
    });
  });

  group('bearing', () {
    test('cardinal directions', () {
      expect(bearingDegrees(_pt(0, 0), _pt(1, 0)), closeTo(0, 0.01));
      expect(bearingDegrees(_pt(0, 0), _pt(0, 1)), closeTo(90, 0.01));
      expect(bearingDegrees(_pt(0, 0), _pt(-1, 0)), closeTo(180, 0.01));
      expect(bearingDegrees(_pt(0, 0), _pt(0, -1)), closeTo(270, 0.01));
    });

    test('null for the same point', () {
      expect(bearingDegrees(_pt(1, 1), _pt(1, 1)), isNull);
    });

    test('mission heading prefers the device heading over bearing', () {
      final previous = LocationFix(point: _pt(0, 0), accuracyInMeters: 10);
      final moving = LocationFix(
        point: _pt(0, 1),
        accuracyInMeters: 10,
        headingDegrees: 270,
      );
      // Bearing east would be 90; the device heading wins.
      expect(missionHeadingDegrees(previous: previous, current: moving), 270);

      final noDeviceHeading = LocationFix(
        point: _pt(0, 1),
        accuracyInMeters: 10,
      );
      expect(
        missionHeadingDegrees(previous: previous, current: noDeviceHeading),
        closeTo(90, 0.01),
      );
      expect(
        missionHeadingDegrees(previous: null, current: noDeviceHeading),
        isNull,
      );
      expect(
        missionHeadingDegrees(previous: previous, current: previous),
        isNull,
      );
    });

    test('heading interpolation takes the shortest arc', () {
      expect(lerpHeadingDegrees(359, 1, 0.5), closeTo(0, 0.01));
      expect(lerpHeadingDegrees(1, 359, 0.5), closeTo(0, 0.01));
      expect(lerpHeadingDegrees(10, 20, 0.5), closeTo(15, 0.01));
    });
  });
}
