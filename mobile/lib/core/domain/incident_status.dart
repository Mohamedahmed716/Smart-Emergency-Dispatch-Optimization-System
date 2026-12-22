/// Backend incident lifecycle states.
enum IncidentStatus { pending, assigned, arrived, resolved }

/// Maps a backend status string to [IncidentStatus], or null when the
/// string is not a known incident status.
IncidentStatus? parseIncidentStatus(String value) => switch (value) {
  'pending' => IncidentStatus.pending,
  'assigned' => IncidentStatus.assigned,
  'arrived' => IncidentStatus.arrived,
  'resolved' => IncidentStatus.resolved,
  _ => null,
};
