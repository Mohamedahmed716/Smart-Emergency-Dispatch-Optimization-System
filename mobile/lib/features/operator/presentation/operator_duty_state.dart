import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator.dart';

/// Duty state for the operator home screen.
///
/// [operator] is null only while signed out. [actionFailure] is a failed
/// duty change (including the 409 busy conflict, after which [operator]
/// holds the refetched server state). [locationBlockedFailure] explains
/// why going on duty was refused before any request was sent.
final class OperatorDutyState {
  const OperatorDutyState({
    required this.operator,
    this.isUpdating = false,
    this.actionFailure,
    this.locationBlockedFailure,
  });

  final Operator? operator;
  final bool isUpdating;
  final Failure? actionFailure;
  final Failure? locationBlockedFailure;

  OperatorDutyState copyWith({
    Operator? operator,
    bool? isUpdating,
    Failure? actionFailure,
    Failure? locationBlockedFailure,
    bool clearActionFailure = false,
    bool clearLocationBlockedFailure = false,
  }) => OperatorDutyState(
    operator: operator ?? this.operator,
    isUpdating: isUpdating ?? this.isUpdating,
    actionFailure: clearActionFailure
        ? null
        : actionFailure ?? this.actionFailure,
    locationBlockedFailure: clearLocationBlockedFailure
        ? null
        : locationBlockedFailure ?? this.locationBlockedFailure,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OperatorDutyState &&
          operator == other.operator &&
          isUpdating == other.isUpdating &&
          actionFailure == other.actionFailure &&
          locationBlockedFailure == other.locationBlockedFailure;

  @override
  int get hashCode =>
      Object.hash(operator, isUpdating, actionFailure, locationBlockedFailure);
}
