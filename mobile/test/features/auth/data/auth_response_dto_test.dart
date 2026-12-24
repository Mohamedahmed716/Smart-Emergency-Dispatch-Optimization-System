import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:smart_dispatch_mobile/features/auth/data/dtos/auth_response_dto.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';

void main() {
  test('parses auth response and maps the user', () {
    final dto = AuthResponseDto.fromJson({
      'token': 'jwt-token',
      'user': {
        'id': 7,
        'name': 'Sara',
        'email': 'sara@test.com',
        'role': 'citizen',
        'createdAt': '2026-12-18T10:00:00.000Z',
        'newServerField': 'ignored',
      },
    });

    final user = dto.toUser();

    expect(dto.token, 'jwt-token');
    expect(user.id, 7);
    expect(user.role, UserRole.citizen);
  });

  test('throws when token is missing', () {
    expect(
      () => AuthResponseDto.fromJson({'user': <String, Object?>{}}),
      throwsA(isA<CheckedFromJsonException>()),
    );
  });

  test('throws when user is missing', () {
    expect(
      () => AuthResponseDto.fromJson({'token': 'jwt-token'}),
      throwsA(isA<CheckedFromJsonException>()),
    );
  });

  test('throws when token has the wrong type', () {
    expect(
      () =>
          AuthResponseDto.fromJson({'token': 42, 'user': <String, Object?>{}}),
      throwsA(isA<CheckedFromJsonException>()),
    );
  });

  test('throws when required user fields are missing', () {
    expect(
      () => AuthResponseDto.fromJson({
        'token': 'jwt-token',
        'user': {'id': 1},
      }),
      throwsA(isA<CheckedFromJsonException>()),
    );
  });
}
