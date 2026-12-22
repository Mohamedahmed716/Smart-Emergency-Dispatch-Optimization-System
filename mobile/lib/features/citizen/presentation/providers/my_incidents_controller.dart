import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_reconnect_signal.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/incident_providers.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_page.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';

part 'generated/my_incidents_controller.g.dart';

/// Loaded pages of one status filter (a null filter means all statuses).
typedef MyIncidentListState = ({
  List<Incident> items,
  int page,
  bool hasMore,
  Failure? moreError,
  Failure? refreshError,
});

@riverpod
class MyIncidents extends _$MyIncidents {
  static const int _limit = 20;

  IncidentStatus? _filter;
  bool _loadingMore = false;
  bool _refreshing = false;
  bool _refreshPending = false;
  int _generation = 0;
  StreamSubscription<Incident>? _subscription;
  final List<Incident> _pendingEvents = [];

  @override
  Future<MyIncidentListState> build(IncidentStatus? status) async {
    _filter = status;
    final buildGeneration = ++_generation;
    _loadingMore = false;
    _refreshing = false;
    _refreshPending = false;
    _pendingEvents.clear();
    final userId = ref.watch(currentUserIdProvider);

    ref.onDispose(() {
      unawaited(_subscription?.cancel());
      _subscription = null;
    });

    if (userId == null) {
      return (
        items: const <Incident>[],
        page: 1,
        hasMore: false,
        moreError: null,
        refreshError: null,
      );
    }

    ref.listen(realtimeReconnectSignalProvider, (previous, next) {
      if (previous != next) unawaited(refresh());
    });

    _subscribe(userId);

    var first = await _fetchPage(1);
    if (!ref.mounted || buildGeneration != _generation) {
      return _emptyListState;
    }
    // An event arriving while the first request is in flight may refer to an
    // incident outside the page (or outside the active filter). A reconnect
    // can also happen before this response returns. Refetch page 1 after either
    // signal so the first visible state is current.
    while (_refreshPending || _pendingEvents.isNotEmpty) {
      _refreshPending = false;
      _pendingEvents.clear();
      first = await _fetchPage(1);
      if (!ref.mounted || buildGeneration != _generation) {
        return _emptyListState;
      }
    }
    return _stateFrom(first, const []);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || _loadingMore) return;
    _loadingMore = true;
    final generation = _generation;
    try {
      final result = await _fetchPage(current.page + 1);
      if (!ref.mounted || generation != _generation) return;
      final latest = state.value;
      if (latest == null) return;
      final merged = [
        ...latest.items,
        for (final item in result.items)
          if (!latest.items.any((existing) => existing.id == item.id)) item,
      ];
      state = AsyncData((
        items: merged,
        page: result.page,
        hasMore: merged.length < result.total,
        moreError: null,
        refreshError: latest.refreshError,
      ));
    } on Failure catch (failure) {
      if (!ref.mounted || generation != _generation) return;
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData((
        items: latest.items,
        page: latest.page,
        hasMore: latest.hasMore,
        moreError: failure,
        refreshError: latest.refreshError,
      ));
    } catch (error, stackTrace) {
      if (!ref.mounted || generation != _generation) return;
      final latest = state.value;
      if (latest == null) return;
      state = AsyncData((
        items: latest.items,
        page: latest.page,
        hasMore: latest.hasMore,
        moreError: UnexpectedFailure(cause: error, stackTrace: stackTrace),
        refreshError: latest.refreshError,
      ));
    } finally {
      if (generation == _generation) _loadingMore = false;
    }
  }

  /// Refetches page 1, keeping the loaded list on screen meanwhile.
  Future<void> refresh() async {
    if (_refreshing) {
      _refreshPending = true;
      return;
    }
    final current = state.value;
    if (current == null) {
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
          final result = await _fetchPage(1);
          if (!ref.mounted || generation != _generation) return;
          if (_refreshPending) continue;
          state = AsyncData(_stateFrom(result, const []));
          return;
        } on Failure catch (failure) {
          if (!ref.mounted || generation != _generation) return;
          if (_refreshPending) continue;
          final latest = state.value;
          if (latest == null) return;
          state = AsyncData((
            items: latest.items,
            page: latest.page,
            hasMore: latest.hasMore,
            moreError: latest.moreError,
            refreshError: failure,
          ));
          return;
        } catch (error, stackTrace) {
          if (!ref.mounted || generation != _generation) return;
          if (_refreshPending) continue;
          final latest = state.value;
          if (latest == null) return;
          state = AsyncData((
            items: latest.items,
            page: latest.page,
            hasMore: latest.hasMore,
            moreError: latest.moreError,
            refreshError: UnexpectedFailure(
              cause: error,
              stackTrace: stackTrace,
            ),
          ));
          return;
        }
      }
    } finally {
      if (generation == _generation) _refreshing = false;
    }
  }

  void _subscribe(int userId) {
    unawaited(_subscription?.cancel());
    final repository = ref.read(incidentRepositoryProvider);
    _subscription = repository
        .watchMyStatusUpdates(userId)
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
            // Malformed events must trigger the same refetch whether the
            // initial request is pending or the list is already visible.
            if (state.value == null && state.isLoading) {
              _refreshPending = true;
              return;
            }
            unawaited(refresh());
          },
        );
  }

  void _onEvent(Incident incident) {
    final current = state.value;
    if (current == null) {
      _pendingEvents.add(incident);
      return;
    }
    if (_refreshing) {
      _refreshPending = true;
      return;
    }
    final updated = _applyTo(current, incident);
    if (identical(updated, current)) {
      unawaited(refresh());
      return;
    }
    _generation++;
    state = AsyncData(updated);
  }

  /// Returns [current] itself when the event needs a refetch instead.
  MyIncidentListState _applyTo(MyIncidentListState current, Incident incident) {
    final index = current.items.indexWhere((item) => item.id == incident.id);
    if (index == -1) return current;
    if (_filter != null && incident.status != _filter) return current;
    final items = [...current.items];
    items[index] = incident;
    return (
      items: items,
      page: current.page,
      hasMore: current.hasMore,
      moreError: current.moreError,
      refreshError: current.refreshError,
    );
  }

  MyIncidentListState get _emptyListState => (
    items: const <Incident>[],
    page: 1,
    hasMore: false,
    moreError: null,
    refreshError: null,
  );

  MyIncidentListState _stateFrom(IncidentPage page, List<Incident> previous) {
    final items = [...previous, ...page.items];
    return (
      items: items,
      page: page.page,
      hasMore: items.length < page.total,
      moreError: null,
      refreshError: null,
    );
  }

  Future<IncidentPage> _fetchPage(int page) => ref
      .read(incidentRepositoryProvider)
      .getMine(page: page, limit: _limit, status: _filter);
}
