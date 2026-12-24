import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/config/server_url_override.dart';
import 'package:smart_dispatch_mobile/core/widgets/server_address_dialog.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ProviderContainer> pumpHost(WidgetTester tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  key: const Key('open-server-dialog'),
                  onPressed: () => unawaited(showServerAddressDialog(context)),
                  child: const Text('Backend address'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('saving a bare host:port sets the http override', (tester) async {
    final container = await pumpHost(tester);

    await tester.tap(find.byKey(const Key('open-server-dialog')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('server-address-field')),
      '192.168.137.9:8080',
    );
    await tester.tap(find.byKey(const Key('server-address-save')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('server-address-field')), findsNothing);
    expect(
      container.read(serverUrlOverrideProvider),
      'http://192.168.137.9:8080',
    );
    expect(find.text('Backend address saved'), findsOneWidget);
  });

  testWidgets('use default clears an existing override', (tester) async {
    final container = await pumpHost(tester);
    await container
        .read(serverUrlOverrideProvider.notifier)
        .set('http://192.168.137.9:8080');

    await tester.tap(find.byKey(const Key('open-server-dialog')));
    await tester.pumpAndSettle();

    // The stored override is prefilled.
    final field = tester.widget<EditableText>(find.byType(EditableText));
    expect(field.controller.text, 'http://192.168.137.9:8080');

    await tester.tap(find.byKey(const Key('server-address-use-default')));
    await tester.pumpAndSettle();

    expect(container.read(serverUrlOverrideProvider), isNull);
  });
}
