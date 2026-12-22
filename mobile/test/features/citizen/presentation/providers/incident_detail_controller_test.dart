import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_event.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_reconnect_signal.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/data_sources/incident_realtime_data_source.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/incident_providers.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/repositories/incident_repository.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/incident_detail_controller.dart';

import '../../../../core/realtime/fake_realtime_client.dart';

class MockIncidentRepository extends Mock implements IncidentRepository {}

final _point = GeoPoint(latitude: 24.713552, longitude: 46.675297);
final _userId = StateProvider<int>((ref) => 3);

Incident _incident({
  int id = 12,
  IncidentStatus status = IncidentStatus.pending,
  String description = 'Car crash',
}) => Incident(
  id: id,
  location: _point,
  severity: Severity(4),
  description: description,
  status: status,
  createdAt: DateTime.utc(2026, 12, 21, 10, 15, 30),
);

Map<String, Object?> _json({int id = 12, String status = 'assigned'}) => {
  'id': id,
  'lat': 24.713552,
  'lng': 46.675297,
  'severity': 4,
  'description': 'Car crash',
  'status': status,
  'createdAt': '2026-12-21T10:15:30.123Z',
  'assignedAt': null,
  'arrivedAt': null,
  'resolvedAt': null,
  'assignment': null,
};

RealtimeEvent _event(Map<String, Object?> data) => RealtimeEvent(
  name: 'incident:status_updated',
  timestamp: DateTime.utc(2026, 12, 21, 10, 16),
  data: data,
);

void main() {
  late MockIncidentRepository repository;
  late FakeRealtimeClient realtime;
  late ProviderContainer container;

  setUp(() {
    repository = MockIncidentRepository();
    realtime = FakeRealtimeClient();
    when(() => repository.watchStatusUpdates(any())).thenAnswer((invocation) {
      final incidentId = invocation.positionalArguments.single as int;
      return IncidentRealtimeDataSource(realtime)
          .statusUpdates('/topic/incident.$incidentId');
    });
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        incidentRepositoryProvider.overrideWithValue(repository),
        incidentRealtimeDataSourceProvider.overrideWithValue(
          IncidentRealtimeDataSource(realtime),
        ),
        currentUserIdProvider.overrideWith((ref) => ref.watch(_userId)),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(realtime.dispose);
  });

  IncidentDetail listenTo() {
    final subscription = container.listen(
      incidentDetailProvider(12),
      (_, _) {},
    );
    addTearDown(subscription.close);
    return container.read(incidentDetailProvider(12).notifier);
  }

  Future<Incident> loaded() async {
    await pumpEventQueue();
    final value = container.read(incidentDetailProvider(12)).value;
    expect(value, isNotNull);
    return value!;
  }

  test('loads the incident and subscribes to its topic', () async {
    when(() => repository.getById(12)).thenAnswer((_) async => _incident());
    listenTo();

    final incident = await loaded();

    expect(incident.id, 12);
    expect(realtime.subscribedDestinations, ['/topic/incident.12']);
    verify(() => repository.getById(12)).called(1);
  });

  test('refetches when reconnect fires during the initial load', () async {
    final initial = Completer<Incident>();
    var requests = 0;
    when(() => repository.getById(12)).thenAnswer((_) {
      requests++;
      if (requests == 1) return initial.future;
      return Future.value(_incident(status: IncidentStatus.assigned));
    });
    listenTo();
    await pumpEventQueue();

    container.read(realtimeReconnectSignalProvider.notifier).notify();
    initial.complete(_incident());
    await pumpEventQueue();
    await pumpEventQueue();

    final incident = await loaded();
    expect(requests, 2);
    expect(incident.status, IncidentStatus.assigned);
  });

  test('exposes not-found and forbidden failures as errors', () async {
    when(() => repository.getById(12))
        .thenAnswer((_) async => throw const NotFoundFailure());
    listenTo();
    await pumpEventQueue();

    final notFound = container.read(incidentDetailProvider(12));
    expect(notFound.error, isA<NotFoundFailure>());

    when(() => repository.getById(12))
        .thenAnswer((_) async => throw const ForbiddenFailure());
    container.invalidate(incidentDetailProvider(12));
    await pumpEventQueue();

    final forbidden = container.read(incidentDetailProvider(12));
    expect(forbidden.error, isA<ForbiddenFailure>());
  });

  test('applies a matching event without refetching', () async {
    when(() => repository.getById(12)).thenAnswer((_) async => _incident());
    listenTo();
    await loaded();

    realtime.emitEvent('/topic/incident.12', _event(_json(status: 'arrived')));
    await pumpEventQueue();

    expect((await loaded()).status, IncidentStatus.arrived);
    verify(() => repository.getById(12)).called(1);
  });

  test('ignores events for other incidents', () async {
    when(() => repository.getById(12)).thenAnswer((_) async => _incident());
    listenTo();
    await loaded();

    realtime.emitEvent('/topic/incident.12', _event(_json(id: 99)));
    await pumpEventQueue();

    expect((await loaded()).status, IncidentStatus.pending);
  });

  test('an event during the initial fetch wins over the fetch', () async {
    final fetch = Completer<Incident>();
    when(() => repository.getById(12)).thenAnswer((_) => fetch.future);
    listenTo();
    await pumpEventQueue();

    realtime.emitEvent('/topic/incident.12', _event(_json(status: 'resolved')));
    await pumpEventQueue();

    fetch.complete(_incident());
    expect((await loaded()).status, IncidentStatus.resolved);
  });

  test('silent refresh replaces data and keeps it on failure', () async {
    when(() => repository.getById(12))
        .thenAnswer((_) async => _incident(status: IncidentStatus.assigned));
    listenTo();
    await loaded();

    container.read(realtimeReconnectSignalProvider.notifier).notify();
    await pumpEventQueue();
    await pumpEventQueue();
    expect((await loaded()).status, IncidentStatus.assigned);

    when(() => repository.getById(12))
        .thenAnswer((_) async => throw const NoConnectionFailure());
    await container.read(incidentDetailProvider(12).notifier).refresh();

    expect((await loaded()).status, IncidentStatus.assigned);
  });

  test('does not publish an old-user refresh after account switch', () async {
    when(() => repository.getById(12)).thenAnswer((_) async => _incident());
    final notifier = listenTo();
    await loaded();

    final oldRefresh = Completer<Incident>();
    when(() => repository.getById(12)).thenAnswer((_) => oldRefresh.future);
    final refreshing = notifier.refresh();
    await pumpEventQueue();

    container.read(_userId.notifier).state = 8;
    when(() => repository.getById(12)).thenAnswer(
      (_) async => _incident(
        status: IncidentStatus.assigned,
        description: 'User 8 incident',
      ),
    );
    await pumpEventQueue();
    await pumpEventQueue();
    expect((await loaded()).description, 'User 8 incident');

    oldRefresh.complete(_incident(description: 'Old user incident'));
    await refreshing;
    await pumpEventQueue();

    final current = await loaded();
    expect(current.description, 'User 8 incident');
    expect(current.status, IncidentStatus.assigned);
  });

  test('cancels the subscription when disposed', () async {
    when(() => repository.getById(12)).thenAnswer((_) async => _incident());
    final subscription = container.listen(
      incidentDetailProvider(12),
      (_, _) {},
    );
    await pumpEventQueue();
    expect(realtime.activeSubscriptions, 1);

    subscription.close();
    await pumpEventQueue();
    expect(realtime.activeSubscriptions, 0);
  });
}
