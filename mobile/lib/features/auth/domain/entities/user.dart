import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';

final class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.createdAt,
  });

  final int id;
  final String name;
  final String email;
  final UserRole role;
  final DateTime createdAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is User &&
          id == other.id &&
          name == other.name &&
          email == other.email &&
          role == other.role &&
          createdAt == other.createdAt;

  @override
  int get hashCode => Object.hash(id, name, email, role, createdAt);
}
