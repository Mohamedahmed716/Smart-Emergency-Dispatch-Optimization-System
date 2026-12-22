import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';

/// The assignment attached to an incident, once an operator is assigned.
final class IncidentAssignmentSummary {
  const IncidentAssignmentSummary({
    required this.assignmentId,
    required this.operatorId,
    required this.operatorName,
    required this.status,
    this.assignedAt,
    this.arrivedAt,
    this.resolvedAt,
  });

  final int assignmentId;
  final int operatorId;
  final String operatorName;
  final IncidentStatus status;
  final DateTime? assignedAt;
  final DateTime? arrivedAt;
  final DateTime? resolvedAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is IncidentAssignmentSummary &&
          assignmentId == other.assignmentId &&
          operatorId == other.operatorId &&
          operatorName == other.operatorName &&
          status == other.status &&
          assignedAt == other.assignedAt &&
          arrivedAt == other.arrivedAt &&
          resolvedAt == other.resolvedAt;

  @override
  int get hashCode => Object.hash(
    assignmentId,
    operatorId,
    operatorName,
    status,
    assignedAt,
    arrivedAt,
    resolvedAt,
  );
}
