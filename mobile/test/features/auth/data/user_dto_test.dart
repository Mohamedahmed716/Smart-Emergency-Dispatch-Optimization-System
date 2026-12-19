import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/features/auth/data/dtos/user_dto.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';

void main() {
  test('maps the backend user shape and ignores unknown fields', () {
    final dto = UserDto.fromJson({
      'id': 7,
      'name': 'Sara',
      'email': 'sara@test.com',
      'role': 'operator',
      'createdAt': '2026-12-18T10:00:00.000Z',
      'newServerField': 'ignored',
    });

    final user = dto.toEntity();

    expect(user.id, 7);
    expect(user.name, 'Sara');
    expect(user.email, 'sara@test.com');
    expect(user.role, UserRole.operator);
    expect(
      user.createdAt,
      DateTime.parse('2026-12-18T10:00:00.000Z').toLocal(),
    );
  });

  test('rejects an unknown role as a serialization problem', () {
    final dto = UserDto.fromJson({
      'id': 1,
      'name': 'Unknown',
      'email': 'unknown@test.com',
      'role': 'dispatcher',
      'createdAt': '2026-12-18T10:00:00.000Z',
    });

    expect(dto.toEntity, throwsFormatException);
  });
}
