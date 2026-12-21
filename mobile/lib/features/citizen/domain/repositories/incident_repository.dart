import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_page.dart';

abstract interface class IncidentRepository {
  /// Files a report and returns the incident as the server stored it.
  Future<Incident> report({
    required GeoPoint location,
    required Severity severity,
    required String description,
  });

  /// Lists the signed-in citizen's incidents, newest first.
  Future<IncidentPage> getMine({int page = 1, int limit = 20});
}
