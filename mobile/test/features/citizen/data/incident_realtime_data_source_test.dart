import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_event.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/data_sources/incident_realtime_data_source.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';

import '../../../core/realtime/fake_realtime_client.dart';

Map<String, Object?> _incidentJson({int id = 12, String status = 'assigned'}) =>
    {
      'id': id,
      'lat': 24.713552,
      'lng': 46.675297,
      'severity': 4,
      'description': 'Car crash',
      'status': status,
      'createdAt': '2026-12-21T10:15:30.123Z',
      'assignedAt': '2026-12-21T10:16:00Z',
      'arrivedAt': null,
      'resolvedAt': null,
      'assignment': null,
    };

RealtimeEvent _event(
  Map<String, Object?> data, {
  String name = 'incident:status_updated',
}) => RealtimeEvent(
  name: name,
  timestamp: DateTime.utc(2026, 12, 21, 10, 16),
  data: data,
);

void main() {
  late FakeRealtimeClient client;
  late IncidentRealtimeDataSource source;

  setUp(() {
    client = FakeRealtimeClient();
    source = IncidentRealtimeDataSource(client);
  });

  tearDown(() => client.dispose());

  test('maps a status_updated event to an incident', () async {
    final incidents = <Incident>[];
    final subscription = source
        .statusUpdates('/topic/citizen.3')
        .listen(incidents.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    client.emitEvent(
      '/topic/citizen.3',
      _event(_incidentJson(status: 'arrived')),
    );
    await pumpEventQueue();

    expect(client.subscribedDestinations, ['/topic/citizen.3']);
    expect(incidents.single.status, IncidentStatus.arrived);
    expect(incidents.single.assignedAt, isNotNull);
  });

  test('ignores events with other names', () async {
    final events = <Object?>[];
    final subscription = source
        .statusUpdates('/topic/incident.12')
        .listen(events.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    client.emitEvent(
      '/topic/incident.12',
      _event(_incidentJson(), name: 'incident:created'),
    );
    await pumpEventQueue();

    expect(events, isEmpty);
  });

  test('forwards malformed payloads as errors and keeps listening', () async {
    final errors = <Object>[];
    final incidents = <Object?>[];
    final subscription = source
        .statusUpdates('/topic/citizen.3')
        .listen(incidents.add, onError: errors.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    client.emitEvent('/topic/citizen.3', _event(_incidentJson(status: 'x')));
    await pumpEventQueue();
    client.emitEvent('/topic/citizen.3', _event({'id': 12}));
    await pumpEventQueue();
    client.emitEvent('/topic/citizen.3', _event(_incidentJson()));
    await pumpEventQueue();

    expect(errors, hasLength(2));
    expect(incidents, hasLength(1));
  });
}
