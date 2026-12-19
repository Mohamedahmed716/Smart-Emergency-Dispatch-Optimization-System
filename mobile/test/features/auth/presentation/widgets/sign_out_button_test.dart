import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/features/auth/data/auth_providers.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_controller.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/session_state.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/widgets/sign_out_button.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

User _user() => User(
  id: 1,
  name: 'Test',
  email: 'test@example.com',
  role: UserRole.citizen,
  createdAt: DateTime.utc(2026),
);

void main() {
  testWidgets('signs the user out when tapped', (tester) async {
    final repository = MockAuthRepository();
    when(() => repository.clearLocalSession()).thenAnswer((_) async {});
    when(() => repository.restoreSession()).thenAnswer((_) async => _user());
    when(() => repository.signOut()).thenAnswer((_) async {});

    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final session = container.listen(sessionControllerProvider, (_, _) {});

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: SignOutButton()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(session.read(), isA<SessionSignedIn>());

    await tester.tap(find.byKey(const Key('sign-out-button')));
    await tester.pumpAndSettle();

    expect(session.read(), isA<SessionSignedOut>());
    verify(() => repository.signOut()).called(1);
    verify(() => repository.clearLocalSession()).called(1);
  });
}
