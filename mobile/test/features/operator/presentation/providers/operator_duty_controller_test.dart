import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_reconnect_signal.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/operator_duty_controller.dart';

import '../../operator_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(OperatorStatus.available);
  });

  late OperatorTestHarness harness;

  setUp(() {
    harness = createOperatorHarness();
    addTearDown(harness.dispose);
    addTearDown(harness.realtime.dispose);
    harness.stubLocationGranted();
  });

  Future<void> listenAndLoad() async {
    harness.container.listen(operatorDutyControllerProvider, (_, _) {});
    await harness.waitSignedIn();
    await pumpEventQueue();
    await pumpEventQueue();
  }

  test('loads the operator duty state', () async {
    when(() => harness.operators.getMe())
        .thenAnswer((_) async => testOperator());

    await listenAndLoad();

    final state = harness.container.read(operatorDutyControllerProvider);
    expect(state.value?.operator?.status, OperatorStatus.offDuty);
    expect(state.value?.isUpdating, isFalse);
  });

  test('exposes a load failure', () async {
    when(() => harness.operators.getMe())
        .thenThrow(const NoConnectionFailure());

    await listenAndLoad();

    final state = harness.container.read(operatorDutyControllerProvider);
    expect(state.error, isNotNull);
    expect(state.error, isA<NoConnectionFailure>());
    expect(state.value?.operator, isNull);
  });

  test('does not call the repository while signed out', () async {
    final signedOut = createOperatorHarness(signedIn: false);
    addTearDown(signedOut.dispose);
    addTearDown(signedOut.realtime.dispose);
    signedOut.container.listen(operatorDutyControllerProvider, (_, _) {});
    await pumpEventQueue();
    await pumpEventQueue();

    final state = signedOut.container.read(operatorDutyControllerProvider);
    expect(state.value?.operator, isNull);
    verifyNever(() => signedOut.operators.getMe());
  });

  test('goes on duty when location access is granted', () async {
    when(() => harness.operators.getMe())
        .thenAnswer((_) async => testOperator());
    when(
      () => harness.operators.setStatus(OperatorStatus.available),
    ).thenAnswer((_) async => testOperator(status: OperatorStatus.available));

    await listenAndLoad();
    await harness.container
        .read(operatorDutyControllerProvider.notifier)
        .setStatus(OperatorStatus.available);
    await pumpEventQueue();

    verify(() => harness.operators.setStatus(OperatorStatus.available))
        .called(1);
    final state = harness.container.read(operatorDutyControllerProvider);
    expect(state.value?.operator?.status, OperatorStatus.available);
    expect(state.value?.isUpdating, isFalse);
  });

  test('requests permission before going on duty when denied', () async {
    when(() => harness.locations.checkAvailability()).thenAnswer(
      (_) async => const LocationAvailability(
        serviceEnabled: true,
        permission: LocationPermissionState.denied,
      ),
    );
    when(() => harness.operators.getMe())
        .thenAnswer((_) async => testOperator());
    when(
      () => harness.operators.setStatus(OperatorStatus.available),
    ).thenAnswer((_) async => testOperator(status: OperatorStatus.available));

    await listenAndLoad();
    await harness.container
        .read(operatorDutyControllerProvider.notifier)
        .setStatus(OperatorStatus.available);

    verify(() => harness.locations.requestPermission()).called(1);
    verify(() => harness.operators.setStatus(OperatorStatus.available))
        .called(1);
  });

  test('refuses to go on duty when permission stays denied', () async {
    when(() => harness.locations.checkAvailability()).thenAnswer(
      (_) async => const LocationAvailability(
        serviceEnabled: true,
        permission: LocationPermissionState.denied,
      ),
    );
    when(() => harness.locations.requestPermission())
        .thenAnswer((_) async => LocationPermissionState.denied);
    when(() => harness.operators.getMe())
        .thenAnswer((_) async => testOperator());

    await listenAndLoad();
    await harness.container
        .read(operatorDutyControllerProvider.notifier)
        .setStatus(OperatorStatus.available);

    verifyNever(() => harness.operators.setStatus(any()));
    final state = harness.container.read(operatorDutyControllerProvider);
    expect(state.value?.operator?.status, OperatorStatus.offDuty);
    expect(
      state.value?.locationBlockedFailure,
      isA<LocationPermissionDeniedFailure>().having(
        (failure) => failure.permanently,
        'permanently',
        isFalse,
      ),
    );
    expect(state.value?.isUpdating, isFalse);
  });

  test('refuses to go on duty when permission is permanently denied', () async {
    when(() => harness.locations.checkAvailability()).thenAnswer(
      (_) async => const LocationAvailability(
        serviceEnabled: true,
        permission: LocationPermissionState.deniedForever,
      ),
    );
    when(() => harness.operators.getMe())
        .thenAnswer((_) async => testOperator());

    await listenAndLoad();
    await harness.container
        .read(operatorDutyControllerProvider.notifier)
        .setStatus(OperatorStatus.available);

    verifyNever(() => harness.locations.requestPermission());
    verifyNever(() => harness.operators.setStatus(any()));
    final state = harness.container.read(operatorDutyControllerProvider);
    expect(
      state.value?.locationBlockedFailure,
      isA<LocationPermissionDeniedFailure>().having(
        (failure) => failure.permanently,
        'permanently',
        isTrue,
      ),
    );
  });

  test('refuses to go on duty when location services are off', () async {
    when(() => harness.locations.checkAvailability()).thenAnswer(
      (_) async => const LocationAvailability(
        serviceEnabled: false,
        permission: LocationPermissionState.granted,
      ),
    );
    when(() => harness.operators.getMe())
        .thenAnswer((_) async => testOperator());

    await listenAndLoad();
    await harness.container
        .read(operatorDutyControllerProvider.notifier)
        .setStatus(OperatorStatus.available);

    verifyNever(() => harness.operators.setStatus(any()));
    final state = harness.container.read(operatorDutyControllerProvider);
    expect(
      state.value?.locationBlockedFailure,
      isA<LocationServiceDisabledFailure>(),
    );
  });

  test('ignores duplicate toggles while one is in flight', () async {
    final completer = Completer<Operator>();
    when(() => harness.operators.getMe())
        .thenAnswer((_) async => testOperator());
    when(() => harness.operators.setStatus(OperatorStatus.available))
        .thenAnswer((_) => completer.future);

    await listenAndLoad();
    final notifier = harness.container.read(
      operatorDutyControllerProvider.notifier,
    );
    final first = notifier.setStatus(OperatorStatus.available);
    await pumpEventQueue();
    await notifier.setStatus(OperatorStatus.available);
    await pumpEventQueue();

    verify(() => harness.operators.setStatus(OperatorStatus.available))
        .called(1);

    completer.complete(testOperator(status: OperatorStatus.available));
    await first;
    await pumpEventQueue();
    expect(
      harness.container
          .read(operatorDutyControllerProvider)
          .value
          ?.operator
          ?.status,
      OperatorStatus.available,
    );
  });

  test('keeps the server state and exposes the error on a 409 busy', () async {
    var getMeCalls = 0;
    when(() => harness.operators.getMe()).thenAnswer((_) async {
      getMeCalls++;
      return getMeCalls == 1
          ? testOperator(status: OperatorStatus.available)
          : testOperator(
              status: OperatorStatus.onMission,
              activeAssignmentId: 11,
            );
    });
    when(() => harness.operators.setStatus(OperatorStatus.offDuty))
        .thenThrow(const ConflictFailure(serverCode: 'OPERATOR_BUSY'));

    await listenAndLoad();
    await harness.container
        .read(operatorDutyControllerProvider.notifier)
        .setStatus(OperatorStatus.offDuty);
    await pumpEventQueue();

    expect(getMeCalls, 2);
    final state = harness.container.read(operatorDutyControllerProvider);
    expect(state.value?.operator?.status, OperatorStatus.onMission);
    expect(
      state.value?.actionFailure,
      isA<ConflictFailure>().having(
        (failure) => failure.serverCode,
        'serverCode',
        'OPERATOR_BUSY',
      ),
    );
    expect(state.value?.isUpdating, isFalse);
  });

  test(
    'keeps the operator unchanged on a non-conflict toggle failure',
    () async {
      when(
        () => harness.operators.getMe(),
      ).thenAnswer((_) async => testOperator(status: OperatorStatus.available));
      when(() => harness.operators.setStatus(OperatorStatus.offDuty))
          .thenThrow(const NoConnectionFailure());

      await listenAndLoad();
      await harness.container
          .read(operatorDutyControllerProvider.notifier)
          .setStatus(OperatorStatus.offDuty);

      final state = harness.container.read(operatorDutyControllerProvider);
      expect(state.value?.operator?.status, OperatorStatus.available);
      expect(state.value?.actionFailure, isA<NoConnectionFailure>());
      expect(state.value?.isUpdating, isFalse);
    },
  );

  test('does nothing when toggling from on-mission', () async {
    when(
      () => harness.operators.getMe(),
    ).thenAnswer((_) async => testOperator(status: OperatorStatus.onMission));

    await listenAndLoad();
    await harness.container
        .read(operatorDutyControllerProvider.notifier)
        .setStatus(OperatorStatus.offDuty);

    verifyNever(() => harness.operators.setStatus(any()));
  });

  test('a refresh resolving after a toggle cannot overwrite it', () async {
    var getMeCalls = 0;
    final refreshCompleter = Completer<Operator>();
    when(() => harness.operators.getMe()).thenAnswer((_) {
      getMeCalls++;
      return switch (getMeCalls) {
        1 => Future.value(testOperator()),
        2 => refreshCompleter.future,
        _ => Future.value(testOperator(status: OperatorStatus.available)),
      };
    });
    when(
      () => harness.operators.setStatus(OperatorStatus.available),
    ).thenAnswer((_) async => testOperator(status: OperatorStatus.available));

    await listenAndLoad();
    final notifier = harness.container.read(
      operatorDutyControllerProvider.notifier,
    );
    final refreshing = notifier.refresh();
    await pumpEventQueue();

    await notifier.setStatus(OperatorStatus.available);
    await pumpEventQueue();
    expect(
      harness.container
          .read(operatorDutyControllerProvider)
          .value
          ?.operator
          ?.status,
      OperatorStatus.available,
    );

    // The in-flight refresh now resolves with the pre-toggle state.
    refreshCompleter.complete(testOperator());
    await refreshing;
    await pumpEventQueue();
    await pumpEventQueue();

    expect(getMeCalls, 3);
    expect(
      harness.container
          .read(operatorDutyControllerProvider)
          .value
          ?.operator
          ?.status,
      OperatorStatus.available,
    );
  });

  test('refetches on the reconnect signal', () async {
    var getMeCalls = 0;
    when(() => harness.operators.getMe()).thenAnswer((_) async {
      getMeCalls++;
      return testOperator(
        status: getMeCalls == 1
            ? OperatorStatus.offDuty
            : OperatorStatus.available,
      );
    });

    await listenAndLoad();
    harness.container.read(realtimeReconnectSignalProvider.notifier).notify();
    await pumpEventQueue();
    await pumpEventQueue();

    expect(getMeCalls, greaterThanOrEqualTo(2));
    expect(
      harness.container
          .read(operatorDutyControllerProvider)
          .value
          ?.operator
          ?.status,
      OperatorStatus.available,
    );
  });
}
