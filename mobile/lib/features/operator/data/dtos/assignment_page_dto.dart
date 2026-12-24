import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/assignment_dto.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_page.dart';

part 'generated/assignment_page_dto.freezed.dart';
part 'generated/assignment_page_dto.g.dart';

@freezed
abstract class AssignmentPageDto with _$AssignmentPageDto {
  const AssignmentPageDto._();

  const factory AssignmentPageDto({
    required List<AssignmentDto> items,
    required int page,
    required int limit,
    required int total,
  }) = _AssignmentPageDto;

  factory AssignmentPageDto.fromJson(Map<String, Object?> json) =>
      _$AssignmentPageDtoFromJson(json);

  AssignmentPage toEntity() => AssignmentPage(
    items: [for (final item in items) item.toEntity()],
    page: page,
    limit: limit,
    total: total,
  );
}
