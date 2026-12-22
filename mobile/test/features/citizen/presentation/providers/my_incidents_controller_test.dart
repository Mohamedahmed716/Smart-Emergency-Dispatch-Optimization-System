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
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_page.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/repositories/incident_repository.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/my_incidents_controller.dart';

import '../../../../core/realtime/fake_realtime_client.dart';

class MockIncidentRepository extends Mock implements IncidentRepository {}

final _userId = StateProvider<int?>((ref) => 3);

final _point = GeoPoint(latitude: 24.713552, longitude: 46.675297);

Incident _incident({
  int id = 12,
  IncidentStatus status = IncidentStatus.pending,
}) => Incident(
  id: id,
  location: _point,
  severity: Severity(4),
  description: 'Incident $id',
  status: status,
  createdAt: DateTime.utc(2026, 12, 21, 10, 15, 30),
);

IncidentPage _page(int page, List<Incident> items, int total) =>
    IncidentPage(items: items, page: page, limit: 20, total: total);

Map<String, Object?> _json({int id = 12, String status = 'assigned'}) => {
  'id': id,
  'lat': 24.713552,
  'lng': 46.675297,
  'severity': 4,
  'description': 'Incident $id',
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
    when(() => repository.watchMyStatusUpdates(any())).thenAnswer((invocation) {
      final userId = invocation.positionalArguments.single as int;
      return IncidentRealtimeDataSource(realtime)
          .statusUpdates('/topic/citizen.$userId');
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

  void stubPage(
    int page,
    Future<IncidentPage> Function() answer, {
    IncidentStatus? status,
  }) {
    when(() => repository.getMine(page: page, limit: 20, status: status))
        .thenAnswer((_) => answer());
  }

  ProviderSubscription<AsyncValue<MyIncidentListState>> listenTo(
    IncidentStatus? filter,
  ) {
    final subscription = container.listen(
      myIncidentsProvider(filter),
      (_, _) {},
    );
    addTearDown(subscription.close);
    return subscription;
  }

  MyIncidents notifier([IncidentStatus? filter]) =>
      container.read(myIncidentsProvider(filter).notifier);

  Future<MyIncidentListState> loaded([IncidentStatus? filter]) async {
    await pumpEventQueue();
    final value = container.read(myIncidentsProvider(filter)).value;
    expect(value, isNotNull);
    return value!;
  }

  test('loads page 1 and subscribes to the citizen topic', () async {
    stubPage(1, () async => _page(1, [_incident(id: 12)], 1));
    listenTo(null);

    final state = await loaded();

    expect(state.items.map((incident) => incident.id), [12]);
    expect(state.hasMore, isFalse);
    expect(realtime.subscribedDestinations, ['/topic/citizen.3']);
    verify(() => repository.getMine(page: 1, limit: 20, status: null))
        .called(1);
  });

  test('forwards the status filter of the family argument', () async {
    stubPage(
      1,
      () async => _page(1, [_incident(status: IncidentStatus.assigned)], 1),
      status: IncidentStatus.assigned,
    );
    listenTo(IncidentStatus.assigned);

    final state = await loaded(IncidentStatus.assigned);

    expect(state.items.single.status, IncidentStatus.assigned);
    verify(
      () => repository.getMine(
        page: 1,
        limit: 20,
        status: IncidentStatus.assigned,
      ),
    ).called(1);
  });

  test(
    'refetches when an unknown incident event arrives during initial load',
    () async {
      final initial = Completer<IncidentPage>();
      var requests = 0;
      when(() => repository.getMine(page: 1, limit: 20, status: null))
          .thenAnswer((_) {
            requests++;
            if (requests == 1) return initial.future;
            return Future.value(
              _page(1, [_incident(id: 8, status: IncidentStatus.assigned)], 1),
            );
          });
      listenTo(null);
      await pumpEventQueue();

      realtime.emitEvent('/topic/citizen.3', _event(_json(id: 8)));
      initial.complete(_page(1, const [], 0));
      await pumpEventQueue();
      await pumpEventQueue();

      final state = await loaded();
      expect(requests, 2);
      expect(state.items.single.id, 8);
    },
  );

  test(
    'refetches when an initial event leaves the active status filter',
    () async {
      final initial = Completer<IncidentPage>();
      var requests = 0;
      when(
        () => repository.getMine(
          page: 1,
          limit: 20,
          status: IncidentStatus.pending,
        ),
      ).thenAnswer((_) {
        requests++;
        if (requests == 1) {
          return initial.future;
        }
        return Future.value(_page(1, const [], 0));
      });
      listenTo(IncidentStatus.pending);
      await pumpEventQueue();

      realtime.emitEvent(
        '/topic/citizen.3',
        _event(_json(id: 8, status: 'assigned')),
      );
      initial.complete(_page(1, [_incident(id: 8)], 1));
      await pumpEventQueue();
      await pumpEventQueue();

      final state = await loaded(IncidentStatus.pending);
      expect(requests, 2);
      expect(state.items, isEmpty);
    },
  );

  test('refetches when reconnect fires during initial load', () async {
    final initial = Completer<IncidentPage>();
    var requests = 0;
    when(() => repository.getMine(page: 1, limit: 20, status: null))
        .thenAnswer((_) {
          requests++;
          if (requests == 1) return initial.future;
          return Future.value(_page(1, [_incident(id: 9)], 1));
        });
    listenTo(null);
    await pumpEventQueue();

    container.read(realtimeReconnectSignalProvider.notifier).notify();
    initial.complete(_page(1, [_incident(id: 1)], 1));
    await pumpEventQueue();
    await pumpEventQueue();

    final state = await loaded();
    expect(requests, 2);
    expect(state.items.single.id, 9);
  });

  test('loadMore appends once despite duplicate calls', () async {
    stubPage(1, () async => _page(1, [_incident(id: 1)], 3));
    final page2 = Completer<IncidentPage>();
    stubPage(2, () => page2.future);
    listenTo(null);
    await loaded();

    final first = notifier().loadMore();
    final second = notifier().loadMore();
    page2.complete(_page(2, [_incident(id: 2), _incident(id: 3)], 3));
    await Future.wait([first, second]);

    final state = await loaded();
    expect(state.items.map((incident) => incident.id), [1, 2, 3]);
    expect(state.hasMore, isFalse);
    verify(() => repository.getMine(page: 2, limit: 20, status: null))
        .called(1);
  });

  test('loadMore failure keeps items and can be retried', () async {
    stubPage(1, () async => _page(1, [_incident(id: 1)], 2));
    var attempts = 0;
    stubPage(2, () async {
      attempts++;
      if (attempts == 1) throw const ServerFailure(statusCode: 500);
      return _page(2, [_incident(id: 2)], 2);
    });
    listenTo(null);
    await loaded();

    await notifier().loadMore();
    var state = await loaded();
    expect(state.items.map((incident) => incident.id), [1]);
    expect(state.moreError, isA<ServerFailure>());

    await notifier().loadMore();
    state = await loaded();
    expect(state.items.map((incident) => incident.id), [1, 2]);
    expect(state.moreError, isNull);
  });

  test('drops a stale loadMore result after a refresh', () async {
    stubPage(1, () async => _page(1, [_incident(id: 1)], 3));
    listenTo(null);
    await loaded();

    final page2 = Completer<IncidentPage>();
    stubPage(2, () => page2.future);
    final pendingLoadMore = notifier().loadMore();

    stubPage(1, () async => _page(1, [_incident(id: 9)], 3));
    await notifier().refresh();
    page2.complete(_page(2, [_incident(id: 2)], 3));
    await pendingLoadMore;

    final state = await loaded();
    expect(state.items.map((incident) => incident.id), [9]);
  });

  test('refetches after an unlisted event arrives during refresh', () async {
    stubPage(1, () async => _page(1, [_incident(id: 1)], 1));
    listenTo(null);
    await loaded();

    final inFlightRefresh = Completer<IncidentPage>();
    var pageOneRequests = 0;
    when(() => repository.getMine(page: 1, limit: 20, status: null)).thenAnswer(
      (_) {
        pageOneRequests++;
        if (pageOneRequests == 1) return inFlightRefresh.future;
        return Future.value(_page(1, [_incident(id: 5), _incident(id: 1)], 2));
      },
    );

    final refreshing = notifier().refresh();
    await pumpEventQueue();
    realtime.emitEvent('/topic/citizen.3', _event(_json(id: 5)));
    inFlightRefresh.complete(_page(1, [_incident(id: 1)], 1));
    await refreshing;

    final state = await loaded();
    expect(pageOneRequests, 2);
    expect(state.items.map((incident) => incident.id), [5, 1]);
  });

  test('refresh failure keeps the loaded list', () async {
    stubPage(1, () async => _page(1, [_incident(id: 1)], 1));
    listenTo(null);
    await loaded();

    stubPage(1, () async => throw const NoConnectionFailure());
    await notifier().refresh();

    final state = await loaded();
    expect(state.items.map((incident) => incident.id), [1]);
    expect(state.refreshError, isA<NoConnectionFailure>());
  });

  test('applies a status event to the loaded item in place', () async {
    stubPage(1, () async => _page(1, [_incident(id: 1), _incident(id: 2)], 2));
    listenTo(null);
    await loaded();

    realtime.emitEvent(
      '/topic/citizen.3',
      _event(_json(id: 2, status: 'arrived')),
    );
    await pumpEventQueue();

    final state = await loaded();
    expect(state.items.map((incident) => incident.id), [1, 2]);
    expect(state.items.last.status, IncidentStatus.arrived);
    verify(() => repository.getMine(page: 1, limit: 20, status: null))
        .called(1);
  });

  test('refetches when an event is not in the loaded items', () async {
    stubPage(1, () async => _page(1, [_incident(id: 1)], 1));
    listenTo(null);
    await loaded();

    stubPage(1, () async => _page(1, [_incident(id: 5), _incident(id: 1)], 2));
    realtime.emitEvent('/topic/citizen.3', _event(_json(id: 5)));
    await pumpEventQueue();
    await pumpEventQueue();

    final state = await loaded();
    expect(state.items.map((incident) => incident.id), [5, 1]);
    verify(() => repository.getMine(page: 1, limit: 20, status: null))
        .called(2);
  });

  test('refetches when an event leaves the active filter', () async {
    stubPage(
      1,
      () async => _page(1, [_incident(status: IncidentStatus.pending)], 1),
      status: IncidentStatus.pending,
    );
    listenTo(IncidentStatus.pending);
    await loaded(IncidentStatus.pending);

    stubPage(
      1,
      () async => _page(1, const [], 0),
      status: IncidentStatus.pending,
    );
    realtime.emitEvent('/topic/citizen.3', _event(_json(status: 'assigned')));
    await pumpEventQueue();
    await pumpEventQueue();

    final state = await loaded(IncidentStatus.pending);
    expect(state.items, isEmpty);
  });

  test('refetches on a malformed event and stays subscribed', () async {
    stubPage(1, () async => _page(1, [_incident(id: 1)], 1));
    listenTo(null);
    await loaded();

    realtime.emitEvent('/topic/citizen.3', _event({'id': 1}));
    await pumpEventQueue();
    await pumpEventQueue();

    verify(() => repository.getMine(page: 1, limit: 20, status: null))
        .called(2);
    expect(realtime.activeSubscriptions, 1);
  });

  test('refetches when the reconnect signal fires', () async {
    stubPage(1, () async => _page(1, [_incident(id: 1)], 1));
    listenTo(null);
    await loaded();

    stubPage(1, () async => _page(1, [_incident(id: 2)], 1));
    container.read(realtimeReconnectSignalProvider.notifier).notify();
    await pumpEventQueue();
    await pumpEventQueue();

    final state = await loaded();
    expect(state.items.map((incident) => incident.id), [2]);
    verify(() => repository.getMine(page: 1, limit: 20, status: null))
        .called(2);
  });

  test('resets when the signed-in user changes', () async {
    stubPage(1, () async => _page(1, [_incident(id: 1)], 1));
    listenTo(null);
    await loaded();

    container.read(_userId.notifier).state = 8;
    await pumpEventQueue();
    await pumpEventQueue();

    expect(realtime.subscribedDestinations, [
      '/topic/citizen.3',
      '/topic/citizen.8',
    ]);
    expect(realtime.activeSubscriptions, 1);
    verify(() => repository.getMine(page: 1, limit: 20, status: null))
        .called(2);
  });

  test('does not publish an old-user refresh after account switch', () async {
    stubPage(1, () async => _page(1, [_incident(id: 1)], 1));
    listenTo(null);
    await loaded();

    final oldRefresh = Completer<IncidentPage>();
    stubPage(1, () => oldRefresh.future);
    final refresh = notifier().refresh();
    await pumpEventQueue();

    container.read(_userId.notifier).state = 8;
    stubPage(1, () async => _page(1, [_incident(id: 8)], 1));
    await pumpEventQueue();
    await pumpEventQueue();
    expect((await loaded()).items.single.id, 8);

    oldRefresh.complete(_page(1, [_incident(id: 99)], 1));
    await refresh;
    await pumpEventQueue();

    expect((await loaded()).items.single.id, 8);
  });

  test(
    'does not append an old-user loadMore result after account switch',
    () async {
      stubPage(1, () async => _page(1, [_incident(id: 1)], 2));
      final oldLoadMore = Completer<IncidentPage>();
      stubPage(2, () => oldLoadMore.future);
      listenTo(null);
      await loaded();

      final loadMore = notifier().loadMore();
      await pumpEventQueue();

      container.read(_userId.notifier).state = 8;
      stubPage(1, () async => _page(1, [_incident(id: 8)], 1));
      await pumpEventQueue();
      await pumpEventQueue();
      expect((await loaded()).items.single.id, 8);

      oldLoadMore.complete(_page(2, [_incident(id: 99)], 2));
      await loadMore;
      await pumpEventQueue();

      expect((await loaded()).items.map((incident) => incident.id), [8]);
    },
  );

  test(
    'refetches when a malformed event arrives during initial load',
    () async {
      final initial = Completer<IncidentPage>();
      var requests = 0;
      when(() => repository.getMine(page: 1, limit: 20, status: null))
          .thenAnswer((_) {
            requests++;
            if (requests == 1) return initial.future;
            return Future.value(_page(1, [_incident(id: 7)], 1));
          });
      listenTo(null);
      await pumpEventQueue();

      realtime.emitEvent('/topic/citizen.3', _event({'id': 7}));
      initial.complete(_page(1, [_incident(id: 1)], 1));
      await pumpEventQueue();
      await pumpEventQueue();

      expect(requests, 2);
      expect((await loaded()).items.single.id, 7);
    },
  );

  test('cancels the subscription when disposed', () async {
    stubPage(1, () async => _page(1, [_incident(id: 1)], 1));
    final subscription = container.listen(myIncidentsProvider(null), (_, _) {});
    await pumpEventQueue();
    expect(realtime.activeSubscriptions, 1);

    subscription.close();
    await pumpEventQueue();
    expect(realtime.activeSubscriptions, 0);
  });
}
