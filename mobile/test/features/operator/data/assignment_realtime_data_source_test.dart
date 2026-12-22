import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_event.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/assignment_realtime_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_status.dart';

import '../../../core/realtime/fake_realtime_client.dart';

Map<String, Object?> _assignmentJson({String status = 'assigned'}) => {
  'id': 11,
  'incidentId': 12,
  'operatorId': 7,
  'operatorName': 'Sam Operator',
  'status': status,
  'assignedAt': '2026-12-21T10:16:00Z',
  'arrivedAt': null,
  'resolvedAt': null,
  'incident': {
    'id': 12,
    'citizenId': 3,
    'lat': 24.713552,
    'lng': 46.675297,
    'severity': 4,
    'description': 'Car crash',
    'status': 'assigned',
    'createdAt': '2026-12-21T10:15:30.123Z',
  },
};

RealtimeEvent _event(
  Map<String, Object?> data, {
  String name = 'assignment:created',
}) => RealtimeEvent(
  name: name,
  timestamp: DateTime.utc(2026, 12, 21, 10, 16),
  data: data,
);

void main() {
  late FakeRealtimeClient client;
  late AssignmentRealtimeDataSource source;

  setUp(() {
    client = FakeRealtimeClient();
    source = AssignmentRealtimeDataSource(client);
  });

  tearDown(() => client.dispose());

  test('maps an assignment:created event to an assignment', () async {
    final assignments = <Assignment>[];
    final subscription = source
        .assignmentsCreated('/topic/operator.7')
        .listen(assignments.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    client.emitEvent('/topic/operator.7', _event(_assignmentJson()));
    await pumpEventQueue();

    expect(client.subscribedDestinations, ['/topic/operator.7']);
    expect(assignments.single.id, 11);
    expect(assignments.single.status, AssignmentStatus.assigned);
    expect(assignments.single.incident.description, 'Car crash');
  });

  test('ignores events with other names', () async {
    final assignments = <Assignment>[];
    final subscription = source
        .assignmentsCreated('/topic/operator.7')
        .listen(assignments.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    client.emitEvent(
      '/topic/operator.7',
      _event(_assignmentJson(), name: 'assignment:updated'),
    );
    await pumpEventQueue();

    expect(assignments, isEmpty);
  });

  test('forwards malformed payloads as errors and keeps listening', () async {
    final assignments = <Assignment>[];
    final errors = <Object>[];
    final subscription = source
        .assignmentsCreated('/topic/operator.7')
        .listen(assignments.add, onError: errors.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    client.emitEvent('/topic/operator.7', _event(_assignmentJson(status: 'x')));
    client.emitEvent('/topic/operator.7', _event({'id': 11}));
    client.emitEvent('/topic/operator.7', _event(_assignmentJson()));
    await pumpEventQueue();

    expect(errors, hasLength(2));
    expect(assignments, hasLength(1));
  });
}
