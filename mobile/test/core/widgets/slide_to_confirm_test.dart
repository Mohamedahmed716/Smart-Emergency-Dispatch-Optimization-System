import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/widgets/slide_to_confirm.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(
    body: Center(child: SizedBox(width: 326, child: child)),
  ),
);

void main() {
  testWidgets('renders 52-high track with 18x16 chevron and triggers on drag', (
    tester,
  ) async {
    var confirmed = 0;
    await tester.pumpWidget(
      _host(
        SlideToConfirm(
          label: 'Slide to confirm arrival',
          onConfirmed: () => confirmed += 1,
        ),
      ),
    );

    expect(find.text('Slide to confirm arrival'), findsOneWidget);
    final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(svg.width, 18);
    expect(svg.height, 16);

    final box = tester.getRect(find.byType(SlideToConfirm));
    expect(box.height, 52);

    // Partial drag (< 80%) does not confirm.
    await tester.drag(find.byType(SlideToConfirm), const Offset(100, 0));
    await tester.pumpAndSettle();
    expect(confirmed, 0);

    // Full drag confirms.
    await tester.drag(find.byType(SlideToConfirm), const Offset(280, 0));
    await tester.pumpAndSettle();
    expect(confirmed, 1);
  });

  testWidgets('disabled slide does not confirm', (tester) async {
    var confirmed = 0;
    await tester.pumpWidget(
      _host(
        SlideToConfirm(
          label: 'Slide to confirm arrival',
          onConfirmed: () => confirmed += 1,
          enabled: false,
        ),
      ),
    );

    await tester.drag(find.byType(SlideToConfirm), const Offset(280, 0));
    await tester.pumpAndSettle();
    expect(confirmed, 0);
  });
}
