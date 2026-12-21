import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/incident_providers.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_page.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/repositories/incident_repository.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/report_incident_controller.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/report_submit_state.dart';

class MockIncidentRepository extends Mock implements IncidentRepository {}

final _location = GeoPoint(latitude: 24.713552, longitude: 46.675297);

Incident _incident({
  int id = 12,
  GeoPoint? location,
  Severity? severity,
  String description = 'Car crash',
  IncidentStatus status = IncidentStatus.pending,
  DateTime? createdAt,
}) => Incident(
  id: id,
  location: location ?? _location,
  severity: severity ?? Severity(4),
  description: description,
  status: status,
  createdAt: createdAt ?? DateTime.now().toUtc(),
);

IncidentPage _page(List<Incident> items) =>
    IncidentPage(items: items, page: 1, limit: 5, total: items.length);

void main() {
  setUpAll(() {
    registerFallbackValue(_location);
    registerFallbackValue(Severity(1));
  });

  late MockIncidentRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = MockIncidentRepository();
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [incidentRepositoryProvider.overrideWithValue(repository)],
    );
    final subscription = container.listen(
      reportIncidentControllerProvider,
      (_, _) {},
    );
    addTearDown(subscription.close);
  });

  ReportSubmitState state() => container.read(reportIncidentControllerProvider);
  ReportIncidentController notifier() =>
      container.read(reportIncidentControllerProvider.notifier);

  void stubReport(Future<Incident> Function() answer) {
    when(
      () => repository.report(
        location: any(named: 'location'),
        severity: any(named: 'severity'),
        description: any(named: 'description'),
      ),
    ).thenAnswer((_) => answer());
  }

  void stubGetMine(Future<IncidentPage> Function() answer) {
    when(() => repository.getMine(page: 1, limit: 5))
        .thenAnswer((_) => answer());
  }

  Future<void> submit({String description = 'Car crash'}) => notifier().submit(
    location: _location,
    severity: Severity(4),
    description: description,
  );

  test('starts idle', () {
    expect(state(), isA<ReportSubmitIdle>());
  });

  test('submits the trimmed draft and stores the returned incident', () async {
    final incident = _incident();
    when(
      () => repository.report(
        location: _location,
        severity: Severity(4),
        description: 'Car crash',
      ),
    ).thenAnswer((_) async => incident);

    await submit(description: '  Car crash  ');

    final current = state();
    expect(current, isA<ReportSubmitted>());
    expect((current as ReportSubmitted).incident, incident);
    verify(
      () => repository.report(
        location: _location,
        severity: Severity(4),
        description: 'Car crash',
      ),
    ).called(1);
  });

  test('rejects a blank description without calling the API', () async {
    await submit(description: '   ');

    final current = state();
    expect(current, isA<ReportSubmitFailed>());
    expect((current as ReportSubmitFailed).failure, isA<ValidationFailure>());
    verifyNever(
      () => repository.report(
        location: any(named: 'location'),
        severity: any(named: 'severity'),
        description: any(named: 'description'),
      ),
    );
  });

  test(
    'ignores duplicate submits while the first request is in flight',
    () async {
      final response = Completer<Incident>();
      stubReport(() => response.future);

      final first = submit();
      expect(state(), isA<ReportSubmitSending>());
      final second = submit();
      expect(state(), isA<ReportSubmitSending>());

      final incident = _incident();
      response.complete(incident);
      await Future.wait([first, second]);

      final current = state();
      expect(current, isA<ReportSubmitted>());
      expect((current as ReportSubmitted).incident, incident);
      verify(
        () => repository.report(
          location: any(named: 'location'),
          severity: any(named: 'severity'),
          description: any(named: 'description'),
        ),
      ).called(1);
    },
  );

  test('exposes a failure and allows retrying the same draft', () async {
    stubReport(() async => throw const ConflictFailure());

    await submit();

    final failed = state();
    expect(failed, isA<ReportSubmitFailed>());
    expect((failed as ReportSubmitFailed).failure, isA<ConflictFailure>());

    final incident = _incident(status: IncidentStatus.assigned);
    stubReport(() async => incident);
    await submit();

    final current = state();
    expect(current, isA<ReportSubmitted>());
    expect((current as ReportSubmitted).incident, incident);
    verify(
      () => repository.report(
        location: any(named: 'location'),
        severity: any(named: 'severity'),
        description: any(named: 'description'),
      ),
    ).called(2);
  });

  test('wraps unexpected errors as an unexpected failure', () async {
    stubReport(() async => throw StateError('broken'));

    await submit();

    final current = state();
    expect(current, isA<ReportSubmitFailed>());
    expect((current as ReportSubmitFailed).failure, isA<UnexpectedFailure>());
  });

  group('timeout verification', () {
    test(
      'checks the caller incidents and marks a match as submitted',
      () async {
        final now = DateTime.now().toUtc();
        final page = Completer<IncidentPage>();
        stubReport(() async => throw const TimeoutFailure());
        stubGetMine(() => page.future);

        final future = submit();
        await pumpEventQueue();

        expect(state(), isA<ReportSubmitVerifying>());
        verify(() => repository.getMine(page: 1, limit: 5)).called(1);

        final incident = _incident(
          id: 42,
          createdAt: now.subtract(const Duration(minutes: 4)),
          location: GeoPoint(
            latitude: _location.latitude + 0.00005,
            longitude: _location.longitude,
          ),
        );
        page.complete(_page([incident]));
        await future;

        final current = state();
        expect(current, isA<ReportSubmitted>());
        expect((current as ReportSubmitted).incident.id, 42);
        verify(
          () => repository.report(
            location: any(named: 'location'),
            severity: any(named: 'severity'),
            description: any(named: 'description'),
          ),
        ).called(1);
      },
    );

    test('allows resubmitting when the check finds no match', () async {
      final cases = <Incident>[
        _incident(description: 'Different description'),
        _incident(severity: Severity(2)),
        _incident(
          location: GeoPoint(
            latitude: _location.latitude + 0.0002,
            longitude: _location.longitude,
          ),
        ),
        _incident(
          createdAt: DateTime.now().toUtc().subtract(
            const Duration(minutes: 10),
          ),
        ),
      ];

      for (final nonMatch in cases) {
        stubReport(() async => throw const TimeoutFailure());
        stubGetMine(() async => _page([nonMatch]));

        await submit();

        expect(state(), isA<ReportSubmitNotReceived>());
      }

      final sent = _incident(id: 77);
      stubReport(() async => sent);
      await submit();

      final current = state();
      expect(current, isA<ReportSubmitted>());
      expect((current as ReportSubmitted).incident, sent);
      verify(
        () => repository.report(
          location: any(named: 'location'),
          severity: any(named: 'severity'),
          description: any(named: 'description'),
        ),
      ).called(cases.length + 1);
    });

    test(
      'blocks resubmission when verification fails and recovers on checkAgain',
      () async {
        stubReport(() async => throw const TimeoutFailure());
        stubGetMine(() async => throw const ServerFailure(statusCode: 500));

        await submit();

        final unverified = state();
        expect(unverified, isA<ReportSubmitUnverified>());
        expect(
          (unverified as ReportSubmitUnverified).failure,
          isA<ServerFailure>(),
        );

        // Resubmission stays blocked while delivery is unknown.
        await submit();
        verify(
          () => repository.report(
            location: any(named: 'location'),
            severity: any(named: 'severity'),
            description: any(named: 'description'),
          ),
        ).called(1);

        final incident = _incident(id: 43);
        stubGetMine(() async => _page([incident]));
        await notifier().checkAgain();

        final current = state();
        expect(current, isA<ReportSubmitted>());
        expect((current as ReportSubmitted).incident, incident);
        verify(() => repository.getMine(page: 1, limit: 5)).called(2);
      },
    );

    test(
      'checkAgain turns an unverified report into not received when absent',
      () async {
        stubReport(() async => throw const TimeoutFailure());
        stubGetMine(() async => throw const TimeoutFailure());

        await submit();
        expect(state(), isA<ReportSubmitUnverified>());

        stubGetMine(() async => _page([_incident(description: 'Other')]));
        await notifier().checkAgain();
        expect(state(), isA<ReportSubmitNotReceived>());

        final sent = _incident(id: 78);
        stubReport(() async => sent);
        await submit();
        expect((state() as ReportSubmitted).incident, sent);
      },
    );

    test(
      'checkAgain keeps the draft blocked when the check fails again',
      () async {
        stubReport(() async => throw const TimeoutFailure());
        stubGetMine(() async => throw const NoConnectionFailure());

        await submit();
        expect(state(), isA<ReportSubmitUnverified>());

        stubGetMine(() async => throw StateError('broken'));
        await notifier().checkAgain();

        final current = state();
        expect(current, isA<ReportSubmitUnverified>());
        expect(
          (current as ReportSubmitUnverified).failure,
          isA<UnexpectedFailure>(),
        );
      },
    );

    test(
      'does nothing when checkAgain is called outside an unverified state',
      () async {
        await notifier().checkAgain();
        expect(state(), isA<ReportSubmitIdle>());

        final sent = _incident();
        stubReport(() async => sent);
        await submit();
        await notifier().checkAgain();

        expect(state(), isA<ReportSubmitted>());
        verifyNever(() => repository.getMine(page: 1, limit: 5));
      },
    );

    test('does not verify ordinary non-timeout failures', () async {
      stubReport(() async => throw const ValidationFailure());

      await submit();

      expect(state(), isA<ReportSubmitFailed>());
      verifyNever(() => repository.getMine(page: 1, limit: 5));
    });
  });

  test('disposing the container during submit does not throw', () async {
    final repository = MockIncidentRepository();
    final pending = Completer<Incident>();
    when(
      () => repository.report(
        location: any(named: 'location'),
        severity: any(named: 'severity'),
        description: any(named: 'description'),
      ),
    ).thenAnswer((_) => pending.future);

    final local = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [incidentRepositoryProvider.overrideWithValue(repository)],
    );
    final subscription = local.listen(
      reportIncidentControllerProvider,
      (_, _) {},
    );
    final future = local
        .read(reportIncidentControllerProvider.notifier)
        .submit(
          location: _location,
          severity: Severity(4),
          description: 'Car crash',
        );

    subscription.close();
    local.dispose();
    pending.complete(_incident());
    await future;
    await pumpEventQueue();
  });

  test('disposing the container during verification does not throw', () async {
    final repository = MockIncidentRepository();
    when(
      () => repository.report(
        location: any(named: 'location'),
        severity: any(named: 'severity'),
        description: any(named: 'description'),
      ),
    ).thenAnswer((_) async => throw const TimeoutFailure());
    final pending = Completer<IncidentPage>();
    when(() => repository.getMine(page: 1, limit: 5))
        .thenAnswer((_) => pending.future);

    final local = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [incidentRepositoryProvider.overrideWithValue(repository)],
    );
    final subscription = local.listen(
      reportIncidentControllerProvider,
      (_, _) {},
    );
    final future = local
        .read(reportIncidentControllerProvider.notifier)
        .submit(
          location: _location,
          severity: Severity(4),
          description: 'Car crash',
        );
    await pumpEventQueue();
    expect(
      local.read(reportIncidentControllerProvider),
      isA<ReportSubmitVerifying>(),
    );

    subscription.close();
    local.dispose();
    pending.complete(_page([_incident()]));
    await future;
    await pumpEventQueue();
  });
}
