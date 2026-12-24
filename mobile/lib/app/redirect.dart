import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/session_state.dart';

/// Pure navigation decision; the router calls it on every redirect.
String? resolveRedirect(SessionState session, String location) {
  if (kDebugMode && location == '/dev/gallery') return null;
  return switch (session) {
    SessionRestoring() ||
    SessionRestoreFailed() => location == '/splash' ? null : '/splash',
    SessionSignedOut() => _signedOutRedirect(location),
    SessionUnsupportedRole() =>
      location == '/unsupported-role' ? null : '/unsupported-role',
    SessionSignedIn(:final user) => _signedInRedirect(user.role, location),
  };
}

bool _matches(String location, String base) =>
    location == base || location.startsWith('$base/');

String? _signedOutRedirect(String location) {
  if (location == '/sign-in' || location == '/sign-up') return null;
  return '/sign-in';
}

String? _signedInRedirect(UserRole role, String location) {
  final home = _homeFor(role);
  if (location == '/splash' ||
      location == '/sign-in' ||
      location == '/sign-up' ||
      location == '/unsupported-role') {
    return home;
  }
  if (_matches(location, '/citizen') && role != UserRole.citizen) return home;
  if (_matches(location, '/operator') && role != UserRole.operator) return home;
  return null;
}

String _homeFor(UserRole role) => switch (role) {
  UserRole.citizen => '/citizen',
  UserRole.operator => '/operator',
  UserRole.admin => '/unsupported-role',
};
