import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/dtos/incident_assignment_summary_dto.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/dtos/incident_status_parser.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';

part 'generated/incident_dto.freezed.dart';
part 'generated/incident_dto.g.dart';

@freezed
abstract class IncidentDto with _$IncidentDto {
  const IncidentDto._();

  const factory IncidentDto({
    required int id,
    required double lat,
    required double lng,
    required int severity,
    required String description,
    required String status,
    required DateTime createdAt,
    DateTime? assignedAt,
    DateTime? arrivedAt,
    DateTime? resolvedAt,
    IncidentAssignmentSummaryDto? assignment,
  }) = _IncidentDto;

  factory IncidentDto.fromJson(Map<String, Object?> json) =>
      _$IncidentDtoFromJson(json);

  Incident toEntity() => Incident(
    id: id,
    location: GeoPoint(latitude: lat, longitude: lng),
    severity: Severity(severity),
    description: description,
    status:
        parseIncidentStatus(status) ??
        (throw FormatException('Unknown incident status: $status')),
    createdAt: createdAt.toLocal(),
    assignedAt: assignedAt?.toLocal(),
    arrivedAt: arrivedAt?.toLocal(),
    resolvedAt: resolvedAt?.toLocal(),
    assignment: assignment?.toEntity(),
  );
}
