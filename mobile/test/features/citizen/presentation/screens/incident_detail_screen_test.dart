import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/map/map_tile_provider.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_event.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/data_sources/incident_realtime_data_source.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/incident_providers.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_assignment_summary.dart';
import 'package:smart_dispatch_mobile/core/domain/incident_status.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/repositories/incident_repository.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/routes/citizen_routes.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

import '../../../../core/realtime/fake_realtime_client.dart';
import '../../../../helpers/fake_tile_provider.dart';

class MockIncidentRepository extends Mock implements IncidentRepository {}

final _point = GeoPoint(latitude: 24.713552, longitude: 46.675297);
final _createdAt = DateTime.utc(2026, 12, 21, 10, 15, 30);

Incident _incident({
  IncidentStatus status = IncidentStatus.pending,
  IncidentAssignmentSummary? assignment,
  DateTime? assignedAt,
  DateTime? arrivedAt,
  DateTime? resolvedAt,
}) => Incident(
  id: 12,
  location: _point,
  severity: Severity(4),
  description: 'Car crash at the intersection',
  status: status,
  createdAt: _createdAt,
  assignedAt: assignedAt,
  arrivedAt: arrivedAt,
  resolvedAt: resolvedAt,
  assignment: assignment,
);

void main() {
  setUpAll(() => initializeDateFormatting());

  late MockIncidentRepository incidents;
  late FakeRealtimeClient realtime;

  setUp(() {
    incidents = MockIncidentRepository();
    realtime = FakeRealtimeClient();
    when(() => incidents.watchStatusUpdates(any())).thenAnswer((invocation) {
      final incidentId = invocation.positionalArguments.single as int;
      return IncidentRealtimeDataSource(realtime)
          .statusUpdates('/topic/incident.$incidentId');
    });
  });

  tearDown(() => realtime.dispose());

  Future<void> pumpScreen(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          incidentRepositoryProvider.overrideWithValue(incidents),
          incidentRealtimeDataSourceProvider.overrideWithValue(
            IncidentRealtimeDataSource(realtime),
          ),
          mapTileProviderProvider.overrideWithValue(FakeTileProvider()),
          currentUserIdProvider.overrideWith((ref) => 3),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          locale: locale,
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          routerConfig: GoRouter(
            initialLocation: '/citizen/incidents/12',
            routes: [$citizenHomeRoute],
          ),
        ),
      ),
    );
  }

  testWidgets('shows skeleton, then status, severity and description', (
    tester,
  ) async {
    final pending = Completer<Incident>();
    when(() => incidents.getById(12)).thenAnswer((_) => pending.future);

    await pumpScreen(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key('incident-detail-loading')), findsOneWidget);

    pending.complete(_incident());
    await tester.pumpAndSettle();

    expect(find.text('Car crash at the intersection'), findsOneWidget);
    expect(find.text('Severe'), findsOneWidget);
    expect(find.text('Waiting for a unit'), findsOneWidget);
    expect(
      find.text('All units are busy. Yours is in the queue.'),
      findsOneWidget,
    );
    expect(find.text('Reported'), findsOneWidget);
    expect(find.text('--:--'), findsWidgets);
    expect(find.byKey(const Key('incident-location-map')), findsNothing);
    expect(find.byKey(const Key('incident-location-pin')), findsNothing);
    expect(find.byKey(const Key('incident-detail-assignment')), findsNothing);
    verify(() => incidents.getById(12)).called(1);
  });

  testWidgets('shows the arrived headline, without an assigned unit', (
    tester,
  ) async {
    final incident = _incident(
      status: IncidentStatus.arrived,
      assignedAt: _createdAt.add(const Duration(minutes: 1)),
      arrivedAt: _createdAt.add(const Duration(minutes: 10)),
      assignment: IncidentAssignmentSummary(
        assignmentId: 7,
        operatorId: 4,
        operatorName: 'Sara',
        status: IncidentStatus.arrived,
        assignedAt: _createdAt.add(const Duration(minutes: 1)),
        arrivedAt: _createdAt.add(const Duration(minutes: 10)),
      ),
    );
    when(() => incidents.getById(12)).thenAnswer((_) async => incident);

    await pumpScreen(tester);
    await tester.pumpAndSettle();

    expect(find.text('Your unit has arrived'), findsOneWidget);
    expect(find.text('Assigned unit'), findsNothing);
    expect(
      find.byKey(const Key('incident-detail-operator-name')),
      findsNothing,
    );
    expect(find.text('Sara'), findsNothing);
    expect(
      find.byKey(const Key('incident-detail-assignment-status')),
      findsNothing,
    );
    expect(find.text('Assigned'), findsWidgets);
    expect(find.text('--:--'), findsOneWidget);
  });

  testWidgets('shows a not-found error and retries', (tester) async {
    var attempts = 0;
    when(() => incidents.getById(12)).thenAnswer((_) async {
      attempts++;
      if (attempts == 1) throw const NotFoundFailure();
      return _incident();
    });

    await pumpScreen(tester);
    await tester.pumpAndSettle();

    expect(
      find.text('We could not find what you were looking for.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('incident-detail-card')), findsOneWidget);
    expect(attempts, 2);
  });

  testWidgets('a live event updates the status without losing scroll', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    when(() => incidents.getById(12)).thenAnswer((_) async => _incident());
    await pumpScreen(tester);
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const Key('incident-detail-list')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    final before = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .pixels;
    expect(before, greaterThan(0));

    realtime.emitEvent(
      '/topic/incident.12',
      RealtimeEvent(
        name: 'incident:status_updated',
        timestamp: DateTime.now(),
        data: {
          'id': 12,
          'lat': 24.713552,
          'lng': 46.675297,
          'severity': 4,
          'description': 'Car crash at the intersection',
          'status': 'resolved',
          'createdAt': _createdAt.toIso8601String(),
          'assignment': null,
        },
      ),
    );
    await tester.pumpAndSettle();

    final after = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .pixels;
    // The resolved subtitle is shorter than the waiting one, so the
    // extent (and the clamped offset) shrinks; what matters is that
    // the scroll position is not reset to the top.
    expect(after, greaterThan(0));
    expect(after, closeTo(before, 60));
    // Headline adoption: the status card now reads Resolved, while the
    // response line keeps its own Resolved stage label.
    expect(
      tester
          .widget<Text>(find.byKey(const Key('incident-detail-headline')))
          .data,
      'Resolved',
    );
  });

  testWidgets('renders Arabic in RTL with large text', (tester) async {
    when(() => incidents.getById(12)).thenAnswer((_) async => _incident());

    await pumpScreen(tester, locale: const Locale('ar'), textScale: 2);
    await tester.pumpAndSettle();

    expect(
      Directionality.of(
        tester.element(find.byKey(const Key('incident-detail-screen'))),
      ),
      TextDirection.rtl,
    );
    expect(find.text('البلاغ رقم 0012'), findsOneWidget);
    expect(find.byKey(const Key('incident-detail-card')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
