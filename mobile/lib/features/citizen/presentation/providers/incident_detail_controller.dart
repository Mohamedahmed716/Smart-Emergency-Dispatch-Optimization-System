import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_reconnect_signal.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/incident_providers.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';

part 'generated/incident_detail_controller.g.dart';

@riverpod
class IncidentDetail extends _$IncidentDetail {
  int? _incidentId;
  bool _refreshing = false;
  bool _refreshPending = false;
  int _generation = 0;
  Incident? _pendingEvent;
  StreamSubscription<Incident>? _subscription;

  @override
  Future<Incident> build(int id) async {
    _incidentId = id;
    final buildGeneration = ++_generation;
    _refreshing = false;
    _refreshPending = false;
    _pendingEvent = null;
    final userId = ref.watch(currentUserIdProvider);

    ref.onDispose(() {
      unawaited(_subscription?.cancel());
      _subscription = null;
    });

    if (userId == null) throw const UnauthorizedFailure();

    ref.listen(realtimeReconnectSignalProvider, (previous, next) {
      if (previous != next) unawaited(refresh());
    });

    _subscribe(id, userId);

    var fetched = await ref.read(incidentRepositoryProvider).getById(id);
    if (!ref.mounted || buildGeneration != _generation) return fetched;
    // A resume/reconnect during the initial fetch must cause a second REST
    // read, since the first response may predate the lifecycle signal.
    while (_refreshPending) {
      _refreshPending = false;
      fetched = await ref.read(incidentRepositoryProvider).getById(id);
      if (!ref.mounted || buildGeneration != _generation) return fetched;
    }
    final pending = _pendingEvent;
    _pendingEvent = null;
    return pending ?? fetched;
  }

  /// Refetches without dropping the incident already on screen.
  Future<void> refresh() async {
    final id = _incidentId;
    if (id == null) return;
    if (_refreshing) {
      _refreshPending = true;
      return;
    }
    if (state.value == null) {
      if (state.isLoading) {
        _refreshPending = true;
      } else {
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
          final incident = await ref
              .read(incidentRepositoryProvider)
              .getById(id);
          if (!ref.mounted || generation != _generation) return;
          if (_refreshPending) continue;
          state = AsyncData(incident);
          return;
        } on Failure {
          if (!ref.mounted || generation != _generation || _refreshPending) {
            if (ref.mounted && _refreshPending) continue;
            return;
          }
          // Keep showing the last known incident; the next event or
          // reconnect retries the silent refresh.
          return;
        } catch (_) {
          if (!ref.mounted || generation != _generation || _refreshPending) {
            if (ref.mounted && _refreshPending) continue;
            return;
          }
          // Keep showing the last known incident.
          return;
        }
      }
    } finally {
      if (generation == _generation) _refreshing = false;
    }
  }

  void _subscribe(int id, int userId) {
    unawaited(_subscription?.cancel());
    final repository = ref.read(incidentRepositoryProvider);
    _subscription = repository
        .watchStatusUpdates(id)
        .listen(
          (incident) {
            if (!ref.mounted || ref.read(currentUserIdProvider) != userId) {
              return;
            }
            _onEvent(incident);
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!ref.mounted || ref.read(currentUserIdProvider) != userId) {
              return;
            }
            unawaited(refresh());
          },
        );
  }

  void _onEvent(Incident incident) {
    if (incident.id != _incidentId) return;
    if (_refreshing) {
      _refreshPending = true;
      return;
    }
    if (state.value == null) {
      _pendingEvent = incident;
      return;
    }
    _generation++;
    state = AsyncData(incident);
  }
}
