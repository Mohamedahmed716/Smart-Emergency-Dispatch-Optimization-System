import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/app/app.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_client_provider.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';
import 'package:smart_dispatch_mobile/features/auth/data/auth_providers.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/repositories/auth_repository.dart';

import '../core/realtime/fake_realtime_client.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class FakeTokenStore implements TokenStore {
  String? value;
  @override
  Future<void> clear() async => value = null;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> save(String token) async => value = token;
}

User _user(UserRole role) => User(
  id: 1,
  name: 'Test',
  email: 'test@example.com',
  role: role,
  createdAt: DateTime.utc(2026),
);

void main() {
  late MockAuthRepository repository;

  setUp(() {
    repository = MockAuthRepository();
    when(() => repository.clearLocalSession()).thenAnswer((_) async {});
  });

  testWidgets('launches into sign-in when no session is stored', (
    tester,
  ) async {
    when(() => repository.restoreSession()).thenAnswer((_) async => null);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
        child: const MainApp(),
      ),
    );
    expect(find.byKey(const Key('splash-restoring')), findsOneWidget);
    expect(find.text('Restoring your session...'), findsOneWidget);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sign-in-screen')), findsOneWidget);
  });

  testWidgets('restores a citizen session into the citizen home', (
    tester,
  ) async {
    when(() => repository.restoreSession())
        .thenAnswer((_) async => _user(UserRole.citizen));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
        child: const MainApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('citizen-home-screen')), findsOneWidget);
  });

  testWidgets('restores an operator session into the operator home', (
    tester,
  ) async {
    when(() => repository.restoreSession())
        .thenAnswer((_) async => _user(UserRole.operator));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
        child: const MainApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('operator-home-screen')), findsOneWidget);
  });

  testWidgets('offers retry when the backend cannot be reached', (
    tester,
  ) async {
    when(() => repository.restoreSession())
        .thenAnswer((_) async => throw const NoConnectionFailure());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
        child: const MainApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('splash-error')), findsOneWidget);
    expect(find.text('No internet connection available.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('starts realtime connection for a restored signed-in session', (
    tester,
  ) async {
    final tokenStore = FakeTokenStore()..value = 'jwt';
    final fakeClient = FakeRealtimeClient();
    when(() => repository.restoreSession())
        .thenAnswer((_) async => _user(UserRole.operator));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(repository),
          tokenStoreProvider.overrideWithValue(tokenStore),
          realtimeClientProvider.overrideWithValue(fakeClient),
        ],
        child: const MainApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump();

    expect(find.byKey(const Key('operator-home-screen')), findsOneWidget);
    expect(fakeClient.connectCalls, 1);
    expect(fakeClient.lastToken, 'jwt');
  });
}
