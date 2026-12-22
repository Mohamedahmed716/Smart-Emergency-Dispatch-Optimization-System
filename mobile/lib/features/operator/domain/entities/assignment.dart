import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_status.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/mission_incident.dart';

/// A server-side dispatch of one operator to one incident.
final class Assignment {
  const Assignment({
    required this.id,
    required this.incidentId,
    required this.operatorId,
    required this.operatorName,
    required this.status,
    required this.incident,
    this.assignedAt,
    this.arrivedAt,
    this.resolvedAt,
  });

  final int id;
  final int incidentId;
  final int operatorId;
  final String operatorName;
  final AssignmentStatus status;
  final MissionIncident incident;
  final DateTime? assignedAt;
  final DateTime? arrivedAt;
  final DateTime? resolvedAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Assignment &&
          id == other.id &&
          incidentId == other.incidentId &&
          operatorId == other.operatorId &&
          operatorName == other.operatorName &&
          status == other.status &&
          incident == other.incident &&
          assignedAt == other.assignedAt &&
          arrivedAt == other.arrivedAt &&
          resolvedAt == other.resolvedAt;

  @override
  int get hashCode => Object.hash(
    id,
    incidentId,
    operatorId,
    operatorName,
    status,
    incident,
    assignedAt,
    arrivedAt,
    resolvedAt,
  );
}
