import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_assignment_summary.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';

final class Incident {
  const Incident({
    required this.id,
    required this.location,
    required this.severity,
    required this.description,
    required this.status,
    required this.createdAt,
    this.assignedAt,
    this.arrivedAt,
    this.resolvedAt,
    this.assignment,
  });

  final int id;
  final GeoPoint location;
  final Severity severity;
  final String description;
  final IncidentStatus status;
  final DateTime createdAt;
  final DateTime? assignedAt;
  final DateTime? arrivedAt;
  final DateTime? resolvedAt;
  final IncidentAssignmentSummary? assignment;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Incident &&
          id == other.id &&
          location == other.location &&
          severity == other.severity &&
          description == other.description &&
          status == other.status &&
          createdAt == other.createdAt &&
          assignedAt == other.assignedAt &&
          arrivedAt == other.arrivedAt &&
          resolvedAt == other.resolvedAt &&
          assignment == other.assignment;

  @override
  int get hashCode => Object.hash(
    id,
    location,
    severity,
    description,
    status,
    createdAt,
    assignedAt,
    arrivedAt,
    resolvedAt,
    assignment,
  );
}
