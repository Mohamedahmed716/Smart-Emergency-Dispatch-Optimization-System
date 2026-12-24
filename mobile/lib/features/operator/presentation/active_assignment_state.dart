import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';

/// Active-assignment state for the operator.
///
/// [assignment] is null while idle (signed out, or the server answered
/// 204). [refreshFailure] is a failed silent refetch; the last known
/// assignment stays visible meanwhile.
final class ActiveAssignmentState {
  const ActiveAssignmentState({this.assignment, this.refreshFailure});

  final Assignment? assignment;
  final Failure? refreshFailure;

  ActiveAssignmentState copyWith({
    Assignment? assignment,
    Failure? refreshFailure,
    bool clearRefreshFailure = false,
  }) => ActiveAssignmentState(
    assignment: assignment ?? this.assignment,
    refreshFailure: clearRefreshFailure
        ? null
        : refreshFailure ?? this.refreshFailure,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActiveAssignmentState &&
          assignment == other.assignment &&
          refreshFailure == other.refreshFailure;

  @override
  int get hashCode => Object.hash(assignment, refreshFailure);
}
