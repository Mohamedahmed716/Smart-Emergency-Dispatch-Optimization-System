import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_event.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_reconnect_signal.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/assignment_realtime_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/active_assignment_controller.dart';

import '../../operator_test_harness.dart';

Map<String, Object?> _assignmentJson({int id = 11}) => {
  'id': id,
  'incidentId': 12,
  'operatorId': 7,
  'operatorName': 'Sam Operator',
  'status': 'assigned',
  'assignedAt': '2026-12-21T10:16:00Z',
  'arrivedAt': null,
  'resolvedAt': null,
  'incident': {
    'id': 12,
    'citizenId': 3,
    'lat': 24.723552,
    'lng': 46.675297,
    'severity': 4,
    'description': 'Car crash at the intersection',
    'status': 'assigned',
    'createdAt': '2026-12-21T10:15:30.123Z',
  },
};

void main() {
  late OperatorTestHarness harness;

  setUp(() {
    harness = createOperatorHarness();
    final realtimeSource = AssignmentRealtimeDataSource(harness.realtime);
    when(() => harness.assignments.watchAssignmentCreated(any()))
        .thenAnswer((invocation) {
          final userId = invocation.positionalArguments.single as int;
          return realtimeSource.assignmentsCreated('/topic/operator.$userId');
        });
  });

  tearDown(() async {
    harness.dispose();
    await harness.realtime.dispose();
  });

  Future<void> pumpQueue([int times = 30]) async {
    for (var i = 0; i < times; i++) {
      await pumpEventQueue();
    }
  }

  void listenActive() {
    harness.container.listen(activeAssignmentControllerProvider, (_, _) {});
  }

  Assignment? currentAssignment() => harness.container
      .read(activeAssignmentControllerProvider)
      .value
      ?.assignment;

  RealtimeEvent createdEvent(Object? data) => RealtimeEvent(
    name: 'assignment:created',
    timestamp: DateTime.utc(2026, 12, 21, 10, 16),
    data: data as Map<String, Object?>,
  );

  test('signed out: idle state and no repository call', () async {
    final signedOut = createOperatorHarness(signedIn: false);
    addTearDown(() async {
      signedOut.dispose();
      await signedOut.realtime.dispose();
    });
    signedOut.container.listen(activeAssignmentControllerProvider, (_, _) {});
    await signedOut.waitSignedIn();
    for (var i = 0; i < 10; i++) {
      await pumpEventQueue();
    }

    final state = signedOut.container
        .read(activeAssignmentControllerProvider)
        .value;
    expect(state, isNotNull);
    expect(state!.assignment, isNull);
    verifyNever(() => signedOut.assignments.getActive());
  });

  test('initial 204 means idle', () async {
    when(() => harness.assignments.getActive()).thenAnswer((_) async => null);
    listenActive();
    await harness.waitSignedIn();
    await pumpQueue();

    expect(currentAssignment(), isNull);
    verify(() => harness.assignments.getActive()).called(1);
  });

  test('initial active assignment is exposed', () async {
    when(() => harness.assignments.getActive())
        .thenAnswer((_) async => testAssignment());
    listenActive();
    await harness.waitSignedIn();
    await pumpQueue();

    expect(currentAssignment()?.id, 11);
  });

  test('initial failure surfaces as a failure error', () async {
    when(() => harness.assignments.getActive())
        .thenThrow(const NoConnectionFailure());
    listenActive();
    await harness.waitSignedIn();
    await pumpQueue();

    final state = harness.container.read(activeAssignmentControllerProvider);
    expect(state.error, isA<NoConnectionFailure>());
  });

  test('assignment:created event applies live', () async {
    when(() => harness.assignments.getActive()).thenAnswer((_) async => null);
    listenActive();
    await harness.waitSignedIn();
    await pumpQueue();
    expect(currentAssignment(), isNull);

    harness.realtime.emitEvent(
      '/topic/operator.7',
      createdEvent(_assignmentJson()),
    );
    await pumpQueue();

    expect(currentAssignment()?.id, 11);
  });

  test('event during the initial fetch wins over a stale 204', () async {
    final completer = Completer<Assignment?>();
    when(() => harness.assignments.getActive())
        .thenAnswer((_) => completer.future);
    listenActive();
    await harness.waitSignedIn();
    await pumpQueue(10);

    harness.realtime.emitEvent(
      '/topic/operator.7',
      createdEvent(_assignmentJson()),
    );
    await pumpQueue(10);
    completer.complete(null);
    await pumpQueue();

    expect(currentAssignment()?.id, 11);
  });

  test('reconnect refetches and replaces the assignment', () async {
    var calls = 0;
    when(() => harness.assignments.getActive()).thenAnswer((_) async {
      calls++;
      return calls == 1 ? null : testAssignment();
    });
    listenActive();
    await harness.waitSignedIn();
    await pumpQueue();
    expect(currentAssignment(), isNull);

    harness.container.read(realtimeReconnectSignalProvider.notifier).notify();
    await pumpQueue();

    expect(currentAssignment()?.id, 11);
    expect(calls, greaterThanOrEqualTo(2));
  });

  test('a second reconnect refreshes again after a successful one', () async {
    var calls = 0;
    when(() => harness.assignments.getActive()).thenAnswer((_) async {
      calls++;
      return switch (calls) {
        1 => null,
        2 => testAssignment(id: 11),
        _ => testAssignment(id: 12),
      };
    });
    listenActive();
    await harness.waitSignedIn();
    await pumpQueue();
    expect(currentAssignment(), isNull);

    harness.container.read(realtimeReconnectSignalProvider.notifier).notify();
    await pumpQueue();
    expect(currentAssignment()?.id, 11);

    harness.container.read(realtimeReconnectSignalProvider.notifier).notify();
    await pumpQueue();

    expect(calls, 3);
    expect(currentAssignment()?.id, 12);
  });

  test('a live assignment after a successful refresh still applies', () async {
    when(() => harness.assignments.getActive())
        .thenAnswer((_) async => testAssignment(id: 11));
    listenActive();
    await harness.waitSignedIn();
    await pumpQueue();
    expect(currentAssignment()?.id, 11);

    // One successful reconnect refetch first…
    harness.container.read(realtimeReconnectSignalProvider.notifier).notify();
    await pumpQueue();
    expect(currentAssignment()?.id, 11);

    // …then a live event must not be swallowed by a wedged refresh.
    harness.realtime.emitEvent(
      '/topic/operator.7',
      createdEvent(_assignmentJson(id: 12)),
    );
    await pumpQueue();

    expect(currentAssignment()?.id, 12);
  });

  test('reconnect returning 204 clears the mission', () async {
    var calls = 0;
    when(() => harness.assignments.getActive()).thenAnswer((_) async {
      calls++;
      return calls == 1 ? testAssignment() : null;
    });
    listenActive();
    await harness.waitSignedIn();
    await pumpQueue();
    expect(currentAssignment()?.id, 11);

    harness.container.read(realtimeReconnectSignalProvider.notifier).notify();
    await pumpQueue();

    expect(currentAssignment(), isNull);
  });

  test('failed silent refetch keeps the last assignment', () async {
    var calls = 0;
    when(() => harness.assignments.getActive()).thenAnswer((_) async {
      calls++;
      if (calls == 1) return testAssignment();
      throw const NoConnectionFailure();
    });
    listenActive();
    await harness.waitSignedIn();
    await pumpQueue();

    harness.container.read(realtimeReconnectSignalProvider.notifier).notify();
    await pumpQueue();

    final state = harness.container
        .read(activeAssignmentControllerProvider)
        .value;
    expect(state!.assignment?.id, 11);
    expect(state.refreshFailure, isA<NoConnectionFailure>());
  });

  test('malformed event triggers a refetch', () async {
    when(() => harness.assignments.getActive()).thenAnswer((_) async => null);
    listenActive();
    await harness.waitSignedIn();
    await pumpQueue();
    clearInteractions(harness.assignments);

    harness.realtime.emitEvent('/topic/operator.7', createdEvent({'id': 11}));
    await pumpQueue();

    verify(() => harness.assignments.getActive()).called(1);
  });

  test('reconnect during initial fetch forces a second fetch', () async {
    final first = Completer<Assignment?>();
    var calls = 0;
    when(() => harness.assignments.getActive()).thenAnswer((_) async {
      calls++;
      return calls == 1 ? first.future : testAssignment();
    });
    listenActive();
    await harness.waitSignedIn();
    await pumpQueue(10);

    harness.container.read(realtimeReconnectSignalProvider.notifier).notify();
    await pumpQueue(10);
    first.complete(null);
    await pumpQueue();

    expect(calls, 2);
    expect(currentAssignment()?.id, 11);
  });
}
