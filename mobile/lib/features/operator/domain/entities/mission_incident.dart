import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/incident_status.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';

/// The incident attached to an assignment, as the assignment payload
/// carries it. This is intentionally not the citizen `Incident` entity:
/// the assignment shape has fewer fields.
final class MissionIncident {
  const MissionIncident({
    required this.id,
    required this.location,
    required this.severity,
    required this.description,
    required this.status,
    required this.createdAt,
  });

  final int id;
  final GeoPoint location;
  final Severity severity;
  final String description;
  final IncidentStatus status;
  final DateTime createdAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MissionIncident &&
          id == other.id &&
          location == other.location &&
          severity == other.severity &&
          description == other.description &&
          status == other.status &&
          createdAt == other.createdAt;

  @override
  int get hashCode =>
      Object.hash(id, location, severity, description, status, createdAt);
}
