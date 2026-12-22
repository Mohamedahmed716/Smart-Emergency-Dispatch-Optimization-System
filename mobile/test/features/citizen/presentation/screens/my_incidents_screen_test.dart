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
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_repository.dart';
import 'package:smart_dispatch_mobile/core/map/map_tile_provider.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_event.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/data_sources/incident_realtime_data_source.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/incident_providers.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_page.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/repositories/incident_repository.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/routes/citizen_routes.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

import '../../../../core/realtime/fake_realtime_client.dart';
import '../../../../helpers/fake_tile_provider.dart';

class MockIncidentRepository extends Mock implements IncidentRepository {}

class MockLocationRepository extends Mock implements LocationRepository {}

final _point = GeoPoint(latitude: 24.713552, longitude: 46.675297);

Incident _incident({
  int id = 12,
  IncidentStatus status = IncidentStatus.pending,
  int minutesAgo = 5,
}) => Incident(
  id: id,
  location: _point,
  severity: Severity(4),
  description: 'Incident $id',
  status: status,
  createdAt: DateTime.now().subtract(Duration(minutes: minutesAgo)),
);

IncidentPage _page(int page, List<Incident> items, int total) =>
    IncidentPage(items: items, page: page, limit: 20, total: total);

void main() {
  setUpAll(() => initializeDateFormatting());

  late MockIncidentRepository incidents;
  late MockLocationRepository location;
  late FakeRealtimeClient realtime;

  setUp(() {
    incidents = MockIncidentRepository();
    location = MockLocationRepository();
    realtime = FakeRealtimeClient();
    when(() => incidents.watchMyStatusUpdates(any())).thenAnswer((invocation) {
      final userId = invocation.positionalArguments.single as int;
      return IncidentRealtimeDataSource(realtime)
          .statusUpdates('/topic/citizen.$userId');
    });
    when(() => incidents.watchStatusUpdates(any())).thenAnswer((invocation) {
      final incidentId = invocation.positionalArguments.single as int;
      return IncidentRealtimeDataSource(realtime)
          .statusUpdates('/topic/incident.$incidentId');
    });
    when(() => location.checkAvailability()).thenAnswer(
      (_) async => const LocationAvailability(
        serviceEnabled: true,
        permission: LocationPermissionState.denied,
      ),
    );
    when(() => location.requestPermission())
        .thenAnswer((_) async => LocationPermissionState.granted);
    when(() => location.getCurrentLocation())
        .thenAnswer((_) async => throw const LocationTimeoutFailure());
  });

  tearDown(() => realtime.dispose());

  void stubMine(Future<IncidentPage> Function() answer) {
    when(
      () => incidents.getMine(
        page: any(named: 'page'),
        limit: any(named: 'limit'),
        status: any(named: 'status'),
      ),
    ).thenAnswer((_) => answer());
  }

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
          locationRepositoryProvider.overrideWithValue(location),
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
            initialLocation: '/citizen',
            routes: [$citizenHomeRoute],
          ),
        ),
      ),
    );
  }

  testWidgets('shows a skeleton while the first page loads', (tester) async {
    final pending = Completer<IncidentPage>();
    stubMine(() => pending.future);

    await pumpScreen(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key('my-incidents-loading')), findsOneWidget);
    expect(find.byKey(const Key('loading-skeleton')), findsOneWidget);
  });

  testWidgets('shows an error and retries successfully', (tester) async {
    var attempts = 0;
    stubMine(() async {
      attempts++;
      if (attempts == 1) throw const ServerFailure(statusCode: 500);
      return _page(1, [_incident()], 1);
    });

    await pumpScreen(tester);
    await tester.pumpAndSettle();

    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.byKey(const Key('incident-tile-12')), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('incident-tile-12')), findsOneWidget);
    expect(attempts, 2);
  });

  testWidgets('empty state offers reporting an incident', (tester) async {
    stubMine(() async => _page(1, const [], 0));

    await pumpScreen(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('citizen-home-empty')), findsOneWidget);
    expect(find.text('No incidents to show yet.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('citizen-report-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-incident-screen')), findsOneWidget);
  });

  testWidgets('pull to refresh works with an empty list', (tester) async {
    var attempts = 0;
    stubMine(() async {
      attempts++;
      return _page(1, const [], 0);
    });

    await pumpScreen(tester);
    await tester.pumpAndSettle();
    expect(attempts, 1);

    await tester.drag(
      find.byKey(const Key('my-incidents-empty-list')),
      const Offset(0, 350),
    );
    await tester.pumpAndSettle();

    expect(attempts, greaterThanOrEqualTo(2));
  });

  testWidgets('shows tiles and opens the detail on tap', (tester) async {
    stubMine(() async => _page(1, [_incident()], 1));
    when(() => incidents.getById(12)).thenAnswer((_) async => _incident());

    await pumpScreen(tester);
    await tester.pumpAndSettle();

    expect(find.text('Incident 12'), findsOneWidget);
    expect(find.text('Severe'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('incident-tile-12')),
        matching: find.text('Pending'),
      ),
      findsOneWidget,
    );
    expect(find.text('5 minutes ago'), findsOneWidget);

    await tester.tap(find.byKey(const Key('incident-tile-12')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('incident-detail-screen')), findsOneWidget);
    verify(() => incidents.getById(12)).called(1);
  });

  testWidgets('filtering shows a filtered empty state with clear', (
    tester,
  ) async {
    when(() => incidents.getMine(page: 1, limit: 20, status: null))
        .thenAnswer((_) async => _page(1, [_incident()], 1));
    when(
      () =>
          incidents.getMine(page: 1, limit: 20, status: IncidentStatus.pending),
    ).thenAnswer((_) async => _page(1, const [], 0));

    await pumpScreen(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('incident-tile-12')), findsOneWidget);

    await tester.tap(find.byKey(const Key('my-incidents-filter-pending')));
    await tester.pumpAndSettle();

    expect(find.text('No incidents with this status yet.'), findsOneWidget);
    expect(find.byKey(const Key('incident-tile-12')), findsNothing);

    await tester.tap(find.byKey(const Key('my-incidents-clear-filter')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('incident-tile-12')), findsOneWidget);
  });

  testWidgets('load more appends, and its failure offers a retry', (
    tester,
  ) async {
    when(() => incidents.getMine(page: 1, limit: 20, status: null))
        .thenAnswer((_) async => _page(1, [_incident(id: 1)], 3));
    var attempts = 0;
    when(() => incidents.getMine(page: 2, limit: 20, status: null))
        .thenAnswer((_) async {
          attempts++;
          if (attempts == 1) throw const ServerFailure(statusCode: 500);
          return _page(2, [_incident(id: 2), _incident(id: 3)], 3);
        });

    await pumpScreen(tester);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('my-incidents-load-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('my-incidents-load-more')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('incident-tile-1')), findsOneWidget);
    expect(
      find.byKey(const Key('my-incidents-load-more-retry')),
      findsOneWidget,
    );

    await tester.ensureVisible(
      find.byKey(const Key('my-incidents-load-more-retry')),
    );
    await tester.tap(find.byKey(const Key('my-incidents-load-more-retry')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('incident-tile-2')), findsOneWidget);
    expect(find.byKey(const Key('incident-tile-3')), findsOneWidget);
    expect(attempts, 2);
  });

  testWidgets('pull to refresh refetches page 1', (tester) async {
    var attempts = 0;
    stubMine(() async {
      attempts++;
      return _page(1, [_incident(id: attempts)], attempts);
    });

    await pumpScreen(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('incident-tile-1')), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('my-incidents-list')),
      const Offset(0, 350),
    );
    await tester.pumpAndSettle();

    expect(attempts, greaterThanOrEqualTo(2));
    expect(find.byKey(const Key('incident-tile-2')), findsOneWidget);
  });

  testWidgets('renders Arabic in RTL with large text', (tester) async {
    stubMine(() async => _page(1, [_incident(minutesAgo: 2)], 1));

    await pumpScreen(tester, locale: const Locale('ar'), textScale: 2);
    await tester.pumpAndSettle();

    expect(
      Directionality.of(
        tester.element(find.byKey(const Key('citizen-home-screen'))),
      ),
      TextDirection.rtl,
    );
    expect(find.text('بلاغاتي'), findsOneWidget);
    expect(find.byKey(const Key('incident-tile-12')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a live event updates the tile status', (tester) async {
    stubMine(() async => _page(1, [_incident()], 1));

    await pumpScreen(tester);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('incident-tile-12')),
        matching: find.text('Pending'),
      ),
      findsOneWidget,
    );

    realtime.emitEvent(
      '/topic/citizen.3',
      RealtimeEvent(
        name: 'incident:status_updated',
        timestamp: DateTime.now(),
        data: {
          'id': 12,
          'lat': 24.713552,
          'lng': 46.675297,
          'severity': 4,
          'description': 'Incident 12',
          'status': 'assigned',
          'createdAt': DateTime.now()
              .subtract(const Duration(minutes: 5))
              .toUtc()
              .toIso8601String(),
          'assignment': null,
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('incident-tile-12')),
        matching: find.text('Assigned'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('incident-tile-12')),
        matching: find.text('Pending'),
      ),
      findsNothing,
    );
  });
}
