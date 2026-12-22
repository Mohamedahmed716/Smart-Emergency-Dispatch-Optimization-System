import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/operator_location_state.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/operator_duty_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/operator_location_sender.dart';

import '../../operator_test_harness.dart';

const _period = Duration(milliseconds: 20);

LocationFix _fix(double latitude) => LocationFix(
  point: GeoPoint(latitude: latitude, longitude: 46.675297),
  accuracyInMeters: 10,
);

Future<void> _wait() => Future<void>.delayed(const Duration(milliseconds: 90));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late OperatorTestHarness harness;
  late StreamController<LocationFix> fixes;

  setUpAll(() {
    registerFallbackValue(_fix(0).point);
  });

  setUp(() {
    harness = createOperatorHarness();
    addTearDown(harness.dispose);
    addTearDown(harness.realtime.dispose);
    harness.stubLocationGranted();
    fixes = StreamController<LocationFix>.broadcast();
    addTearDown(fixes.close);
    when(() => harness.locations.watchPosition())
        .thenAnswer((_) => fixes.stream);
    when(() => harness.operators.sendLocation(any())).thenAnswer((_) async {});
  });

  // Valid Android transitions only: AppLifecycleListener asserts on
  // invalid jumps (e.g. resumed -> paused), and binding state leaks
  // between tests in this file.
  Future<void> pauseApp() async {
    final binding = TestWidgetsFlutterBinding.instance;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      binding.handleAppLifecycleStateChanged(state);
      await pumpEventQueue();
    }
  }

  Future<void> resumeApp() async {
    final binding = TestWidgetsFlutterBinding.instance;
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      binding.handleAppLifecycleStateChanged(state);
      await pumpEventQueue();
    }
  }

  Future<void> startWith(OperatorStatus status) async {
    when(() => harness.operators.getMe())
        .thenAnswer((_) async => testOperator(status: status));
    harness.container.listen(operatorDutyControllerProvider, (_, _) {});
    harness.container.listen(
      operatorLocationSenderProvider(_period),
      (_, _) {},
    );
    await harness.waitSignedIn();
    await pumpEventQueue();
    await pumpEventQueue();
  }

  OperatorLocationState senderState() =>
      harness.container.read(operatorLocationSenderProvider(_period));

  test('does not send while off duty', () async {
    await startWith(OperatorStatus.offDuty);

    fixes.add(_fix(24.7));
    await _wait();

    verifyNever(() => harness.operators.sendLocation(any()));
    expect(senderState().isRunning, isFalse);
    expect(harness.wakelock.enableCalls, 0);
  });

  test('sends the first fix immediately and the latest fix per tick', () async {
    await startWith(OperatorStatus.available);

    fixes.add(_fix(24.7));
    await pumpEventQueue();
    await pumpEventQueue();
    final firstSent = verify(() => harness.operators.sendLocation(captureAny()))
        .captured;
    expect(firstSent, contains(_fix(24.7).point));

    fixes.add(_fix(24.8));
    fixes.add(_fix(24.9));
    await _wait();
    final sent = verify(() => harness.operators.sendLocation(captureAny()))
        .captured;
    expect(sent.last, _fix(24.9).point);
    expect(harness.wakelock.enabled, isTrue);
  });

  test('sends while on a mission', () async {
    await startWith(OperatorStatus.onMission);

    fixes.add(_fix(24.7));
    await _wait();

    final sent = verify(() => harness.operators.sendLocation(captureAny()))
        .captured;
    expect(sent, contains(_fix(24.7).point));
  });

  test('skips ticks while a send is still in flight', () async {
    final completer = Completer<void>();
    when(() => harness.operators.sendLocation(any()))
        .thenAnswer((_) => completer.future);

    await startWith(OperatorStatus.available);
    fixes.add(_fix(24.7));
    await pumpEventQueue();
    await pumpEventQueue();
    verify(() => harness.operators.sendLocation(any())).called(1);
    clearInteractions(harness.operators);

    fixes.add(_fix(24.8));
    await _wait();
    verifyNever(() => harness.operators.sendLocation(any()));

    completer.complete();
    await _wait();
    final sent = verify(() => harness.operators.sendLocation(captureAny()))
        .captured;
    expect(sent.last, _fix(24.8).point);
  });

  test(
    'shows the not-sending state after repeated failures and clears it',
    () async {
      when(() => harness.operators.sendLocation(any()))
          .thenThrow(const NoConnectionFailure());

      await startWith(OperatorStatus.available);
      fixes.add(_fix(24.7));
      await _wait();
      await _wait();

      expect(senderState().showNotSending, isTrue);
      expect(
        senderState().consecutiveFailures,
        greaterThanOrEqualTo(OperatorLocationState.failureBannerThreshold),
      );

      when(() => harness.operators.sendLocation(any()))
          .thenAnswer((_) async {});
      fixes.add(_fix(24.7));
      await _wait();

      expect(senderState().showNotSending, isFalse);
      expect(senderState().consecutiveFailures, 0);
    },
  );

  test('stops sending when going off duty', () async {
    await startWith(OperatorStatus.available);
    fixes.add(_fix(24.7));
    await pumpEventQueue();
    await pumpEventQueue();
    final sentBefore = verify(
      () => harness.operators.sendLocation(captureAny()),
    ).captured;
    expect(sentBefore, contains(_fix(24.7).point));
    clearInteractions(harness.operators);

    when(() => harness.operators.setStatus(OperatorStatus.offDuty))
        .thenAnswer((_) async => testOperator());
    await harness.container
        .read(operatorDutyControllerProvider.notifier)
        .setStatus(OperatorStatus.offDuty);
    await pumpEventQueue();

    expect(senderState().isRunning, isFalse);
    expect(harness.wakelock.enabled, isFalse);
    fixes.add(_fix(24.8));
    await _wait();
    verifyNever(() => harness.operators.sendLocation(any()));
  });

  test('pauses in the background and resumes with an immediate send', () async {
    await startWith(OperatorStatus.available);

    await pauseApp();
    expect(senderState().isRunning, isFalse);

    fixes.add(_fix(24.7));
    await _wait();
    verifyNever(() => harness.operators.sendLocation(any()));

    await resumeApp();
    await pumpEventQueue();
    fixes.add(_fix(24.8));
    await _wait();
    final sent = verify(() => harness.operators.sendLocation(captureAny()))
        .captured;
    expect(sent, contains(_fix(24.8).point));
  });

  test('stops sending on sign-out', () async {
    final sentPoints = <GeoPoint>[];
    when(() => harness.operators.sendLocation(any()))
        .thenAnswer((invocation) async {
          sentPoints.add(invocation.positionalArguments.single as GeoPoint);
        });

    await startWith(OperatorStatus.available);
    fixes.add(_fix(24.7));
    await pumpEventQueue();
    await pumpEventQueue();
    expect(sentPoints, isNotEmpty);
    expect(sentPoints.every((point) => point.latitude == 24.7), isTrue);

    await harness.container.read(sessionControllerProvider.notifier).signOut();
    await pumpEventQueue();
    await pumpEventQueue();

    expect(senderState().isRunning, isFalse);
    // A tick may have landed while sign-out was propagating; from the
    // confirmed stop onward, nothing may be sent.
    sentPoints.clear();
    fixes.add(_fix(24.8));
    await _wait();
    expect(sentPoints, isEmpty);
  });

  test('blocks and stops when permission is revoked mid-duty', () async {
    await startWith(OperatorStatus.available);

    fixes.addError(const LocationPermissionDeniedFailure(permanently: true));
    await pumpEventQueue();
    await pumpEventQueue();

    expect(senderState().isRunning, isFalse);
    expect(
      senderState().blockedFailure,
      isA<LocationPermissionDeniedFailure>(),
    );
    expect(harness.wakelock.enabled, isFalse);

    fixes.add(_fix(24.7));
    await _wait();
    verifyNever(() => harness.operators.sendLocation(any()));
  });

  test('recovers on resume after location services are restored', () async {
    await startWith(OperatorStatus.available);
    fixes.addError(const LocationServiceDisabledFailure());
    await pumpEventQueue();
    await pumpEventQueue();
    expect(senderState().blockedFailure, isA<LocationServiceDisabledFailure>());
    expect(senderState().isRunning, isFalse);
    // checkAvailability is stubbed granted, as if fixed in Settings.
    await pauseApp();
    await resumeApp();
    await pumpEventQueue();

    expect(senderState().blockedFailure, isNull);
    expect(senderState().isRunning, isTrue);
    fixes.add(_fix(24.7));
    await _wait();
    final sent = verify(() => harness.operators.sendLocation(captureAny()))
        .captured;
    expect(sent, contains(_fix(24.7).point));
  });

  test('recovers on resume after permission is restored in Settings', () async {
    await startWith(OperatorStatus.available);
    fixes.addError(const LocationPermissionDeniedFailure(permanently: true));
    await pumpEventQueue();
    await pumpEventQueue();
    expect(
      senderState().blockedFailure,
      isA<LocationPermissionDeniedFailure>(),
    );
    expect(senderState().isRunning, isFalse);

    await pauseApp();
    await resumeApp();
    await pumpEventQueue();

    expect(senderState().blockedFailure, isNull);
    expect(senderState().isRunning, isTrue);
    fixes.add(_fix(24.8));
    await _wait();
    final sent = verify(() => harness.operators.sendLocation(captureAny()))
        .captured;
    expect(sent, contains(_fix(24.8).point));
  });

  test('stops and blocks when the position stream completes', () async {
    await startWith(OperatorStatus.available);
    fixes.add(_fix(24.7));
    await pumpEventQueue();
    await pumpEventQueue();
    final sentBefore = verify(
      () => harness.operators.sendLocation(captureAny()),
    ).captured;
    expect(sentBefore, contains(_fix(24.7).point));
    clearInteractions(harness.operators);

    await fixes.close();
    await pumpEventQueue();
    await pumpEventQueue();

    expect(senderState().isRunning, isFalse);
    expect(senderState().blockedFailure, isA<UnexpectedFailure>());
    await _wait();
    verifyNever(() => harness.operators.sendLocation(any()));
  });

  test('counts a generic stream error without blocking', () async {
    await startWith(OperatorStatus.available);

    fixes.addError(StateError('driver boom'));
    await pumpEventQueue();
    await pumpEventQueue();

    expect(senderState().consecutiveFailures, 1);
    expect(senderState().blockedFailure, isNull);
    expect(senderState().isRunning, isTrue);

    fixes.add(_fix(24.7));
    await pumpEventQueue();
    await pumpEventQueue();
    final sent = verify(() => harness.operators.sendLocation(captureAny()))
        .captured;
    expect(sent, contains(_fix(24.7).point));
    expect(senderState().consecutiveFailures, 0);
  });

  test('shows not-sending when no fix arrives, then recovers', () async {
    await startWith(OperatorStatus.available);

    await _wait();
    await _wait();

    expect(senderState().isRunning, isTrue);
    expect(senderState().showNotSending, isTrue);
    verifyNever(() => harness.operators.sendLocation(any()));

    fixes.add(_fix(24.7));
    await pumpEventQueue();
    await pumpEventQueue();

    expect(senderState().showNotSending, isFalse);
    expect(senderState().consecutiveFailures, 0);
    final sent = verify(() => harness.operators.sendLocation(captureAny()))
        .captured;
    expect(sent, contains(_fix(24.7).point));
  });

  test('shows not-sending when the fix goes stale', () async {
    await startWith(OperatorStatus.available);
    fixes.add(_fix(24.7));
    await pumpEventQueue();
    await pumpEventQueue();
    final sentBefore = verify(
      () => harness.operators.sendLocation(captureAny()),
    ).captured;
    expect(sentBefore, contains(_fix(24.7).point));
    clearInteractions(harness.operators);

    // No further fixes: sends continue briefly, then ticks count misses.
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(senderState().isRunning, isTrue);
    expect(senderState().showNotSending, isTrue);
    expect(
      senderState().consecutiveFailures,
      greaterThanOrEqualTo(OperatorLocationState.failureBannerThreshold),
    );
  });

  test('a held send blocks the next send across pause/resume', () async {
    final completer = Completer<void>();
    when(() => harness.operators.sendLocation(any()))
        .thenAnswer((_) => completer.future);

    await startWith(OperatorStatus.available);
    fixes.add(_fix(24.7));
    await pumpEventQueue();
    await pumpEventQueue();
    verify(() => harness.operators.sendLocation(any())).called(1);
    clearInteractions(harness.operators);

    await pauseApp();
    expect(senderState().isRunning, isFalse);
    await resumeApp();
    await pumpEventQueue();
    expect(senderState().isRunning, isTrue);

    fixes.add(_fix(24.8));
    await _wait();
    verifyNever(() => harness.operators.sendLocation(any()));

    completer.complete();
    await _wait();
    final sent = verify(() => harness.operators.sendLocation(captureAny()))
        .captured;
    expect(sent, contains(_fix(24.8).point));
  });

  test('stops sending after dispose', () async {
    await startWith(OperatorStatus.available);

    harness.container.dispose();
    fixes.add(_fix(24.7));
    await _wait();

    verifyNever(() => harness.operators.sendLocation(any()));
    expect(harness.wakelock.enabled, isFalse);
  });
}
