import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_reconnect_signal.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:smart_dispatch_mobile/features/operator/data/operator_providers.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/active_assignment_state.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/operator_duty_controller.dart';

part 'generated/active_assignment_controller.g.dart';

/// Owns the signed-in operator's active assignment.
///
/// Session-scoped (keepAlive) and scoped to the signed-in user, like
/// the duty controller. Applies `assignment:created` events live;
/// refetches over REST after every reconnect/resume signal and on
/// malformed events, because events are not replayed.
@Riverpod(keepAlive: true)
class ActiveAssignmentController extends _$ActiveAssignmentController {
  bool _hasData = false;
  bool _refreshing = false;
  bool _refreshPending = false;
  int _generation = 0;
  Assignment? _pendingEvent;
  StreamSubscription<Assignment>? _subscription;

  @override
  Future<ActiveAssignmentState> build() async {
    final userId = ref.watch(currentUserIdProvider);
    final generation = ++_generation;
    _hasData = false;
    _refreshing = false;
    _refreshPending = false;
    _pendingEvent = null;

    ref.onDispose(() {
      unawaited(_subscription?.cancel());
      _subscription = null;
    });

    if (userId == null) {
      _hasData = true;
      return const ActiveAssignmentState();
    }

    ref.listen(realtimeReconnectSignalProvider, (previous, next) {
      if (previous != next) unawaited(refresh());
    });

    _subscribe(userId);

    var fetched = await _fetchActive();
    if (!ref.mounted || generation != _generation) {
      return const ActiveAssignmentState();
    }
    // A reconnect during the initial fetch must cause a second REST
    // read, since the first response may predate the signal.
    while (_refreshPending) {
      _refreshPending = false;
      fetched = await _fetchActive();
      if (!ref.mounted || generation != _generation) {
        return const ActiveAssignmentState();
      }
    }
    _hasData = true;
    final pending = _pendingEvent;
    _pendingEvent = null;
    return ActiveAssignmentState(assignment: pending ?? fetched);
  }

  /// Refetches without dropping the assignment already known.
  Future<void> refresh() async {
    if (_refreshing) {
      _refreshPending = true;
      return;
    }
    if (!_hasData) {
      if (state.isLoading) {
        _refreshPending = true;
      } else if (state.hasError) {
        ref.invalidateSelf();
      }
      return;
    }
    _refreshing = true;
    _generation++;
    final generation = _generation;
    try {
      while (true) {
        _refreshPending = false;
        try {
          final assignment = await _fetchActive();
          if (!ref.mounted || generation != _generation) return;
          if (_refreshPending) continue;
          _apply(assignment);
          return;
        } on Failure catch (failure) {
          if (!ref.mounted || generation != _generation) return;
          if (_refreshPending) continue;
          final latest = state.value;
          if (latest == null) return;
          state = AsyncData(latest.copyWith(refreshFailure: failure));
          return;
        } catch (error, stackTrace) {
          if (!ref.mounted || generation != _generation) return;
          if (_refreshPending) continue;
          final latest = state.value;
          if (latest == null) return;
          state = AsyncData(
            latest.copyWith(
              refreshFailure: UnexpectedFailure(
                cause: error,
                stackTrace: stackTrace,
              ),
            ),
          );
          return;
        }
      }
    } finally {
      if (generation == _generation) _refreshing = false;
    }
  }

  /// Marks the active assignment arrived on the server, then refetches
  /// the active assignment so the UI shows the server's result.
  /// Throws the repository [Failure] to the caller.
  Future<void> arrive() async {
    final assignment = state.value?.assignment;
    if (assignment == null) return;
    await ref.read(assignmentRepositoryProvider).arrive(assignment.id);
    await refresh();
  }

  /// Marks the active assignment resolved on the server, then refetches
  /// the active assignment (expected to become null). Throws the
  /// repository [Failure] to the caller.
  Future<void> resolve() async {
    final assignment = state.value?.assignment;
    if (assignment == null) return;
    await ref.read(assignmentRepositoryProvider).resolve(assignment.id);
    await refresh();
  }

  Future<Assignment?> _fetchActive() =>
      ref.read(assignmentRepositoryProvider).getActive();

  void _subscribe(int userId) {
    unawaited(_subscription?.cancel());
    final repository = ref.read(assignmentRepositoryProvider);
    _subscription = repository
        .watchAssignmentCreated(userId)
        .listen(
          (assignment) {
            if (!ref.mounted || ref.read(currentUserIdProvider) != userId) {
              return;
            }
            _onEvent(assignment);
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!ref.mounted || ref.read(currentUserIdProvider) != userId) {
              return;
            }
            if (!_hasData) {
              _refreshPending = true;
              return;
            }
            unawaited(refresh());
          },
        );
  }

  void _onEvent(Assignment assignment) {
    if (!_hasData) {
      _pendingEvent = assignment;
      return;
    }
    if (_refreshing) {
      _refreshPending = true;
      return;
    }
    _generation++;
    _apply(assignment);
  }

  void _apply(Assignment? assignment) {
    final previous = state.value?.assignment;
    // Callers own the generation: _onEvent bumps it before applying,
    // and refresh() must not bump it here or its finally block would
    // skip resetting _refreshing, wedging all later refreshes/events.
    state = AsyncData(ActiveAssignmentState(assignment: assignment));
    // Keep the duty card truthful: the server flips the operator to
    // on_mission on assignment and back on resolve/idle.
    if (previous?.id != assignment?.id) {
      unawaited(ref.read(operatorDutyControllerProvider.notifier).refresh());
    }
  }
}
