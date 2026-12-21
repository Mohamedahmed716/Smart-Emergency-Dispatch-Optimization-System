import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/theme/app_severity.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/severity_picker.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

final _styles = AppSeverityStyles.forBrightness(Brightness.light);

const _labels = <int, String>{
  1: 'Low',
  2: 'Minor',
  3: 'Moderate',
  4: 'Severe',
  5: 'Critical',
};

const _arabicLabels = <int, String>{
  1: 'منخفض',
  2: 'طفيف',
  3: 'متوسط',
  4: 'شديد',
  5: 'حرج',
};

Widget _host(
  Widget child, {
  Locale locale = const Locale('en'),
  double textScale = 1,
}) => MaterialApp(
  theme: AppTheme.light(),
  locale: locale,
  localizationsDelegates: [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: child,
    ),
  ),
);

Finder _option(int level) => find.byKey(Key('severity-option-$level'));

void main() {
  testWidgets('renders five labeled options with their tone icons', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const SeverityPicker(value: null, onChanged: _noop)),
    );

    for (var level = 1; level <= 5; level++) {
      expect(find.text(_labels[level]!), findsOneWidget);
      final style = _styles.styleFor(Severity(level));
      final icon = tester.widget<Icon>(
        find.descendant(of: _option(level), matching: find.byType(Icon)),
      );
      expect(icon.icon, style.icon);
      expect(icon.color, style.color);
    }
  });

  testWidgets('reports the tapped severity level', (tester) async {
    final selected = <Severity>[];
    await tester.pumpWidget(
      _host(
        SeverityPicker(
          value: null,
          onChanged: (value) {
            selected.add(value);
          },
        ),
      ),
    );

    for (var level = 1; level <= 5; level++) {
      await tester.tap(_option(level));
      await tester.pump();
    }

    expect(selected.map((severity) => severity.value), [1, 2, 3, 4, 5]);
  });

  testWidgets('exposes the selected option through semantics and style', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(SeverityPicker(value: Severity(3), onChanged: _noop)),
    );

    final node = tester.getSemantics(_option(3));
    expect(
      node,
      isSemantics(
        label: 'Level 3: Moderate',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(_option(1)),
      isSemantics(
        label: 'Level 1: Low',
        isButton: true,
        hasSelectedState: true,
        isSelected: false,
      ),
    );

    final selectedStyle = _styles.styleFor(Severity(3));
    final selectedIcon = tester.widget<Icon>(
      find.descendant(of: _option(3), matching: find.byType(Icon)),
    );
    expect(selectedIcon.color, selectedStyle.onColor);

    final material = tester.widget<Material>(
      find.descendant(of: _option(3), matching: find.byType(Material)).first,
    );
    expect(material.color, selectedStyle.color);

    handle.dispose();
  });

  testWidgets('ignores taps while disabled', (tester) async {
    final handle = tester.ensureSemantics();
    var changes = 0;
    await tester.pumpWidget(
      _host(
        SeverityPicker(
          value: Severity(2),
          enabled: false,
          onChanged: (_) => changes++,
        ),
      ),
    );

    await tester.tap(_option(1), warnIfMissed: false);
    await tester.pump();

    expect(changes, 0);
    expect(
      tester.getSemantics(_option(1)),
      isSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
      ),
    );

    handle.dispose();
  });

  testWidgets('keeps every option at least a touch target in size', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const SeverityPicker(value: null, onChanged: _noop)),
    );

    for (var level = 1; level <= 5; level++) {
      final size = tester.getSize(_option(level));
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('renders Arabic labels in RTL with large text without overflow', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        SeverityPicker(value: Severity(5), onChanged: _noop),
        locale: const Locale('ar'),
        textScale: 2,
      ),
    );

    expect(
      Directionality.of(tester.element(find.byType(SeverityPicker))),
      TextDirection.rtl,
    );
    for (var level = 1; level <= 5; level++) {
      expect(find.text(_arabicLabels[level]!), findsOneWidget);
    }
    expect(find.text('المستوى 5: حرج'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

void _noop(Severity _) {}
