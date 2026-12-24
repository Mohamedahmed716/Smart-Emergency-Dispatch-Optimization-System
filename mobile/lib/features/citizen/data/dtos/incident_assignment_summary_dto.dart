import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:smart_dispatch_mobile/core/domain/incident_status.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_assignment_summary.dart';

part 'generated/incident_assignment_summary_dto.freezed.dart';
part 'generated/incident_assignment_summary_dto.g.dart';

@freezed
abstract class IncidentAssignmentSummaryDto
    with _$IncidentAssignmentSummaryDto {
  const IncidentAssignmentSummaryDto._();

  const factory IncidentAssignmentSummaryDto({
    required int assignmentId,
    required int operatorId,
    required String operatorName,
    required String status,
    DateTime? assignedAt,
    DateTime? arrivedAt,
    DateTime? resolvedAt,
  }) = _IncidentAssignmentSummaryDto;

  factory IncidentAssignmentSummaryDto.fromJson(Map<String, Object?> json) =>
      _$IncidentAssignmentSummaryDtoFromJson(json);

  IncidentAssignmentSummary toEntity() => IncidentAssignmentSummary(
    assignmentId: assignmentId,
    operatorId: operatorId,
    operatorName: operatorName,
    status:
        parseIncidentStatus(status) ??
        (throw FormatException('Unknown assignment status: $status')),
    assignedAt: assignedAt?.toLocal(),
    arrivedAt: arrivedAt?.toLocal(),
    resolvedAt: resolvedAt?.toLocal(),
  );
}
