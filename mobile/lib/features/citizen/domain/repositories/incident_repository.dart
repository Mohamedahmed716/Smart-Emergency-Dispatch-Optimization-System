import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_page.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';

abstract interface class IncidentRepository {
  /// Files a report and returns the incident as the server stored it.
  Future<Incident> report({
    required GeoPoint location,
    required Severity severity,
    required String description,
  });

  /// Lists the signed-in citizen's incidents, newest first.
  /// When [status] is set, only incidents in that status are returned.
  Future<IncidentPage> getMine({
    int page = 1,
    int limit = 20,
    IncidentStatus? status,
  });

  /// Returns one incident the caller may access, as the server sees it now.
  Future<Incident> getById(int id);

  /// Streams status updates for the signed-in citizen's incidents.
  Stream<Incident> watchMyStatusUpdates(int citizenId);

  /// Streams status updates for one accessible incident.
  Stream<Incident> watchStatusUpdates(int incidentId);
}
