import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_repository.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_client_provider.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';
import 'package:smart_dispatch_mobile/features/auth/data/auth_providers.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_controller.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/session_state.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/incident_status.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/repositories/screen_wakelock.dart';
import 'package:smart_dispatch_mobile/features/operator/data/operator_providers.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_status.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/mission_incident.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/repositories/assignment_repository.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/repositories/operator_repository.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/repositories/routing_repository.dart';

import '../../core/realtime/fake_realtime_client.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockOperatorRepository extends Mock implements OperatorRepository {}

class MockAssignmentRepository extends Mock implements AssignmentRepository {}

class MockRoutingRepository extends Mock implements RoutingRepository {}

class MockLocationRepository extends Mock implements LocationRepository {}

class FakeWakelockDataSource implements ScreenWakelock {
  int enableCalls = 0;
  int disableCalls = 0;
  bool enabled = false;

  @override
  Future<void> enable() async {
    enableCalls++;
    enabled = true;
  }

  @override
  Future<void> disable() async {
    disableCalls++;
    enabled = false;
  }
}

class FakeTokenStore implements TokenStore {
  String? value;

  @override
  Future<void> clear() async => value = null;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> save(String token) async => value = token;
}

User operatorUser({int id = 7}) => User(
  id: id,
  name: 'Sam Operator',
  email: 'sam@example.com',
  role: UserRole.operator,
  createdAt: DateTime.utc(2026),
);

final GeoPoint testIncidentPoint = GeoPoint(
  latitude: 24.723552,
  longitude: 46.675297,
);

Assignment testAssignment({int id = 11, AssignmentStatus? status}) =>
    Assignment(
      id: id,
      incidentId: 12,
      operatorId: 7,
      operatorName: 'Sam Operator',
      status: status ?? AssignmentStatus.assigned,
      assignedAt: DateTime.utc(2026, 12, 21, 10, 16),
      incident: MissionIncident(
        id: 12,
        location: testIncidentPoint,
        severity: Severity(4),
        description: 'Car crash at the intersection',
        status: IncidentStatus.assigned,
        createdAt: DateTime.utc(2026, 12, 21, 10, 15, 30),
      ),
    );

Operator testOperator({
  OperatorStatus status = OperatorStatus.offDuty,
  int id = 7,
  int? activeAssignmentId,
  int? activeIncidentId,
}) => Operator(
  id: id,
  name: 'Sam Operator',
  email: 'sam@example.com',
  status: status,
  activeAssignmentId: activeAssignmentId,
  activeIncidentId: activeIncidentId,
);

class OperatorTestHarness {
  OperatorTestHarness({
    required this.container,
    required this.auth,
    required this.operators,
    required this.assignments,
    required this.routing,
    required this.locations,
    required this.wakelock,
    required this.realtime,
    required this.tokenStore,
  });

  final ProviderContainer container;
  final MockAuthRepository auth;
  final MockOperatorRepository operators;
  final MockAssignmentRepository assignments;
  final MockRoutingRepository routing;
  final MockLocationRepository locations;
  final FakeWakelockDataSource wakelock;
  final FakeRealtimeClient realtime;
  final FakeTokenStore tokenStore;

  Future<void> waitSignedIn() async {
    for (var i = 0; i < 20; i++) {
      await pumpEventQueue();
      if (container.read(sessionControllerProvider) is SessionSignedIn) {
        return;
      }
    }
  }

  void stubLocationGranted() {
    when(() => locations.checkAvailability()).thenAnswer(
      (_) async => const LocationAvailability(
        serviceEnabled: true,
        permission: LocationPermissionState.granted,
      ),
    );
    when(() => locations.requestPermission())
        .thenAnswer((_) async => LocationPermissionState.granted);
    when(() => locations.openAppSettings()).thenAnswer((_) async => true);
    when(() => locations.openLocationSettings()).thenAnswer((_) async => true);
  }

  void dispose() {
    container.dispose();
  }
}

/// Builds a container with a signed-in operator session (or signed out
/// when [signedIn] is false). Call [OperatorTestHarness.waitSignedIn]
/// before asserting operator state.
OperatorTestHarness createOperatorHarness({bool signedIn = true}) {
  final auth = MockAuthRepository();
  final operators = MockOperatorRepository();
  final assignments = MockAssignmentRepository();
  final routing = MockRoutingRepository();
  final locations = MockLocationRepository();
  final wakelock = FakeWakelockDataSource();
  final realtime = FakeRealtimeClient();
  final tokenStore = FakeTokenStore()..value = 'jwt';

  when(() => auth.restoreSession())
      .thenAnswer((_) async => signedIn ? operatorUser() : null);
  when(() => auth.signOut()).thenAnswer((_) async {});
  when(() => auth.clearLocalSession()).thenAnswer((_) async {});

  final container = ProviderContainer.test(
    retry: (_, _) => null,
    overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      tokenStoreProvider.overrideWithValue(tokenStore),
      operatorRepositoryProvider.overrideWithValue(operators),
      assignmentRepositoryProvider.overrideWithValue(assignments),
      routingRepositoryProvider.overrideWithValue(routing),
      locationRepositoryProvider.overrideWithValue(locations),
      wakelockDataSourceProvider.overrideWithValue(wakelock),
      realtimeClientProvider.overrideWithValue(realtime),
    ],
  );
  container.listen(sessionControllerProvider, (_, _) {});

  when(() => operators.getMe()).thenAnswer((_) async => testOperator());
  when(() => assignments.getActive()).thenAnswer((_) async => null);
  when(() => assignments.watchAssignmentCreated(any()))
      .thenAnswer((_) => Stream<Assignment>.empty());

  return OperatorTestHarness(
    container: container,
    auth: auth,
    operators: operators,
    assignments: assignments,
    routing: routing,
    locations: locations,
    wakelock: wakelock,
    realtime: realtime,
    tokenStore: tokenStore,
  );
}
