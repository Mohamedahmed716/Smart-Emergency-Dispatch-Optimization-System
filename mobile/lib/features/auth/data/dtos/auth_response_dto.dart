import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:smart_dispatch_mobile/features/auth/data/dtos/user_dto.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';

part 'generated/auth_response_dto.freezed.dart';
part 'generated/auth_response_dto.g.dart';

@freezed
abstract class AuthResponseDto with _$AuthResponseDto {
  const AuthResponseDto._();

  const factory AuthResponseDto({
    required String token,
    required UserDto user,
  }) = _AuthResponseDto;

  factory AuthResponseDto.fromJson(Map<String, Object?> json) =>
      _$AuthResponseDtoFromJson(json);

  User toUser() => user.toEntity();
}
