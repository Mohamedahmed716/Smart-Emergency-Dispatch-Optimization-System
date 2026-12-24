import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_reconnect_signal.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/route_plan.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/active_assignment_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/mission_controller.dart';

import '../../operator_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late OperatorTestHarness harness;
  late StreamController<LocationFix> fixes;
  var routingCallCount = 0;

  final operatorPoint = GeoPoint(latitude: 24.713552, longitude: 46.675297);
  final midPoint = GeoPoint(latitude: 24.718552, longitude: 46.675297);

  LocationFix fixAt(GeoPoint point) =>
      LocationFix(point: point, accuracyInMeters: 10);

  RoutePlan routePlan() => RoutePlan(
    points: [operatorPoint, midPoint, testIncidentPoint],
    distanceMeters: 2000,
    durationSeconds: 600,
    isFallback: false,
  );

  RoutePlan fallbackPlan() => RoutePlan(
    points: [operatorPoint, testIncidentPoint],
    distanceMeters: operatorPoint.distanceTo(testIncidentPoint),
    durationSeconds: null,
    isFallback: true,
    retryableFallback: true,
  );

  setUpAll(() {
    registerFallbackValue(GeoPoint(latitude: 0, longitude: 0));
  });

  setUp(() {
    routingCallCount = 0;
    harness = createOperatorHarness();
    fixes = StreamController<LocationFix>.broadcast();
    when(() => harness.locations.watchPosition())
        .thenAnswer((_) => fixes.stream);
    when(() => harness.assignments.getActive())
        .thenAnswer((_) async => testAssignment());
    when(
      () => harness.routing.getRoute(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async {
      routingCallCount++;
      return routePlan();
    });
    harness.container.listen(activeAssignmentControllerProvider, (_, _) {});
    harness.container.listen(missionControllerProvider, (_, _) {});
  });

  tearDown(() async {
    await fixes.close();
    harness.dispose();
    await harness.realtime.dispose();
  });

  Future<void> pumpQueue([int times = 40]) async {
    for (var i = 0; i < times; i++) {
      await pumpEventQueue();
    }
  }

  Future<void> settle() async {
    await harness.waitSignedIn();
    await pumpQueue();
  }

  int routingCalls() => routingCallCount;

  test('fetches the route once on the first fix', () async {
    await settle();

    fixes.add(fixAt(operatorPoint));
    await pumpQueue();

    expect(routingCalls(), 1);
    final state = harness.container.read(missionControllerProvider);
    expect(state.assignment?.id, 11);
    expect(state.fix?.point, operatorPoint);
    expect(state.plan?.isFallback, isFalse);
    expect(state.displayedPoints, hasLength(3));
  });

  test('nearby fixes do not refetch the route', () async {
    await settle();
    fixes.add(fixAt(operatorPoint));
    await pumpQueue();
    expect(routingCalls(), 1);

    fixes.add(fixAt(midPoint));
    await pumpQueue();

    expect(routingCalls(), 1);
    final state = harness.container.read(missionControllerProvider);
    // The drawn route shrinks locally instead of refetching.
    expect(
      state.displayedPoints.first.latitude,
      closeTo(midPoint.latitude, 1e-6),
    );
    expect(state.displayedPoints.last, testIncidentPoint);
  });

  test('reconnect marks the route stale and the next fix refetches', () async {
    await settle();
    fixes.add(fixAt(operatorPoint));
    await pumpQueue();
    expect(routingCalls(), 1);

    harness.container.read(realtimeReconnectSignalProvider.notifier).notify();
    await pumpQueue();
    fixes.add(fixAt(midPoint));
    await pumpQueue();

    expect(routingCalls(), 2);
  });

  test('concurrent fixes during a fetch do not start another fetch', () async {
    final completer = Completer<RoutePlan>();
    when(
      () => harness.routing.getRoute(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) {
      routingCallCount++;
      return completer.future;
    });
    await settle();

    fixes.add(fixAt(operatorPoint));
    await pumpQueue(10);
    fixes.add(fixAt(midPoint));
    fixes.add(fixAt(GeoPoint(latitude: 24.0, longitude: 46.0)));
    await pumpQueue(10);

    expect(routingCalls(), 1);
    completer.complete(routePlan());
    await pumpQueue();

    expect(harness.container.read(missionControllerProvider).plan, isNotNull);
  });

  test('fallback route follows the operator without refetching', () async {
    when(
      () => harness.routing.getRoute(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async {
      routingCallCount++;
      return fallbackPlan();
    });
    await settle();

    fixes.add(fixAt(operatorPoint));
    await pumpQueue();
    expect(routingCalls(), 1);

    final moved = GeoPoint(latitude: 24.72, longitude: 46.675297);
    fixes.add(fixAt(moved));
    await pumpQueue();

    expect(routingCalls(), 1);
    final state = harness.container.read(missionControllerProvider);
    expect(state.plan?.isFallback, isTrue);
    expect(state.displayedPoints, [moved, testIncidentPoint]);
    expect(state.etaSeconds, isNull);
    expect(
      state.distanceRemainingMeters,
      closeTo(moved.distanceTo(testIncidentPoint), 1),
    );
  });

  test('a fallback route recovers to a real route after an outage', () async {
    var calls = 0;
    when(
      () => harness.routing.getRoute(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async {
      routingCallCount++;
      calls++;
      return calls == 1 ? fallbackPlan() : routePlan();
    });
    await settle();

    fixes.add(fixAt(operatorPoint));
    await pumpQueue();
    expect(routingCalls(), 1);
    expect(
      harness.container.read(missionControllerProvider).plan?.isFallback,
      isTrue,
    );

    // Reconnect marks the route stale; the next fix refetches and
    // the mission recovers from the straight line to a real route.
    harness.container.read(realtimeReconnectSignalProvider.notifier).notify();
    await pumpQueue();
    fixes.add(fixAt(midPoint));
    await pumpQueue();

    expect(routingCalls(), 2);
    final state = harness.container.read(missionControllerProvider);
    expect(state.plan?.isFallback, isFalse);
    expect(state.plan?.retryableFallback, isFalse);
  });

  test('assignment cleared by a refetch clears the mission', () async {
    var calls = 0;
    when(() => harness.assignments.getActive()).thenAnswer((_) async {
      calls++;
      return calls == 1 ? testAssignment() : null;
    });
    await settle();
    fixes.add(fixAt(operatorPoint));
    await pumpQueue();
    expect(
      harness.container.read(missionControllerProvider).assignment,
      isNotNull,
    );

    harness.container.read(realtimeReconnectSignalProvider.notifier).notify();
    await pumpQueue();

    final state = harness.container.read(missionControllerProvider);
    expect(state.assignment, isNull);
    expect(state.plan, isNull);
    expect(state.fix, isNull);
  });

  test('location stream errors are surfaced without crashing', () async {
    await settle();
    fixes.add(fixAt(operatorPoint));
    await pumpQueue();

    fixes.addError(const LocationServiceDisabledFailure());
    await pumpQueue();

    final state = harness.container.read(missionControllerProvider);
    expect(state.locationFailure, isA<LocationServiceDisabledFailure>());
    expect(state.fix?.point, operatorPoint);
  });

  test('stream completion clears the subscription and recovers', () async {
    final secondFixes = StreamController<LocationFix>.broadcast();
    addTearDown(secondFixes.close);
    var watchCalls = 0;
    when(() => harness.locations.watchPosition()).thenAnswer((_) {
      watchCalls++;
      return watchCalls == 1 ? fixes.stream : secondFixes.stream;
    });
    await settle();

    fixes.add(fixAt(operatorPoint));
    await pumpQueue();
    expect(
      harness.container.read(missionControllerProvider).fix?.point,
      operatorPoint,
    );

    // The platform stream completes while the mission is visible.
    await fixes.close();
    await pumpQueue();

    // After the resubscribe delay a replacement stream is opened.
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    await pumpQueue();
    expect(watchCalls, 2);

    secondFixes.add(fixAt(midPoint));
    await pumpQueue();
    expect(
      harness.container.read(missionControllerProvider).fix?.point,
      midPoint,
    );
  });

  test('blocked stream completion does not auto-resubscribe', () async {
    var watchCalls = 0;
    when(() => harness.locations.watchPosition()).thenAnswer((_) {
      watchCalls++;
      return fixes.stream;
    });
    await settle();

    fixes.add(fixAt(operatorPoint));
    await pumpQueue();
    fixes.addError(const LocationServiceDisabledFailure());
    await fixes.close();
    await pumpQueue();

    await Future<void>.delayed(const Duration(milliseconds: 1200));
    await pumpQueue();
    expect(watchCalls, 1);
  });

  test('signed out: idle mission state', () async {
    final signedOut = createOperatorHarness(signedIn: false);
    addTearDown(() async {
      signedOut.dispose();
      await signedOut.realtime.dispose();
    });
    signedOut.container.listen(missionControllerProvider, (_, _) {});
    for (var i = 0; i < 20; i++) {
      await pumpEventQueue();
    }

    final state = signedOut.container.read(missionControllerProvider);
    expect(state.assignment, isNull);
    expect(state.plan, isNull);
  });
}
