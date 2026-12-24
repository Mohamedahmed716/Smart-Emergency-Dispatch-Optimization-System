import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/core/map/map_tile_provider.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_client_provider.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';
import 'package:smart_dispatch_mobile/features/auth/data/auth_providers.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/assignment_realtime_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/operator_providers.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_status.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/route_plan.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/routes/operator_routes.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

import '../../../../helpers/fake_tile_provider.dart';
import '../../operator_test_harness.dart';

void main() {
  setUpAll(() => initializeDateFormatting());
  late OperatorTestHarness harness;
  late StreamController<LocationFix> fixes;

  final operatorPoint = GeoPoint(latitude: 24.713552, longitude: 46.675297);
  final midPoint = GeoPoint(latitude: 24.718552, longitude: 46.675297);

  LocationFix fixAt(GeoPoint point) =>
      LocationFix(point: point, accuracyInMeters: 10);

  setUpAll(() {
    registerFallbackValue(GeoPoint(latitude: 0, longitude: 0));
  });

  setUp(() {
    harness = createOperatorHarness();
    harness.stubLocationGranted();
    fixes = StreamController<LocationFix>.broadcast();
    final realtimeSource = AssignmentRealtimeDataSource(harness.realtime);
    when(() => harness.locations.watchPosition())
        .thenAnswer((_) => fixes.stream);
    when(() => harness.operators.sendLocation(any())).thenAnswer((_) async {});
    when(() => harness.assignments.watchAssignmentCreated(any()))
        .thenAnswer((invocation) {
          final userId = invocation.positionalArguments.single as int;
          return realtimeSource.assignmentsCreated('/topic/operator.$userId');
        });
    when(
      () => harness.routing.getRoute(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer(
      (_) async => RoutePlan(
        points: [operatorPoint, midPoint, testIncidentPoint],
        distanceMeters: 2000,
        durationSeconds: 600,
        isFallback: false,
      ),
    );
  });

  tearDown(() async {
    await fixes.close();
    harness.dispose();
    await harness.realtime.dispose();
  });

  Future<void> pumpMission(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          authRepositoryProvider.overrideWithValue(harness.auth),
          tokenStoreProvider.overrideWithValue(harness.tokenStore),
          operatorRepositoryProvider.overrideWithValue(harness.operators),
          assignmentRepositoryProvider.overrideWithValue(harness.assignments),
          routingRepositoryProvider.overrideWithValue(harness.routing),
          locationRepositoryProvider.overrideWithValue(harness.locations),
          wakelockDataSourceProvider.overrideWithValue(harness.wakelock),
          realtimeClientProvider.overrideWithValue(harness.realtime),
          mapTileProviderProvider.overrideWithValue(FakeTileProvider()),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          locale: locale,
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: GoRouter(
            initialLocation: '/operator/mission',
            routes: [$operatorHomeRoute],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('shows a loading skeleton while the assignment loads', (
    tester,
  ) async {
    final completer = Completer<Assignment?>();
    when(() => harness.assignments.getActive())
        .thenAnswer((_) => completer.future);

    await pumpMission(tester);

    expect(find.byKey(const Key('mission-loading')), findsOneWidget);
    completer.complete(testAssignment());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('shows an error with retry that reloads the mission', (
    tester,
  ) async {
    var calls = 0;
    when(() => harness.assignments.getActive()).thenAnswer((_) async {
      calls++;
      if (calls == 1) throw const NoConnectionFailure();
      return testAssignment();
    });

    await pumpMission(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('No internet connection available.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('mission-bottom-sheet')), findsOneWidget);
  });

  testWidgets('shows map markers, route and bottom sheet data', (tester) async {
    when(() => harness.assignments.getActive())
        .thenAnswer((_) async => testAssignment());

    await pumpMission(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('mission-waiting-location')), findsOneWidget);
    // Before any fix the camera centres on the incident, so its
    // marker is in view (flutter_map culls offscreen markers).
    expect(find.byKey(const Key('mission-incident-marker')), findsOneWidget);

    fixes.add(fixAt(operatorPoint));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('mission-map')), findsOneWidget);
    expect(find.byKey(const Key('mission-operator-marker')), findsOneWidget);
    expect(find.text('Car crash at the intersection'), findsWidgets);
    expect(find.byKey(const Key('mission-distance')), findsOneWidget);
    expect(find.byKey(const Key('mission-eta')), findsNothing);
    expect(find.byKey(const Key('mission-fallback-note')), findsNothing);
    expect(find.byKey(const Key('mission-arrive-action')), findsOneWidget);
    expect(find.text('Slide to confirm arrival'), findsOneWidget);
  });

  testWidgets('fallback route shows its note and no ETA', (tester) async {
    when(() => harness.assignments.getActive())
        .thenAnswer((_) async => testAssignment());
    when(
      () => harness.routing.getRoute(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer(
      (_) async => RoutePlan(
        points: [operatorPoint, testIncidentPoint],
        distanceMeters: operatorPoint.distanceTo(testIncidentPoint),
        durationSeconds: null,
        isFallback: true,
      ),
    );

    await pumpMission(tester);
    await tester.pump(const Duration(milliseconds: 50));
    fixes.add(fixAt(operatorPoint));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('mission-fallback-note')), findsOneWidget);
    expect(find.text('Showing a straight-line route.'), findsOneWidget);
    expect(find.byKey(const Key('mission-eta')), findsNothing);
    expect(find.byKey(const Key('mission-distance')), findsOneWidget);
  });

  testWidgets('idle assignment shows the empty state', (tester) async {
    when(() => harness.assignments.getActive()).thenAnswer((_) async => null);

    await pumpMission(tester);
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('mission-map')), findsNothing);
    expect(find.text('No assignments right now.'), findsOneWidget);
  });

  testWidgets('granting permission recovers publishing and the mission map', (
    tester,
  ) async {
    when(() => harness.operators.getMe()).thenAnswer(
      (_) async => testOperator(
        status: OperatorStatus.available,
        activeAssignmentId: 11,
      ),
    );
    when(() => harness.assignments.getActive())
        .thenAnswer((_) async => testAssignment());

    // Each watchPosition() call gets its own controller, mimicking
    // the real repository closing the shared stream on a blocked
    // failure: listeners on a closed controller never hear again.
    final controllers = <StreamController<LocationFix>>[];
    when(() => harness.locations.watchPosition()).thenAnswer((_) {
      final controller = StreamController<LocationFix>.broadcast();
      controllers.add(controller);
      return controller.stream;
    });
    addTearDown(() async {
      for (final controller in controllers) {
        if (!controller.isClosed) await controller.close();
      }
    });

    await pumpMission(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();

    // Blocked: error, then close, on every live stream (sender and
    // mission controller).
    for (final controller in controllers.where((c) => !c.isClosed)) {
      controller.addError(const LocationPermissionDeniedFailure());
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    for (final controller in controllers.where((c) => !c.isClosed)) {
      await controller.close();
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final allow = find.byKey(const Key('operator-location-allow'));
    expect(allow, findsOneWidget);
    await tester.tap(allow);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    // A new fix on every currently-open (fresh) stream.
    for (final controller in controllers.where((c) => !c.isClosed)) {
      controller.add(fixAt(operatorPoint));
    }
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    // Publishing recovered…
    final sends = verify(() => harness.operators.sendLocation(any())).callCount;
    expect(sends, greaterThan(0));
    // …and the mission map recovered with it.
    expect(find.byKey(const Key('mission-operator-marker')), findsOneWidget);
  });

  testWidgets('renders in Arabic RTL', (tester) async {
    when(() => harness.assignments.getActive())
        .thenAnswer((_) async => testAssignment());

    await pumpMission(tester, locale: const Locale('ar'));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('اسحب لتأكيد الوصول'), findsOneWidget);
    fixes.add(fixAt(operatorPoint));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // The distance unit is localized (كم), not a hardcoded "km".
    expect(find.textContaining('كم'), findsWidgets);
    final context = tester.element(find.byKey(const Key('mission-screen')));
    expect(Directionality.of(context), TextDirection.rtl);
  });

  testWidgets('slide marks arrived, then Mark resolved leaves the mission', (
    tester,
  ) async {
    var current = AssignmentStatus.assigned;
    when(() => harness.assignments.getActive()).thenAnswer((_) async {
      return current == AssignmentStatus.resolved
          ? null
          : testAssignment(status: current);
    });
    when(() => harness.assignments.arrive(11)).thenAnswer((_) async {
      current = AssignmentStatus.arrived;
      return testAssignment(status: current);
    });
    when(() => harness.assignments.resolve(11)).thenAnswer((_) async {
      current = AssignmentStatus.resolved;
      return testAssignment(status: current);
    });

    await pumpMission(tester);
    await tester.pump(const Duration(milliseconds: 50));
    fixes.add(fixAt(operatorPoint));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final slideTopLeft = tester.getTopLeft(
      find.byKey(const Key('mission-arrive-action')),
    );
    await tester.dragFrom(
      slideTopLeft + const Offset(10, 10),
      const Offset(720, 0),
    );
    await tester.pumpAndSettle();

    verify(() => harness.assignments.arrive(11)).called(1);
    expect(find.byKey(const Key('mission-resolve-action')), findsOneWidget);
    expect(find.text('Arrived'), findsOneWidget);

    await tester.tap(find.byKey(const Key('mission-resolve-action')));
    await tester.pumpAndSettle();

    verify(() => harness.assignments.resolve(11)).called(1);
    expect(find.byKey(const Key('mission-bottom-sheet')), findsNothing);
  });
}
