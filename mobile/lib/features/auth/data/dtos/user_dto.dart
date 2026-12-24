import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';

part 'generated/user_dto.freezed.dart';
part 'generated/user_dto.g.dart';

@freezed
abstract class UserDto with _$UserDto {
  const UserDto._();

  const factory UserDto({
    required int id,
    required String name,
    required String email,
    required String role,
    required DateTime createdAt,
  }) = _UserDto;

  factory UserDto.fromJson(Map<String, Object?> json) =>
      _$UserDtoFromJson(json);

  User toEntity() => User(
    id: id,
    name: name,
    email: email,
    role:
        _parseRole(role) ?? (throw FormatException('Unknown user role: $role')),
    createdAt: createdAt.toLocal(),
  );
}

/// Keeps the backend's role strings in the data layer.
UserRole? _parseRole(String value) => switch (value) {
  'citizen' => UserRole.citizen,
  'operator' => UserRole.operator,
  'admin' => UserRole.admin,
  _ => null,
};
