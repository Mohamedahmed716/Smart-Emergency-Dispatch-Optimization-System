import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/operator_status_parser.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator.dart';

part 'generated/operator_dto.freezed.dart';
part 'generated/operator_dto.g.dart';

@freezed
abstract class OperatorDto with _$OperatorDto {
  const OperatorDto._();

  const factory OperatorDto({
    required int userId,
    required String name,
    required String email,
    required String status,
    double? lat,
    double? lng,
    DateTime? updatedAt,
    int? activeAssignmentId,
    int? activeIncidentId,
  }) = _OperatorDto;

  factory OperatorDto.fromJson(Map<String, Object?> json) =>
      _$OperatorDtoFromJson(json);

  Operator toEntity() {
    final lat = this.lat;
    final lng = this.lng;
    final GeoPoint? location;
    if (lat == null && lng == null) {
      location = null;
    } else if (lat != null && lng != null) {
      location = GeoPoint(latitude: lat, longitude: lng);
    } else {
      throw FormatException('Operator location is incomplete: ($lat, $lng)');
    }
    return Operator(
      id: userId,
      name: name,
      email: email,
      status:
          parseOperatorStatus(status) ??
          (throw FormatException('Unknown operator status: $status')),
      location: location,
      activeAssignmentId: activeAssignmentId,
      activeIncidentId: activeIncidentId,
    );
  }
}
