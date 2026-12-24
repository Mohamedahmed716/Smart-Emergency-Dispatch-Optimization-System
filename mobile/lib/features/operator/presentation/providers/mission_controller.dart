import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_reconnect_signal.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:smart_dispatch_mobile/features/operator/data/operator_providers.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/route_plan.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/mission_route_math.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/mission_state.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/active_assignment_controller.dart';

part 'generated/mission_controller.g.dart';

/// Live mission state: the operator's fixes plus the route to them.
///
/// Session-scoped (keepAlive) and user-scoped like the duty and
/// location-sender controllers, so navigating home to the mission
/// screen and back keeps the route without refetching it.
///
/// Route fetches are rationed: once on arrival, then only when the
/// operator leaves the drawn route by a wide margin (and not too
/// soon), after a long interval, or after a reconnect. Between
/// fetches the passed part of the polyline is trimmed locally.
@Riverpod(keepAlive: true)
class MissionController extends _$MissionController {
  int _generation = 0;
  int? _assignmentId;
  Assignment? _assignment;
  LocationFix? _fix;
  RoutePlan? _plan;
  DateTime? _lastFetchAt;
  bool _fetching = false;
  bool _routeStale = false;
  Failure? _locationFailure;
  bool _foreground = true;
  StreamSubscription<LocationFix>? _subscription;
  Timer? _resubscribeTimer;
  AppLifecycleListener? _lifecycle;
  final DateTime Function() _now = DateTime.now;

  @override
  MissionState build() {
    final userId = ref.watch(currentUserIdProvider);
    _generation++;
    _assignmentId = null;
    _assignment = null;
    _fix = null;
    _plan = null;
    _lastFetchAt = null;
    _fetching = false;
    _routeStale = false;
    _locationFailure = null;

    _lifecycle ??= AppLifecycleListener(
      onResume: () {
        _foreground = true;
        _syncSubscription();
      },
      onPause: _onBackground,
      onHide: _onBackground,
    );

    ref.onDispose(() {
      _resubscribeTimer?.cancel();
      _resubscribeTimer = null;
      unawaited(_subscription?.cancel());
      _subscription = null;
      _lifecycle?.dispose();
      _lifecycle = null;
    });

    ref.listen(activeAssignmentControllerProvider, (previous, next) {
      final assignment = next.value?.assignment;
      if (assignment?.id == _assignmentId && previous?.value == next.value) {
        return;
      }
      _onAssignmentChanged(assignment);
    });

    ref.listen(realtimeReconnectSignalProvider, (previous, next) {
      if (previous == next) return;
      _routeStale = true;
      _syncSubscription();
      unawaited(_maybeFetchRoute());
    });

    if (userId == null) {
      _stopSubscription();
      return const MissionState(assignment: null);
    }

    final assignment = ref
        .read(activeAssignmentControllerProvider)
        .value
        ?.assignment;
    _assignment = assignment;
    _assignmentId = assignment?.id;
    scheduleMicrotask(_syncSubscription);
    return MissionState(assignment: assignment);
  }

  void _onBackground() {
    _foreground = false;
    _stopSubscription();
  }

  void _onAssignmentChanged(Assignment? assignment) {
    if (assignment?.id == _assignmentId) {
      _assignment = assignment ?? _assignment;
      _emit();
      return;
    }
    _generation++;
    _assignmentId = assignment?.id;
    _assignment = assignment;
    _plan = null;
    _lastFetchAt = null;
    _fetching = false;
    _routeStale = false;
    _locationFailure = null;
    if (assignment == null) {
      _fix = null;
      _stopSubscription();
    } else {
      _syncSubscription();
      unawaited(_maybeFetchRoute());
    }
    _emit();
  }

  void _syncSubscription() {
    if (!ref.mounted) return;
    final shouldRun =
        ref.read(currentUserIdProvider) != null &&
        _assignment != null &&
        _foreground;
    if (shouldRun && _subscription == null) {
      _subscription = ref
          .read(locationRepositoryProvider)
          .watchPosition()
          .listen(
            _onFix,
            onError: (Object error, StackTrace _) => _onLocationError(error),
            onDone: _onStreamDone,
            cancelOnError: false,
          );
    } else if (!shouldRun) {
      _stopSubscription();
    }
  }

  /// The position stream completed on its own (as opposed to our
  /// cancel, which does not fire onDone). Clear the dead subscription
  /// so a later [_syncSubscription] can replace it, and reopen it
  /// shortly — unless the last error was a GPS/permission block, in
  /// which case tracking stays stopped until the next resume or
  /// reconnect resyncs it.
  void _onStreamDone() {
    _subscription = null;
    if (_assignment == null || !_foreground) return;
    if (ref.read(currentUserIdProvider) == null) return;
    if (_locationFailure is LocationPermissionDeniedFailure ||
        _locationFailure is LocationServiceDisabledFailure) {
      return;
    }
    _resubscribeTimer?.cancel();
    _resubscribeTimer = Timer(const Duration(seconds: 1), () {
      _resubscribeTimer = null;
      _syncSubscription();
    });
  }

  void _stopSubscription() {
    _resubscribeTimer?.cancel();
    _resubscribeTimer = null;
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) unawaited(subscription.cancel());
  }

  /// Permission was just granted in-app. After a blocked failure the
  /// subscription was deliberately not restarted, and the grant may
  /// not produce an app resume — restart it now so the map recovers
  /// together with location publishing.
  void restartLocationSubscription() {
    _locationFailure = null;
    _stopSubscription();
    _syncSubscription();
    _emit();
  }

  void _onFix(LocationFix fix) {
    if (_assignment == null) return;
    _fix = fix;
    _locationFailure = null;
    _emit();
    unawaited(_maybeFetchRoute());
  }

  void _onLocationError(Object error) {
    _locationFailure = error is Failure
        ? error
        : UnexpectedFailure(cause: error);
    _emit();
  }

  Future<void> _maybeFetchRoute() async {
    final assignment = _assignment;
    final fix = _fix;
    if (assignment == null || fix == null || _fetching) return;
    final plan = _plan;
    final sinceLastFetch = _lastFetchAt == null
        ? null
        : _now().difference(_lastFetchAt!);
    final distanceFromRoute = plan == null
        ? 0.0
        : distanceToRouteMeters(plan.points, fix.point);
    if (!shouldRefetchRoute(
      hasRoute: plan != null,
      isFallback: plan?.isFallback ?? false,
      retryableFallback: plan?.retryableFallback ?? false,
      stale: _routeStale,
      distanceFromRouteMeters: distanceFromRoute,
      sinceLastFetch: sinceLastFetch,
    )) {
      return;
    }
    // shouldRefetchRoute encodes the fallback policy: a missing-key
    // fallback is never retried on a timer (it cannot succeed and
    // must not burn ORS calls), while a failed-request fallback
    // retries after the long interval or when stale.
    await _fetchRoute(assignment, fix);
  }

  Future<void> _fetchRoute(Assignment assignment, LocationFix fix) async {
    _fetching = true;
    final generation = _generation;
    _emit();
    try {
      final plan = await ref
          .read(routingRepositoryProvider)
          .getRoute(from: fix.point, to: assignment.incident.location);
      if (!ref.mounted || generation != _generation) return;
      if (_assignmentId != assignment.id) return;
      _plan = plan;
      _lastFetchAt = _now();
      _routeStale = false;
    } on Failure {
      // The routing repository degrades to a fallback plan itself;
      // anything escaping it keeps the route already on screen.
    } catch (_) {
      // Keep the route already on screen.
    } finally {
      if (generation == _generation) _fetching = false;
    }
    _emit();
  }

  void _emit() {
    if (!ref.mounted) return;
    state = MissionState(
      assignment: _assignment,
      fix: _fix,
      plan: _plan,
      isFetchingRoute: _fetching,
      locationFailure: _locationFailure,
    );
  }
}
