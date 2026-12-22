import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/widgets/operator_marker_animator.dart';

GeoPoint _pt(double lat, double lng) => GeoPoint(latitude: lat, longitude: lng);

void main() {
  late DateTime now;
  late OperatorMarkerAnimator animator;

  setUp(() {
    now = DateTime.utc(2026, 12, 21, 10);
    animator = OperatorMarkerAnimator(now: () => now);
  });

  void advance(Duration duration) => now = now.add(duration);

  test('is null before the first fix', () {
    expect(animator.positionNow(), isNull);
    expect(animator.target, isNull);
  });

  test('first fix appears immediately at the fix', () {
    animator.retarget(_pt(24.7, 46.6));

    expect(animator.positionNow(), _pt(24.7, 46.6));
  });

  test('interpolates linearly and clamps at the target', () {
    animator.retarget(_pt(24.70, 46.67));
    animator.retarget(_pt(24.72, 46.67));

    advance(const Duration(milliseconds: 400));
    expect(animator.positionNow()!.latitude, closeTo(24.71, 1e-9));

    advance(const Duration(seconds: 5));
    expect(animator.positionNow(), _pt(24.72, 46.67));
  });

  test('retargeting mid-animation starts from the displayed position', () {
    animator.retarget(_pt(24.70, 46.67));
    animator.retarget(_pt(24.72, 46.67));
    advance(const Duration(milliseconds: 400)); // halfway: 24.71

    animator.retarget(_pt(24.70, 46.67));
    advance(const Duration(milliseconds: 400));

    // Halfway between the displayed 24.71 and the new target 24.70.
    expect(animator.positionNow()!.latitude, closeTo(24.705, 1e-9));
  });

  test('heading follows the shortest arc and is held when absent', () {
    animator.retarget(_pt(24.70, 46.67), headingDegrees: 359);
    expect(animator.headingNow(), 359);

    animator.retarget(_pt(24.72, 46.67), headingDegrees: 1);
    advance(const Duration(milliseconds: 400));
    expect(animator.headingNow(), closeTo(0, 0.01));

    advance(const Duration(seconds: 1));
    animator.retarget(_pt(24.73, 46.67)); // no heading: keep last
    expect(animator.headingNow(), closeTo(1, 0.01));
  });
}
