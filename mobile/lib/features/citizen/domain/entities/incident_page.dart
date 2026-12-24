import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';

/// One page of the citizen's incidents, newest first.
final class IncidentPage {
  const IncidentPage({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  final List<Incident> items;
  final int page;
  final int limit;
  final int total;
}
