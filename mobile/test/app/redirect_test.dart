import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/app/redirect.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/session_state.dart';

User _user(UserRole role) => User(
  id: 1,
  name: 'Test',
  email: 'test@example.com',
  role: role,
  createdAt: DateTime.utc(2026),
);

void main() {
  test('routes every session state to the right place', () {
    final cases = <({SessionState state, String location, String? expected})>[
      (
        state: const SessionState.restoring(),
        location: '/citizen',
        expected: '/splash',
      ),
      (
        state: const SessionState.restoring(),
        location: '/splash',
        expected: null,
      ),
      (
        state: const SessionState.restoreFailed(UnexpectedFailure()),
        location: '/sign-in',
        expected: '/splash',
      ),
      (
        state: const SessionState.signedOut(),
        location: '/citizen',
        expected: '/sign-in',
      ),
      (
        state: const SessionState.signedOut(),
        location: '/sign-in',
        expected: null,
      ),
      (
        state: const SessionState.signedOut(),
        location: '/sign-up',
        expected: null,
      ),
      (
        state: const SessionState.restoring(),
        location: '/sign-up',
        expected: '/splash',
      ),
      (
        state: SessionState.signedIn(_user(UserRole.citizen)),
        location: '/splash',
        expected: '/citizen',
      ),
      (
        state: SessionState.signedIn(_user(UserRole.citizen)),
        location: '/operator',
        expected: '/citizen',
      ),
      (
        state: SessionState.signedIn(_user(UserRole.citizen)),
        location: '/citizen',
        expected: null,
      ),
      (
        state: SessionState.signedIn(_user(UserRole.citizen)),
        location: '/citizen/report',
        expected: null,
      ),
      (
        state: SessionState.signedIn(_user(UserRole.citizen)),
        location: '/citizen/incidents/5',
        expected: null,
      ),
      (
        state: SessionState.signedIn(_user(UserRole.operator)),
        location: '/citizen/report',
        expected: '/operator',
      ),
      (
        state: const SessionState.signedOut(),
        location: '/citizen/report',
        expected: '/sign-in',
      ),
      (
        state: const SessionState.restoring(),
        location: '/citizen/report',
        expected: '/splash',
      ),
      (
        state: SessionState.signedIn(_user(UserRole.citizen)),
        location: '/operator/missions/2',
        expected: '/citizen',
      ),
      (
        state: SessionState.signedIn(_user(UserRole.citizen)),
        location: '/sign-up',
        expected: '/citizen',
      ),
      (
        state: SessionState.signedIn(_user(UserRole.operator)),
        location: '/citizen',
        expected: '/operator',
      ),
      (
        state: SessionState.signedIn(_user(UserRole.operator)),
        location: '/operator',
        expected: null,
      ),
      (
        state: SessionState.signedIn(_user(UserRole.operator)),
        location: '/operator/missions/2',
        expected: null,
      ),
      (
        state: SessionState.signedIn(_user(UserRole.operator)),
        location: '/operator/mission',
        expected: null,
      ),
      (
        state: SessionState.signedIn(_user(UserRole.citizen)),
        location: '/operator/mission',
        expected: '/citizen',
      ),
      (
        state: const SessionState.signedOut(),
        location: '/operator/mission',
        expected: '/sign-in',
      ),
      (
        state: SessionState.signedIn(_user(UserRole.operator)),
        location: '/citizen/incidents/5',
        expected: '/operator',
      ),
      (
        state: SessionState.signedIn(_user(UserRole.operator)),
        location: '/sign-up',
        expected: '/operator',
      ),
      (
        state: const SessionState.unsupportedRole(),
        location: '/citizen',
        expected: '/unsupported-role',
      ),
      (
        state: const SessionState.unsupportedRole(),
        location: '/sign-up',
        expected: '/unsupported-role',
      ),
      (
        state: SessionState.signedIn(_user(UserRole.admin)),
        location: '/citizen',
        expected: '/unsupported-role',
      ),
    ];

    for (final testCase in cases) {
      expect(
        resolveRedirect(testCase.state, testCase.location),
        testCase.expected,
        reason: '${testCase.state.runtimeType} at ${testCase.location}',
      );
    }
  });
}
