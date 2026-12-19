/// A realtime message delivered to a feature subscription.
final class RealtimeEvent {
  const RealtimeEvent({
    required this.name,
    required this.timestamp,
    required this.data,
  });

  /// Server event name, e.g. `assignment:created`.
  final String name;

  final DateTime timestamp;

  /// Raw payload; feature data sources map this into DTOs.
  final Map<String, Object?> data;
}
