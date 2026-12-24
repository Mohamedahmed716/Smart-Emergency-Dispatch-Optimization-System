import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/features/operator/data/operator_providers.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/repositories/screen_wakelock.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/operator_location_state.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/operator_duty_controller.dart';

part 'generated/operator_location_sender.g.dart';

/// Publishes the operator's location while on duty in the foreground.
///
/// Session-scoped (keepAlive) so it survives navigation (the Phase 6
/// mission screen), but driven entirely by watched state: it runs only
/// while an operator is signed in, on duty, and the app is resumed.
/// Sends are manual repository calls on a fixed tick — never provider
/// futures — so writes are not auto-retried, and ticks are skipped
/// while a send is still in flight.
@Riverpod(keepAlive: true)
class OperatorLocationSender extends _$OperatorLocationSender {
  /// A fix older than six ticks is never re-sent as if it were current;
  /// ticks without a usable fix count toward the not-sending state.
  Duration get _maxFixAge => _period * 6;

  Duration _period = const Duration(milliseconds: 2500);
  ScreenWakelock? _wakelock;

  Timer? _timer;
  StreamSubscription<LocationFix>? _subscription;
  AppLifecycleListener? _lifecycle;

  bool _foreground = true;
  bool _running = false;
  bool _inFlight = false;
  bool _sendOnNextFix = false;
  int _generation = 0;
  int _consecutiveFailures = 0;
  Failure? _blockedFailure;
  LocationFix? _latestFix;
  DateTime? _latestFixAt;
  DateTime? _lastSentAt;

  @override
  OperatorLocationState build(Duration period) {
    _period = period;
    final userId = ref.watch(currentUserIdProvider);

    ref.listen(operatorDutyControllerProvider, (_, _) => _sync());

    _lifecycle ??= AppLifecycleListener(
      onResume: _onResume,
      onPause: _onBackground,
      onHide: _onBackground,
    );

    ref.onDispose(_disposeAll);

    if (userId == null) {
      _blockedFailure = null;
      _consecutiveFailures = 0;
      _stop();
    }
    scheduleMicrotask(_sync);
    return _snapshot();
  }

  void _onResume() {
    _foreground = true;
    _sendOnNextFix = true;
    unawaited(_recheckBlockThenSync());
  }

  /// Returning from Settings (or anywhere) is the recovery path after a
  /// block: recheck availability and restart when access is back.
  Future<void> _recheckBlockThenSync() async {
    if (_blockedFailure != null) {
      try {
        final availability = await ref
            .read(locationRepositoryProvider)
            .checkAvailability();
        if (!ref.mounted) return;
        if (availability.serviceEnabled &&
            availability.permission == LocationPermissionState.granted) {
          _blockedFailure = null;
          _consecutiveFailures = 0;
          ref
              .read(operatorDutyControllerProvider.notifier)
              .clearLocationBlock();
        }
      } catch (_) {
        // Still blocked; keep the current blocked state.
      }
    }
    _sync();
  }

  void _onBackground() {
    _foreground = false;
    _sync();
  }

  /// Permission was just granted in-app. The grant may not produce an
  /// app resume, so clear the block and restart publishing now
  /// instead of waiting for [_recheckBlockThenSync]. (Invalidating
  /// this provider is not enough: the rebuilt notifier keeps its
  /// blocked state.)
  void permissionGranted() {
    _blockedFailure = null;
    _consecutiveFailures = 0;
    _sync();
  }

  void _sync() {
    if (!ref.mounted) return;
    final userId = ref.read(currentUserIdProvider);
    final operator = ref.read(operatorDutyControllerProvider).value?.operator;
    final shouldRun =
        userId != null &&
        operator != null &&
        operator.status.isOnDuty &&
        _foreground &&
        _blockedFailure == null;
    if (shouldRun && !_running) {
      _start();
    } else if (!shouldRun && _running) {
      _stop();
    }
    if (ref.mounted) state = _snapshot();
  }

  void _start() {
    final generation = ++_generation;
    _latestFix = null;
    _latestFixAt = null;
    // _inFlight intentionally survives a restart: a send started before
    // the stop is still running, and the next send must wait for it so
    // an older fix can never land after a newer one.
    _sendOnNextFix = true;
    _running = true;
    _wakelock = ref.read(wakelockDataSourceProvider);
    unawaited(_setWakelock(true));
    _subscription = ref
        .read(locationRepositoryProvider)
        .watchPosition()
        .listen(
          _onFix,
          onError: (Object error, StackTrace _) => _onStreamError(error),
          onDone: _onStreamDone,
          cancelOnError: false,
        );
    _timer = Timer.periodic(_period, (_) => _tick(generation));
  }

  void _stop() {
    _generation++;
    _running = false;
    _latestFix = null;
    _latestFixAt = null;
    _timer?.cancel();
    _timer = null;
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) unawaited(subscription.cancel());
    unawaited(_setWakelock(false));
  }

  void _disposeAll() {
    _stop();
    _lifecycle?.dispose();
    _lifecycle = null;
  }

  void _onStreamDone() {
    if (!_running) return;
    _blockedFailure = const UnexpectedFailure(
      message: 'Location stream ended.',
    );
    _stop();
    if (ref.mounted) state = _snapshot();
  }

  void _onFix(LocationFix fix) {
    _latestFix = fix;
    _latestFixAt = DateTime.now();
    if (ref.mounted) state = _snapshot();
    if (_sendOnNextFix) {
      _sendOnNextFix = false;
      unawaited(_sendLatest(_generation));
    }
  }

  void _onStreamError(Object error) {
    if (error is LocationPermissionDeniedFailure ||
        error is LocationServiceDisabledFailure) {
      _blockedFailure = error as Failure;
      _stop();
      if (ref.mounted) state = _snapshot();
      return;
    }
    _consecutiveFailures++;
    if (ref.mounted) state = _snapshot();
  }

  void _tick(int generation) {
    if (generation != _generation || _inFlight || !_running) return;
    final fixAt = _latestFixAt;
    if (_latestFix == null ||
        fixAt == null ||
        DateTime.now().difference(fixAt) > _maxFixAge) {
      _consecutiveFailures++;
      state = _snapshot();
      return;
    }
    unawaited(_sendLatest(generation));
  }

  Future<void> _sendLatest(int generation) async {
    final fix = _latestFix;
    final fixAt = _latestFixAt;
    if (fix == null || fixAt == null || _inFlight || !_running) return;
    if (DateTime.now().difference(fixAt) > _maxFixAge) return;
    _inFlight = true;
    try {
      await ref.read(operatorRepositoryProvider).sendLocation(fix.point);
      _inFlight = false;
      if (!ref.mounted || generation != _generation) return;
      _consecutiveFailures = 0;
      _lastSentAt = DateTime.now();
      state = _snapshot();
    } on Failure catch (failure) {
      _inFlight = false;
      if (!ref.mounted || generation != _generation) return;
      // The session is ending; the user watch stops the sender. Never
      // surface an expiry as a "not sending" banner.
      if (failure is UnauthorizedFailure) return;
      _consecutiveFailures++;
      state = _snapshot();
    } catch (_) {
      _inFlight = false;
      if (!ref.mounted || generation != _generation) return;
      _consecutiveFailures++;
      state = _snapshot();
    }
  }

  Future<void> _setWakelock(bool enable) async {
    final wakelock = _wakelock;
    if (wakelock == null) return;
    try {
      if (enable) {
        await wakelock.enable();
      } else {
        await wakelock.disable();
      }
    } catch (_) {
      // Keeping the screen awake is best effort; never break sending.
    }
  }

  OperatorLocationState _snapshot() => OperatorLocationState(
    isRunning: _running,
    consecutiveFailures: _consecutiveFailures,
    blockedFailure: _blockedFailure,
    latestPoint: _latestFix?.point,
    lastSentAt: _lastSentAt,
  );
}
