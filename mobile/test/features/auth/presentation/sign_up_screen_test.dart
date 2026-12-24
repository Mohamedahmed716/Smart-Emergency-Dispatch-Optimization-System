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
import 'package:smart_dispatch_mobile/features/auth/presentation/routes/auth_routes.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/screens/sign_up_screen.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/session_state.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

User _user(UserRole role) => User(
  id: 2,
  name: 'Test',
  email: 'test@example.com',
  role: role,
  createdAt: DateTime.utc(2026),
);

Future<void> pumpApp(WidgetTester tester, MockAuthRepository repository) async {
  // The Register board is 844 high; give the surface room for the
  // role cards plus three fields so taps land on screen.
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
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
          initialLocation: '/sign-up',
          routes: [$signInRoute, $signUpRoute],
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(UserRole.citizen);
  });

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
    await tester.pump();

    await tester.tap(find.byKey(const Key('sign-up-submit')));
    await tester.pump();

    expect(find.text('This field is required.'), findsNWidgets(3));
    verifyNever(
      () => repository.signUp(
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
        role: any(named: 'role'),
      ),
    );
  });

  testWidgets('offers only citizen and operator roles', (tester) async {
    await pumpApp(tester, repository);
    await tester.pump();

    expect(find.text('Citizen'), findsOneWidget);
    expect(find.text('Operator'), findsOneWidget);
    expect(find.text('Admin'), findsNothing);
  });

  testWidgets('submits valid sign-up, signs in, and clears password', (
    tester,
  ) async {
    when(
      () => repository.signUp(
        name: 'Test User',
        email: 'test@example.com',
        password: 'secret12',
        role: UserRole.operator,
      ),
    ).thenAnswer((_) async => _user(UserRole.operator));

    await pumpApp(tester, repository);
    await tester.pump();

    await tester.enterText(
      find.byKey(const Key('sign-up-name-field')),
      'Test User',
    );
    await tester.enterText(
      find.byKey(const Key('sign-up-email-field')),
      'test@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('sign-up-password-field')),
      'secret12',
    );
    await tester.tap(find.text('Operator'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('sign-up-submit')));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(SignUpScreen)),
    );
    expect(container.read(sessionControllerProvider), isA<SessionSignedIn>());
    final passwordField = tester.widget<TextFormField>(
      find.byKey(const Key('sign-up-password-field')),
    );
    expect(passwordField.controller?.text, isEmpty);
  });

  testWidgets('keeps the password when the response role is unsupported', (
    tester,
  ) async {
    when(
      () => repository.signUp(
        name: 'Admin',
        email: 'test@example.com',
        password: 'secret12',
        role: UserRole.citizen,
      ),
    ).thenAnswer((_) async => _user(UserRole.admin));

    await pumpApp(tester, repository);
    await tester.pump();

    await tester.enterText(
      find.byKey(const Key('sign-up-name-field')),
      'Admin',
    );
    await tester.enterText(
      find.byKey(const Key('sign-up-email-field')),
      'test@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('sign-up-password-field')),
      'secret12',
    );
    await tester.tap(find.byKey(const Key('sign-up-submit')));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(SignUpScreen)),
    );
    expect(
      container.read(sessionControllerProvider),
      isA<SessionUnsupportedRole>(),
    );
    final passwordField = tester.widget<TextFormField>(
      find.byKey(const Key('sign-up-password-field')),
    );
    expect(passwordField.controller?.text, 'secret12');
  });

  testWidgets('shows email-exists error and keeps password for retry', (
    tester,
  ) async {
    when(
      () => repository.signUp(
        name: 'Test User',
        email: 'test@example.com',
        password: 'secret12',
        role: UserRole.citizen,
      ),
    ).thenAnswer((_) async => throw const EmailAlreadyExistsFailure());

    await pumpApp(tester, repository);
    await tester.pump();

    await tester.enterText(
      find.byKey(const Key('sign-up-name-field')),
      'Test User',
    );
    await tester.enterText(
      find.byKey(const Key('sign-up-email-field')),
      'test@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('sign-up-password-field')),
      'secret12',
    );
    await tester.tap(find.byKey(const Key('sign-up-submit')));
    await tester.pumpAndSettle();

    expect(
      find.text('An account with this email already exists.'),
      findsOneWidget,
    );
    final passwordField = tester.widget<TextFormField>(
      find.byKey(const Key('sign-up-password-field')),
    );
    expect(passwordField.controller?.text, 'secret12');
  });

  testWidgets('offers the backend address override', (tester) async {
    await pumpApp(tester, repository);

    await tester.tap(find.byKey(const Key('sign-up-server-address')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('server-address-field')), findsOneWidget);
  });

  testWidgets('navigates to sign in', (tester) async {
    await pumpApp(tester, repository);

    await tester.tap(find.byKey(const Key('sign-up-go-to-sign-in')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sign-in-screen')), findsOneWidget);
  });
}
