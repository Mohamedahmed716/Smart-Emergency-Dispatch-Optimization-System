import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_text_field.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

void main() {
  testWidgets('Show button is flush with the field end edge, text inset 16dp', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: AppPasswordField(label: 'Password'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fieldRect = tester.getRect(find.byType(TextFormField));
    // The button box itself reaches the field's end edge...
    final buttonRect = tester.getRect(find.byType(TextButton));
    expect(fieldRect.right - buttonRect.right, closeTo(0, 1));
    // ...but the text inside it ends 16dp before that edge, with the
    // same 16dp padding on the start side so the button is symmetric.
    final showRect = tester.getRect(find.text('Show'));
    expect(fieldRect.right - showRect.right, closeTo(16, 1));
    expect(showRect.left - buttonRect.left, closeTo(16, 1));

    await tester.tap(find.text('Show'));
    await tester.pumpAndSettle();
    expect(find.text('Hide'), findsOneWidget);
    final hideRect = tester.getRect(find.text('Hide'));
    expect(fieldRect.right - hideRect.right, closeTo(16, 1));
  });

  testWidgets('description field matches the Penpot metrics', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: AppDescriptionField(
              label: 'What is happening?',
              hint: 'For example, smoke from a ground floor shop',
              controller: controller,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fieldRect = tester.getRect(find.byType(TextFormField));
    // Penpot input: 96 high, text inset 14 top / 16 start.
    expect(fieldRect.height, closeTo(96, 1));
    final hintRect = tester.getRect(
      find.text('For example, smoke from a ground floor shop'),
    );
    expect(hintRect.top - fieldRect.top, closeTo(14, 2));
    expect(hintRect.left - fieldRect.left, closeTo(16, 1));

    // Label sits 4dp above the field.
    final labelRect = tester.getRect(find.text('What is happening?'));
    expect(fieldRect.top - labelRect.bottom, closeTo(4, 1));

    // Counter: 4dp below the field, start-aligned with it, meta ink2.
    final counter = tester.widget<Text>(find.text('0 / 500'));
    expect(counter.data, '0 / 500');
    expect(counter.style?.fontSize, 13);
    final counterRect = tester.getRect(find.text('0 / 500'));
    expect(counterRect.top - fieldRect.bottom, closeTo(4, 1));
    expect(counterRect.left, closeTo(fieldRect.left, 1));

    // Typing updates the counter.
    await tester.enterText(find.byType(TextFormField), 'Smoke');
    await tester.pump();
    expect(find.text('5 / 500'), findsOneWidget);
  });
}
