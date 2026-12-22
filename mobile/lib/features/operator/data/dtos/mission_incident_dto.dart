import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/incident_status.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/mission_incident.dart';

part 'generated/mission_incident_dto.freezed.dart';
part 'generated/mission_incident_dto.g.dart';

@freezed
abstract class MissionIncidentDto with _$MissionIncidentDto {
  const MissionIncidentDto._();

  const factory MissionIncidentDto({
    required int id,
    required int citizenId,
    required double lat,
    required double lng,
    required int severity,
    required String description,
    required String status,
    required DateTime createdAt,
  }) = _MissionIncidentDto;

  factory MissionIncidentDto.fromJson(Map<String, Object?> json) =>
      _$MissionIncidentDtoFromJson(json);

  MissionIncident toEntity() => MissionIncident(
    id: id,
    location: GeoPoint(latitude: lat, longitude: lng),
    severity: Severity(severity),
    description: description,
    status:
        parseIncidentStatus(status) ??
        (throw FormatException('Unknown incident status: $status')),
    createdAt: createdAt.toLocal(),
  );
}
