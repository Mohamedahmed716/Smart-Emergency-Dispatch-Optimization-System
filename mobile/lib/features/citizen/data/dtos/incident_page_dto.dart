import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/dtos/incident_dto.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_page.dart';

part 'generated/incident_page_dto.freezed.dart';
part 'generated/incident_page_dto.g.dart';

@freezed
abstract class IncidentPageDto with _$IncidentPageDto {
  const IncidentPageDto._();

  const factory IncidentPageDto({
    required List<IncidentDto> items,
    required int page,
    required int limit,
    required int total,
  }) = _IncidentPageDto;

  factory IncidentPageDto.fromJson(Map<String, Object?> json) =>
      _$IncidentPageDtoFromJson(json);

  IncidentPage toEntity() => IncidentPage(
    items: [for (final item in items) item.toEntity()],
    page: page,
    limit: limit,
    total: total,
  );
}
