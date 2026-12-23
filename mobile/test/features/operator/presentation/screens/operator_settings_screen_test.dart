import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/map/map_tile_provider.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_client_provider.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';
import 'package:smart_dispatch_mobile/features/auth/data/auth_providers.dart';
import 'package:smart_dispatch_mobile/features/operator/data/operator_providers.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/routes/operator_routes.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

import '../../../../helpers/fake_tile_provider.dart';
import '../../operator_test_harness.dart';

void main() {
  late OperatorTestHarness harness;

  setUp(() {
    harness = createOperatorHarness();
    harness.stubLocationGranted();
  });

  tearDown(() async {
    harness.dispose();
    await harness.realtime.dispose();
  });

  Future<void> pumpSettings(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(harness.auth),
          tokenStoreProvider.overrideWithValue(harness.tokenStore),
          operatorRepositoryProvider.overrideWithValue(harness.operators),
          assignmentRepositoryProvider.overrideWithValue(harness.assignments),
          routingRepositoryProvider.overrideWithValue(harness.routing),
          mapTileProviderProvider.overrideWithValue(FakeTileProvider()),
          locationRepositoryProvider.overrideWithValue(harness.locations),
          wakelockDataSourceProvider.overrideWithValue(harness.wakelock),
          realtimeClientProvider.overrideWithValue(harness.realtime),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: GoRouter(
            initialLocation: '/operator/settings',
            routes: [$operatorHomeRoute],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('on duty sign out asks for confirmation', (tester) async {
    when(
      () => harness.operators.getMe(),
    ).thenAnswer((_) async => testOperator(status: OperatorStatus.available));

    await pumpSettings(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('sign-out-button')));
    await tester.pumpAndSettle();

    expect(find.text('Sign out while on duty?'), findsOneWidget);
    expect(find.text('You will stop receiving assignments.'), findsOneWidget);

    await tester.tap(find.text('Stay signed in'));
    await tester.pumpAndSettle();

    expect(find.text('Sign out while on duty?'), findsNothing);
    verifyNever(() => harness.auth.signOut());
  });

  testWidgets('confirming on-duty sign out signs out', (tester) async {
    when(
      () => harness.operators.getMe(),
    ).thenAnswer((_) async => testOperator(status: OperatorStatus.available));

    await pumpSettings(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('sign-out-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Go off duty and sign out'));
    await tester.pumpAndSettle();

    verify(() => harness.auth.signOut()).called(1);
  });

  testWidgets('during a mission sign out is disabled with a hint', (
    tester,
  ) async {
    when(() => harness.operators.getMe()).thenAnswer(
      (_) async => testOperator(
        status: OperatorStatus.onMission,
        activeAssignmentId: 11,
      ),
    );
    when(() => harness.assignments.getActive())
        .thenAnswer((_) async => testAssignment());

    await pumpSettings(tester);
    await tester.pumpAndSettle();

    expect(
      find.text('Resolve your active mission before signing out.'),
      findsOneWidget,
    );
    final button = tester.widget<AppButton>(
      find.byKey(const Key('sign-out-button')),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('off duty sign out needs no confirmation', (tester) async {
    when(() => harness.operators.getMe())
        .thenAnswer((_) async => testOperator());

    await pumpSettings(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('sign-out-button')));
    await tester.pumpAndSettle();

    expect(find.text('Sign out while on duty?'), findsNothing);
    verify(() => harness.auth.signOut()).called(1);
  });
}
