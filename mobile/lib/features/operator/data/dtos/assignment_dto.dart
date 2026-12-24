import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/assignment_status_parser.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/mission_incident_dto.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';

part 'generated/assignment_dto.freezed.dart';
part 'generated/assignment_dto.g.dart';

@freezed
abstract class AssignmentDto with _$AssignmentDto {
  const AssignmentDto._();

  const factory AssignmentDto({
    required int id,
    required int incidentId,
    required int operatorId,
    required String operatorName,
    required String status,
    DateTime? assignedAt,
    DateTime? arrivedAt,
    DateTime? resolvedAt,
    required MissionIncidentDto incident,
  }) = _AssignmentDto;

  factory AssignmentDto.fromJson(Map<String, Object?> json) =>
      _$AssignmentDtoFromJson(json);

  Assignment toEntity() => Assignment(
    id: id,
    incidentId: incidentId,
    operatorId: operatorId,
    operatorName: operatorName,
    status:
        parseAssignmentStatus(status) ??
        (throw FormatException('Unknown assignment status: $status')),
    assignedAt: assignedAt?.toLocal(),
    arrivedAt: arrivedAt?.toLocal(),
    resolvedAt: resolvedAt?.toLocal(),
    incident: incident.toEntity(),
  );
}
