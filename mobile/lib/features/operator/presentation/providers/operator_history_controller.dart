import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_reconnect_signal.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:smart_dispatch_mobile/features/operator/data/operator_providers.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_page.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_status.dart';

part 'generated/operator_history_controller.g.dart';

/// The signed-in operator's resolved-assignment history, newest first.
/// Refetches after reconnects, since events are not replayed.
@riverpod
class OperatorHistory extends _$OperatorHistory {
  static const int _limit = 20;

  @override
  Future<AssignmentPage> build() async {
    final userId = ref.watch(currentUserIdProvider);
    ref.listen(realtimeReconnectSignalProvider, (previous, next) {
      if (previous != next) unawaitedRefresh();
    });
    if (userId == null) {
      return const AssignmentPage(items: [], page: 1, limit: _limit, total: 0);
    }
    return _fetch();
  }

  /// Refetches page 1, keeping the loaded list on screen on failure.
  Future<void> refresh() async {
    try {
      final page = await _fetch();
      if (!ref.mounted) return;
      state = AsyncData(page);
    } catch (error, stackTrace) {
      if (!ref.mounted || state.hasValue) return;
      state = AsyncError(error, stackTrace);
    }
  }

  void unawaitedRefresh() {
    // Fire-and-forget reconnect refetch; failures surface via state.
    unawaited(refresh());
  }

  Future<AssignmentPage> _fetch() => ref
      .read(assignmentRepositoryProvider)
      .getMine(page: 1, limit: _limit, status: AssignmentStatus.resolved);
}
