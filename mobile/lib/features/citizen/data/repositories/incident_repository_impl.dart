import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/error/guard_request.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/data_sources/incident_realtime_data_source.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/data_sources/incident_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_page.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/repositories/incident_repository.dart';

final class IncidentRepositoryImpl implements IncidentRepository {
  const IncidentRepositoryImpl(this._remote, this._realtime);

  final IncidentRemoteDataSource _remote;
  final IncidentRealtimeDataSource _realtime;

  @override
  Future<Incident> report({
    required GeoPoint location,
    required Severity severity,
    required String description,
  }) => guardRequest(() async {
    final dto = await _remote.report(
      lat: location.latitude,
      lng: location.longitude,
      severity: severity.value,
      description: description,
    );
    return dto.toEntity();
  });

  @override
  Future<IncidentPage> getMine({
    int page = 1,
    int limit = 20,
    IncidentStatus? status,
  }) => guardRequest(() async {
    final dto = await _remote.getMine(
      page: page,
      limit: limit,
      status: status == null ? null : _statusParam(status),
    );
    return dto.toEntity();
  });

  @override
  Future<Incident> getById(int id) => guardRequest(() async {
    final dto = await _remote.getById(id);
    return dto.toEntity();
  });

  @override
  Stream<Incident> watchMyStatusUpdates(int citizenId) =>
      _realtime.statusUpdates('/topic/citizen.$citizenId');

  @override
  Stream<Incident> watchStatusUpdates(int incidentId) =>
      _realtime.statusUpdates('/topic/incident.$incidentId');

  String _statusParam(IncidentStatus status) => switch (status) {
    IncidentStatus.pending => 'pending',
    IncidentStatus.assigned => 'assigned',
    IncidentStatus.arrived => 'arrived',
    IncidentStatus.resolved => 'resolved',
  };
}
