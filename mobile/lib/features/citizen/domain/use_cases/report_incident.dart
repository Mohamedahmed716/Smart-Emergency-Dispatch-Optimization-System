import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/repositories/incident_repository.dart';

/// Validates the report draft and sends it with the location shown on screen.
final class ReportIncident {
  const ReportIncident(this._incidents);

  static const int maxDescriptionLength = 500;

  final IncidentRepository _incidents;

  Future<Incident> call({
    required GeoPoint location,
    required Severity severity,
    required String description,
  }) async {
    final trimmed = description.trim();
    if (trimmed.isEmpty || trimmed.length > maxDescriptionLength) {
      throw const ValidationFailure();
    }
    return _incidents.report(
      location: location,
      severity: severity,
      description: trimmed,
    );
  }
}
