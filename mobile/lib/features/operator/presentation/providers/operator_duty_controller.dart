import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_repository.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_reconnect_signal.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:smart_dispatch_mobile/features/operator/data/operator_providers.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/repositories/operator_repository.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/operator_duty_state.dart';

part 'generated/operator_duty_controller.g.dart';

/// Owns the signed-in operator's duty state.
///
/// Session-scoped (keepAlive) but scoped to the signed-in user: watching
/// [currentUserIdProvider] rebuilds and drops stale results on user
/// change, sign-out and expiry, without any manual invalidate.
@Riverpod(keepAlive: true)
class OperatorDutyController extends _$OperatorDutyController {
  int _generation = 0;
  int _writeGeneration = 0;
  bool _toggling = false;
  bool _refreshing = false;
  bool _refreshPending = false;

  @override
  Future<OperatorDutyState> build() async {
    final userId = ref.watch(currentUserIdProvider);
    final generation = ++_generation;
    _toggling = false;
    _refreshing = false;
    _refreshPending = false;

    ref.listen(realtimeReconnectSignalProvider, (previous, next) {
      if (previous != next) unawaited(refresh());
    });

    if (userId == null) {
      return const OperatorDutyState(operator: null);
    }
    final operator = await ref.read(operatorRepositoryProvider).getMe();
    if (!ref.mounted || generation != _generation) {
      return const OperatorDutyState(operator: null);
    }
    return OperatorDutyState(operator: operator);
  }

  /// Refetches the server state, keeping the current operator on screen.
  ///
  /// A refresh that overlaps a duty write is dropped and re-run after the
  /// write lands, so a slow response can never overwrite the toggle.
  Future<void> refresh() async {
    if (_refreshing || _toggling) {
      _refreshPending = true;
      return;
    }
    final current = state.value;
    if (current == null || current.operator == null) {
      if (!state.isLoading) ref.invalidateSelf();
      return;
    }
    _refreshing = true;
    final generation = _generation;
    final writeGeneration = _writeGeneration;
    try {
      final operator = await ref.read(operatorRepositoryProvider).getMe();
      if (!ref.mounted || generation != _generation) return;
      if (writeGeneration != _writeGeneration || _toggling) {
        _refreshPending = true;
        return;
      }
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData(
        latest.copyWith(
          operator: operator,
          clearActionFailure: true,
          clearLocationBlockedFailure: true,
        ),
      );
    } on Failure catch (failure) {
      if (!ref.mounted || generation != _generation) return;
      if (writeGeneration != _writeGeneration || _toggling) {
        _refreshPending = true;
        return;
      }
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData(latest.copyWith(actionFailure: failure));
    } catch (error, stackTrace) {
      if (!ref.mounted || generation != _generation) return;
      if (writeGeneration != _writeGeneration || _toggling) {
        _refreshPending = true;
        return;
      }
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData(
        latest.copyWith(
          actionFailure: UnexpectedFailure(
            cause: error,
            stackTrace: stackTrace,
          ),
        ),
      );
    } finally {
      if (generation == _generation) _refreshing = false;
      _rerunPendingRefresh(generation);
    }
  }

  void _rerunPendingRefresh(int generation) {
    if (generation != _generation || _toggling || _refreshing) return;
    if (!_refreshPending || !ref.mounted) return;
    _refreshPending = false;
    unawaited(refresh());
  }

  /// Changes duty status. Going on duty is refused locally (without a
  /// request) when location service or permission is unavailable.
  Future<void> setStatus(OperatorStatus target) async {
    final current = state.value;
    final operator = current?.operator;
    if (current == null || operator == null || current.isUpdating) return;
    if (_toggling) return;
    if (operator.status == OperatorStatus.onMission) return;

    _toggling = true;
    _writeGeneration++;
    final generation = _generation;
    state = AsyncData(
      current.copyWith(
        isUpdating: true,
        clearActionFailure: true,
        clearLocationBlockedFailure: true,
      ),
    );
    try {
      if (target == OperatorStatus.available) {
        final blocked = await _locationBlock();
        if (!ref.mounted || generation != _generation) return;
        if (blocked != null) {
          state = AsyncData(current.copyWith(locationBlockedFailure: blocked));
          return;
        }
      }
      final updated = await ref
          .read(operatorRepositoryProvider)
          .setStatus(target);
      if (!ref.mounted || generation != _generation) return;
      state = AsyncData(OperatorDutyState(operator: updated));
    } on ConflictFailure catch (failure) {
      await _refetchAfterConflict(generation, failure);
    } on Failure catch (failure) {
      if (!ref.mounted || generation != _generation) return;
      state = AsyncData(current.copyWith(actionFailure: failure));
    } catch (error, stackTrace) {
      if (!ref.mounted || generation != _generation) return;
      state = AsyncData(
        current.copyWith(
          actionFailure: UnexpectedFailure(
            cause: error,
            stackTrace: stackTrace,
          ),
        ),
      );
    } finally {
      if (generation == _generation) {
        _toggling = false;
        _writeGeneration++;
      }
      _rerunPendingRefresh(generation);
    }
  }

  /// Clears the "cannot go on duty" block after the user fixes access.
  void clearLocationBlock() {
    final current = state.value;
    if (current == null || current.locationBlockedFailure == null) return;
    state = AsyncData(current.copyWith(clearLocationBlockedFailure: true));
  }

  Future<Failure?> _locationBlock() async {
    final locations = ref.read(locationRepositoryProvider);
    final LocationAvailability availability;
    try {
      availability = await locations.checkAvailability();
    } on Failure catch (failure) {
      return failure;
    } catch (error, stackTrace) {
      return UnexpectedFailure(cause: error, stackTrace: stackTrace);
    }
    if (!availability.serviceEnabled) {
      return const LocationServiceDisabledFailure();
    }
    return switch (availability.permission) {
      LocationPermissionState.granted => null,
      LocationPermissionState.deniedForever =>
        const LocationPermissionDeniedFailure(permanently: true),
      LocationPermissionState.denied => await _requestPermission(locations),
    };
  }

  Future<Failure?> _requestPermission(LocationRepository locations) async {
    try {
      final permission = await locations.requestPermission();
      return switch (permission) {
        LocationPermissionState.granted => null,
        LocationPermissionState.denied =>
          const LocationPermissionDeniedFailure(),
        LocationPermissionState.deniedForever =>
          const LocationPermissionDeniedFailure(permanently: true),
      };
    } on Failure catch (failure) {
      return failure;
    } catch (error, stackTrace) {
      return UnexpectedFailure(cause: error, stackTrace: stackTrace);
    }
  }

  Future<void> _refetchAfterConflict(
    int generation,
    ConflictFailure failure,
  ) async {
    OperatorRepository repository = ref.read(operatorRepositoryProvider);
    try {
      final fresh = await repository.getMe();
      if (!ref.mounted || generation != _generation) return;
      state = AsyncData(
        OperatorDutyState(operator: fresh, actionFailure: failure),
      );
    } on Failure {
      if (!ref.mounted || generation != _generation) return;
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData(latest.copyWith(actionFailure: failure));
    } catch (_) {
      if (!ref.mounted || generation != _generation) return;
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData(latest.copyWith(actionFailure: failure));
    }
  }
}
