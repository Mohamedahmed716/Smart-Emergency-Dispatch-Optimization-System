import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';

/// Keeps the backend's status strings in the data layer.
IncidentStatus? parseIncidentStatus(String value) => switch (value) {
  'pending' => IncidentStatus.pending,
  'assigned' => IncidentStatus.assigned,
  'arrived' => IncidentStatus.arrived,
  'resolved' => IncidentStatus.resolved,
  _ => null,
};
