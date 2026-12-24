import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/incident_status.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/map/map_tile_provider.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_client_provider.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';
import 'package:smart_dispatch_mobile/features/auth/data/auth_providers.dart';
import 'package:smart_dispatch_mobile/features/operator/data/operator_providers.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_page.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_status.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/mission_incident.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/routes/operator_routes.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

import '../../../../helpers/fake_tile_provider.dart';
import '../../operator_test_harness.dart';

Assignment _resolved(int id, DateTime resolvedAt, String description) =>
    Assignment(
      id: id,
      incidentId: id + 100,
      operatorId: 7,
      operatorName: 'Sam Operator',
      status: AssignmentStatus.resolved,
      assignedAt: resolvedAt.subtract(const Duration(minutes: 10)),
      resolvedAt: resolvedAt,
      incident: MissionIncident(
        id: id + 100,
        location: GeoPoint(latitude: 24.7, longitude: 46.6),
        severity: Severity(4),
        description: description,
        status: IncidentStatus.resolved,
        createdAt: resolvedAt.subtract(const Duration(minutes: 12)),
      ),
    );

void main() {
  setUpAll(() => initializeDateFormatting());
  late OperatorTestHarness harness;

  setUp(() {
    harness = createOperatorHarness();
    harness.stubLocationGranted();
  });

  tearDown(() async {
    harness.dispose();
    await harness.realtime.dispose();
  });

  Future<void> pumpHistory(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(harness.auth),
          tokenStoreProvider.overrideWithValue(harness.tokenStore),
          operatorRepositoryProvider.overrideWithValue(harness.operators),
          assignmentRepositoryProvider.overrideWithValue(harness.assignments),
          routingRepositoryProvider.overrideWithValue(harness.routing),
          mapTileProviderProvider.overrideWithValue(FakeTileProvider()),
          locationRepositoryProvider.overrideWithValue(harness.locations),
          wakelockDataSourceProvider.overrideWithValue(harness.wakelock),
          realtimeClientProvider.overrideWithValue(harness.realtime),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: GoRouter(
            initialLocation: '/operator/history',
            routes: [$operatorHomeRoute],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('groups resolved missions by day', (tester) async {
    final now = DateTime.now();
    when(
      () => harness.assignments.getMine(
        page: 1,
        limit: 20,
        status: AssignmentStatus.resolved,
      ),
    ).thenAnswer(
      (_) async => AssignmentPage(
        items: [
          _resolved(1, now, 'Car crash at the intersection'),
          _resolved(
            2,
            now.subtract(const Duration(days: 1)),
            'Broken traffic light',
          ),
        ],
        page: 1,
        limit: 20,
        total: 2,
      ),
    );

    await pumpHistory(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('operator-history-screen')), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Car crash at the intersection'), findsOneWidget);
    expect(find.text('Broken traffic light'), findsOneWidget);
    expect(find.textContaining('Severe ·'), findsNWidgets(2));
    expect(find.text('Resolved'), findsNWidgets(2));
  });

  testWidgets('empty history shows the empty state', (tester) async {
    when(
      () => harness.assignments.getMine(
        page: 1,
        limit: 20,
        status: AssignmentStatus.resolved,
      ),
    ).thenAnswer(
      (_) async =>
          const AssignmentPage(items: [], page: 1, limit: 20, total: 0),
    );

    await pumpHistory(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('operator-history-empty')), findsOneWidget);
    expect(find.text('No missions yet'), findsOneWidget);
    expect(find.text('Missions you resolve will show here.'), findsOneWidget);
  });

  testWidgets('error view is fully on screen and retry refetches', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    when(
      () => harness.assignments.getMine(
        page: 1,
        limit: 20,
        status: AssignmentStatus.resolved,
      ),
    ).thenThrow(const NoConnectionFailure());

    await pumpHistory(tester);
    await tester.pumpAndSettle();

    // Regression: the error view used to render half outside the screen
    // inside the RefreshIndicator.
    final viewRect = tester.getRect(find.byType(ErrorView));
    expect(viewRect.top, greaterThanOrEqualTo(0));
    expect(viewRect.bottom, lessThanOrEqualTo(844));
    expect(viewRect.left, greaterThanOrEqualTo(0));
    expect(viewRect.right, lessThanOrEqualTo(390));
    expect(find.text('Retry'), findsOneWidget);

    // Retry refetches: with the repository now succeeding, the empty
    // state replaces the error.
    when(
      () => harness.assignments.getMine(
        page: 1,
        limit: 20,
        status: AssignmentStatus.resolved,
      ),
    ).thenAnswer(
      (_) async =>
          const AssignmentPage(items: [], page: 1, limit: 20, total: 0),
    );

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.byType(ErrorView), findsNothing);
    expect(find.text('No missions yet'), findsOneWidget);
  });
}
