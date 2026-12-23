import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/features/auth/data/auth_providers.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_controller.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_expired_notice.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/routes/auth_routes.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/screens/sign_in_screen.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/session_state.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

User _user([UserRole role = UserRole.citizen]) => User(
  id: 1,
  name: 'Test',
  email: 'test@example.com',
  role: role,
  createdAt: DateTime.utc(2026),
);

Future<void> pumpApp(WidgetTester tester, MockAuthRepository repository) =>
    tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: GoRouter(
            initialLocation: '/sign-in',
            routes: [$signInRoute, $signUpRoute],
          ),
        ),
      ),
    );

void main() {
  late MockAuthRepository repository;

  setUp(() {
    repository = MockAuthRepository();
    when(() => repository.clearLocalSession()).thenAnswer((_) async {});
    when(() => repository.restoreSession()).thenAnswer((_) async => null);
  });

  testWidgets('shows validation errors and does not submit invalid input', (
    tester,
  ) async {
    await pumpApp(tester, repository);

    await tester.tap(find.byKey(const Key('sign-in-submit')));
    await tester.pump();

    expect(find.text('This field is required.'), findsNWidgets(2));
    verifyNever(
      () => repository.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );
  });

  testWidgets('submits valid credentials and signs in', (tester) async {
    when(
      () => repository.signIn(email: 'test@example.com', password: 'secret12'),
    ).thenAnswer((_) async => _user());

    await pumpApp(tester, repository);
    await tester.pump();

    await tester.enterText(
      find.byKey(const Key('sign-in-email-field')),
      'test@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('sign-in-password-field')),
      'secret12',
    );
    await tester.tap(find.byKey(const Key('sign-in-submit')));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(SignInScreen)),
    );
    expect(container.read(sessionControllerProvider), isA<SessionSignedIn>());
    final passwordField = tester.widget<TextFormField>(
      find.byKey(const Key('sign-in-password-field')),
    );
    expect(passwordField.controller?.text, isEmpty);
  });

  testWidgets(
    'shows invalid-credentials error, keeps session signed out, and keeps password for retry',
    (tester) async {
      when(
        () =>
            repository.signIn(email: 'test@example.com', password: 'wrongpass'),
      ).thenAnswer((_) async => throw const InvalidCredentialsFailure());

      await pumpApp(tester, repository);
      await tester.pump();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SignInScreen)),
      );
      container.read(sessionControllerProvider); // trigger build/bootstrap
      await tester.pump();
      await tester.pump();
      // Session is signed out before the attempt.
      expect(
        container.read(sessionControllerProvider),
        isA<SessionSignedOut>(),
      );

      await tester.enterText(
        find.byKey(const Key('sign-in-email-field')),
        'test@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('sign-in-password-field')),
        'wrongpass',
      );
      await tester.tap(find.byKey(const Key('sign-in-submit')));
      await tester.pump();
      await tester.pump();

      expect(find.text('Invalid email or password.'), findsOneWidget);
      final passwordField = tester.widget<TextFormField>(
        find.byKey(const Key('sign-in-password-field')),
      );
      expect(passwordField.controller?.text, 'wrongpass');

      // Wrong password must not sign the user in or trigger sign-out/expiry.
      expect(
        container.read(sessionControllerProvider),
        isA<SessionSignedOut>(),
      );
      verifyNever(() => repository.signOut());
    },
  );

  testWidgets('keeps the password when the account role is unsupported', (
    tester,
  ) async {
    when(
      () => repository.signIn(email: 'test@example.com', password: 'secret12'),
    ).thenAnswer((_) async => _user(UserRole.admin));

    await pumpApp(tester, repository);
    await tester.pump();

    await tester.enterText(
      find.byKey(const Key('sign-in-email-field')),
      'test@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('sign-in-password-field')),
      'secret12',
    );
    await tester.tap(find.byKey(const Key('sign-in-submit')));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(SignInScreen)),
    );
    expect(
      container.read(sessionControllerProvider),
      isA<SessionUnsupportedRole>(),
    );
    final passwordField = tester.widget<TextFormField>(
      find.byKey(const Key('sign-in-password-field')),
    );
    expect(passwordField.controller?.text, 'secret12');
  });

  testWidgets('shows the session-expired banner after expiry', (tester) async {
    await pumpApp(tester, repository);
    await tester.pump();

    expect(find.text('Session expired. Sign in again.'), findsNothing);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(SignInScreen)),
    );
    container.read(sessionExpiredNoticeProvider.notifier).markExpired();
    await tester.pump();

    expect(find.text('Session expired. Sign in again.'), findsOneWidget);
  });

  testWidgets('navigates to sign up', (tester) async {
    await pumpApp(tester, repository);

    await tester.tap(find.byKey(const Key('sign-in-go-to-sign-up')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sign-up-screen')), findsOneWidget);
  });
}
