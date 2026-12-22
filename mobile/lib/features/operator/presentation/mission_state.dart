import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/route_plan.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/mission_route_math.dart';

/// Mission map state: where the operator is, and the route to draw.
final class MissionState {
  const MissionState({
    required this.assignment,
    this.fix,
    this.plan,
    this.isFetchingRoute = false,
    this.locationFailure,
  });

  final Assignment? assignment;
  final LocationFix? fix;
  final RoutePlan? plan;
  final bool isFetchingRoute;

  /// Last location-stream failure worth surfacing. Null while fixes
  /// keep arriving.
  final Failure? locationFailure;

  MissionState copyWith({
    Assignment? assignment,
    bool clearAssignment = false,
    LocationFix? fix,
    bool clearFix = false,
    RoutePlan? plan,
    bool clearPlan = false,
    bool? isFetchingRoute,
    Failure? locationFailure,
    bool clearLocationFailure = false,
  }) => MissionState(
    assignment: clearAssignment ? null : assignment ?? this.assignment,
    fix: clearFix ? null : fix ?? this.fix,
    plan: clearPlan ? null : plan ?? this.plan,
    isFetchingRoute: isFetchingRoute ?? this.isFetchingRoute,
    locationFailure: clearLocationFailure
        ? null
        : locationFailure ?? this.locationFailure,
  );

  /// Points to draw: the route trimmed at the operator's current
  /// position, or just the straight line on a fallback plan.
  List<GeoPoint> get displayedPoints {
    final plan = this.plan;
    final assignment = this.assignment;
    if (plan == null || assignment == null) return const [];
    final fix = this.fix;
    if (plan.isFallback) {
      if (fix == null) return plan.points;
      return [fix.point, ...plan.points.skip(1)];
    }
    if (fix == null) return plan.points;
    return trimPassedPoints(plan.points, fix.point);
  }

  /// Meters left to the incident along the drawn route.
  double? get distanceRemainingMeters {
    final plan = this.plan;
    final assignment = this.assignment;
    if (plan == null || assignment == null) return null;
    final fix = this.fix;
    if (plan.isFallback) {
      return fix?.point.distanceTo(assignment.incident.location) ??
          plan.distanceMeters;
    }
    if (fix == null) return plan.distanceMeters;
    return remainingDistanceMeters(plan.points, fix.point);
  }

  /// Seconds left, scaled from the fetched duration by the share of
  /// the route remaining. Null on a fallback plan (no estimate).
  double? get etaSeconds {
    final plan = this.plan;
    final duration = plan?.durationSeconds;
    final remaining = distanceRemainingMeters;
    if (plan == null || duration == null || remaining == null) return null;
    if (plan.distanceMeters <= 0) return duration;
    final share = (remaining / plan.distanceMeters).clamp(0.0, 1.0);
    return duration * share;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MissionState &&
          assignment == other.assignment &&
          fix == other.fix &&
          plan == other.plan &&
          isFetchingRoute == other.isFetchingRoute &&
          locationFailure == other.locationFailure;

  @override
  int get hashCode =>
      Object.hash(assignment, fix, plan, isFetchingRoute, locationFailure);
}
