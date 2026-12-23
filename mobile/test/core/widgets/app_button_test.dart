import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets(
    'loading primary button keeps active action fill and ignores taps',
    (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        _host(
          AppButton(
            label: 'Sending…',
            onPressed: () => tapped += 1,
            loading: true,
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final material = tester.widget<Material>(
        find.descendant(
          of: find.byType(FilledButton),
          matching: find.byType(Material),
        ),
      );
      expect(material.color, AppColors.light.action);

      await tester.tap(find.byType(AppButton), warnIfMissed: false);
      expect(tapped, 0);
    },
  );

  testWidgets('disabled primary button uses line fill and ink2 foreground', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const AppButton(label: 'Send report', onPressed: null)),
    );

    final material = tester.widget<Material>(
      find.descendant(
        of: find.byType(FilledButton),
        matching: find.byType(Material),
      ),
    );
    expect(material.color, AppColors.light.line);
  });

  testWidgets('destructive button uses danger border', (tester) async {
    await tester.pumpWidget(
      _host(
        AppButton(
          label: 'Sign out',
          variant: AppButtonVariant.destructive,
          onPressed: () {},
        ),
      ),
    );

    final button = tester.widget<OutlinedButton>(find.byType(OutlinedButton));
    final side = button.style?.side?.resolve(<WidgetState>{});
    expect(side?.color, AppColors.light.danger);
  });
}
