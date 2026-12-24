import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/app/debug_gallery_screen.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

import '../helpers/fake_tile_provider.dart';

void main() {
  testWidgets('gallery renders shared widgets in light and dark', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: DebugGalleryScreen(tileProvider: FakeTileProvider()),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('debug-gallery-screen')), findsOneWidget);
    expect(find.text('dark'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('light'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(find.text('light'), findsOneWidget);
    expect(find.text('Send report'), findsWidgets);
    expect(find.text('Slide to confirm arrival'), findsWidgets);
    expect(find.byKey(const Key('severity-picker')), findsWidgets);
  });
}
