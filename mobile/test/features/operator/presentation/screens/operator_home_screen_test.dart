import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/map/map_tile_provider.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_event.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_client_provider.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_status.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';
import 'package:smart_dispatch_mobile/features/auth/data/auth_providers.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/assignment_realtime_data_source.dart';
import 'package:smart_dispatch_mobile/features/operator/data/operator_providers.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/route_plan.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/routes/operator_routes.dart';

import '../../../../helpers/fake_tile_provider.dart';
import '../../operator_test_harness.dart';

void main() {
  late OperatorTestHarness harness;
  late StreamController<LocationFix> fixes;

  setUpAll(() {
    registerFallbackValue(GeoPoint(latitude: 0, longitude: 0));
    registerFallbackValue(OperatorStatus.available);
  });

  setUp(() {
    harness = createOperatorHarness();
    harness.stubLocationGranted();
    fixes = StreamController<LocationFix>.broadcast();
    when(() => harness.locations.watchPosition())
        .thenAnswer((_) => fixes.stream);
    when(() => harness.operators.sendLocation(any())).thenAnswer((_) async {});
    final realtimeSource = AssignmentRealtimeDataSource(harness.realtime);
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
        points: [
          GeoPoint(latitude: 24.713552, longitude: 46.675297),
          testIncidentPoint,
        ],
        distanceMeters: 1000,
        durationSeconds: null,
        isFallback: true,
      ),
    );
  });

  tearDown(() async {
    await fixes.close();
    harness.dispose();
    await harness.realtime.dispose();
  });

  Future<void> pumpHome(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
  }) async {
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
          locale: locale,
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: GoRouter(
            initialLocation: '/operator',
            routes: [$operatorHomeRoute],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('shows a loading skeleton while duty loads', (tester) async {
    final completer = Completer<Operator>();
    when(() => harness.operators.getMe()).thenAnswer((_) => completer.future);

    await pumpHome(tester);

    expect(find.byKey(const Key('operator-duty-loading')), findsOneWidget);
    completer.complete(testOperator());
    await tester.pump();
  });

  testWidgets('shows an error with retry that reloads duty', (tester) async {
    var calls = 0;
    when(() => harness.operators.getMe()).thenAnswer((_) async {
      calls++;
      if (calls == 1) throw const NoConnectionFailure();
      return testOperator();
    });

    await pumpHome(tester);
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('No internet connection available.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('operator-duty-card')), findsOneWidget);
    expect(find.text('Off duty'), findsOneWidget);
  });

  testWidgets('goes on duty from the button', (tester) async {
    when(() => harness.operators.getMe())
        .thenAnswer((_) async => testOperator());
    when(
      () => harness.operators.setStatus(OperatorStatus.available),
    ).thenAnswer((_) async => testOperator(status: OperatorStatus.available));

    await pumpHome(tester);
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Off duty'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    await tester.tap(find.byKey(const Key('operator-duty-action')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    verify(() => harness.operators.setStatus(OperatorStatus.available))
        .called(1);
    expect(find.text('Waiting for assignments'), findsOneWidget);
    expect(find.text('Available'), findsOneWidget);
    expect(find.text('Go off duty'), findsOneWidget);
  });

  testWidgets('disables go-off-duty and explains a 409 on a mission', (
    tester,
  ) async {
    var calls = 0;
    when(() => harness.operators.getMe()).thenAnswer((_) async {
      calls++;
      return calls == 1
          ? testOperator(status: OperatorStatus.available)
          : testOperator(
              status: OperatorStatus.onMission,
              activeAssignmentId: 11,
            );
    });
    when(() => harness.operators.setStatus(OperatorStatus.offDuty))
        .thenThrow(const ConflictFailure(serverCode: 'OPERATOR_BUSY'));

    await pumpHome(tester);
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.byKey(const Key('operator-duty-action')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('On a mission'), findsOneWidget);
    expect(
      find.text('You cannot change duty while you are on a mission.'),
      findsOneWidget,
    );
    final button = tester.widget<AppButton>(
      find.byKey(const Key('operator-duty-action')),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('location readiness reflects a denied permission', (
    tester,
  ) async {
    when(() => harness.operators.getMe())
        .thenAnswer((_) async => testOperator());
    when(() => harness.locations.checkAvailability()).thenAnswer(
      (_) async => const LocationAvailability(
        serviceEnabled: true,
        permission: LocationPermissionState.deniedForever,
      ),
    );

    await pumpHome(tester);
    await tester.pumpAndSettle();

    // No duty tap yet: the row itself checks availability.
    expect(
      find.descendant(
        of: find.byKey(const Key('operator-location-readiness')),
        matching: find.text('Blocked'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows the blocked banner with a settings action', (
    tester,
  ) async {
    when(() => harness.operators.getMe())
        .thenAnswer((_) async => testOperator());
    when(() => harness.locations.checkAvailability()).thenAnswer(
      (_) async => const LocationAvailability(
        serviceEnabled: false,
        permission: LocationPermissionState.granted,
      ),
    );

    await pumpHome(tester);
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.byKey(const Key('operator-duty-action')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      find.byKey(const Key('operator-location-blocked-service')),
      findsOneWidget,
    );
    await tester.ensureVisible(
      find.byKey(const Key('operator-location-open-location-settings')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('operator-location-open-location-settings')),
    );
    await tester.pump();
    verify(() => harness.locations.openLocationSettings()).called(1);
    verifyNever(() => harness.operators.setStatus(any()));
  });

  testWidgets('shows the not-sending banner after repeated failures', (
    tester,
  ) async {
    when(
      () => harness.operators.getMe(),
    ).thenAnswer((_) async => testOperator(status: OperatorStatus.available));
    when(() => harness.operators.sendLocation(any()))
        .thenThrow(const NoConnectionFailure());

    await pumpHome(tester);
    await tester.pump(const Duration(milliseconds: 50));

    fixes.add(
      LocationFix(
        point: GeoPoint(latitude: 24.7, longitude: 46.6),
        accuracyInMeters: 10,
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 10));

    expect(
      find.byKey(const Key('operator-location-not-sending')),
      findsOneWidget,
    );
  });

  testWidgets('updates the connection indicator', (tester) async {
    when(() => harness.operators.getMe())
        .thenAnswer((_) async => testOperator());

    await pumpHome(tester);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Connected'), findsOneWidget);

    harness.realtime.emitStatus(RealtimeConnectionStatus.connecting);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Reconnecting…'), findsOneWidget);

    harness.realtime.emitStatus(RealtimeConnectionStatus.disconnected);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Not connected'), findsOneWidget);
  });

  testWidgets('waiting shows the reconnecting banner', (tester) async {
    when(
      () => harness.operators.getMe(),
    ).thenAnswer((_) async => testOperator(status: OperatorStatus.available));

    await pumpHome(tester);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Waiting for assignments'), findsOneWidget);
    expect(find.text('Reconnecting…'), findsNothing);

    harness.realtime.emitStatus(RealtimeConnectionStatus.connecting);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Reconnecting…'), findsOneWidget);
    expect(find.text('Waiting for assignments'), findsOneWidget);
  });

  testWidgets('sends location on the 2.5 second tick', (tester) async {
    when(
      () => harness.operators.getMe(),
    ).thenAnswer((_) async => testOperator(status: OperatorStatus.available));

    await pumpHome(tester);
    await tester.pump(const Duration(milliseconds: 50));

    final first = GeoPoint(latitude: 24.7, longitude: 46.6);
    fixes.add(LocationFix(point: first, accuracyInMeters: 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    verify(() => harness.operators.sendLocation(any())).called(1);
    clearInteractions(harness.operators);

    final second = GeoPoint(latitude: 24.8, longitude: 46.6);
    fixes.add(LocationFix(point: second, accuracyInMeters: 10));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    verifyNever(() => harness.operators.sendLocation(any()));

    await tester.pump(const Duration(seconds: 1));
    final sent = verify(() => harness.operators.sendLocation(captureAny()))
        .captured;
    expect(sent, contains(second));
  });

  testWidgets('shows the assignment alert and opens the mission', (
    tester,
  ) async {
    when(() => harness.operators.getMe()).thenAnswer(
      (_) async => testOperator(
        status: OperatorStatus.onMission,
        activeAssignmentId: 11,
      ),
    );
    when(() => harness.assignments.getActive())
        .thenAnswer((_) async => testAssignment());

    await pumpHome(tester);
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('operator-assignment-alert')), findsOneWidget);
    await tester.tap(find.text('Open route'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('mission-screen')), findsOneWidget);
  });

  testWidgets('a live assignment shows the alert and Open route opens it', (
    tester,
  ) async {
    when(
      () => harness.operators.getMe(),
    ).thenAnswer((_) async => testOperator(status: OperatorStatus.available));
    when(() => harness.assignments.getActive()).thenAnswer((_) async => null);

    await pumpHome(tester);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('mission-screen')), findsNothing);

    harness.realtime.emitEvent(
      '/topic/operator.7',
      RealtimeEvent(
        name: 'assignment:created',
        timestamp: DateTime.utc(2026, 12, 21, 10, 16),
        data: {
          'id': 11,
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
        },
      ),
    );
    await tester.pumpAndSettle();

    // No auto-open: the alert appears and the operator taps Open route.
    expect(find.byKey(const Key('mission-screen')), findsNothing);
    expect(find.byKey(const Key('operator-assignment-alert')), findsOneWidget);

    await tester.tap(find.text('Open route'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('mission-screen')), findsOneWidget);
  });

  testWidgets('renders in Arabic RTL', (tester) async {
    when(() => harness.operators.getMe())
        .thenAnswer((_) async => testOperator());

    await pumpHome(tester, locale: const Locale('ar'));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('خارج الخدمة'), findsOneWidget);
    expect(find.text('بدء الخدمة'), findsOneWidget);
    final context = tester.element(
      find.byKey(const Key('operator-home-screen')),
    );
    expect(Directionality.of(context), TextDirection.rtl);
  });
}
