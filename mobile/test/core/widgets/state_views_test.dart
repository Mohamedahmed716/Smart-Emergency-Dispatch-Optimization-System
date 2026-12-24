import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';
import 'package:skeletonizer/skeletonizer.dart';

Widget _host(Widget child, Locale locale) => MaterialApp(
  theme: AppTheme.light(),
  locale: locale,
  localizationsDelegates: [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('loading view wraps the caller-supplied content skeleton', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const LoadingView(
          skeleton: SizedBox(key: Key('content-skeleton'), width: 120),
        ),
        const Locale('en'),
      ),
    );

    expect(
      find.byWidgetPredicate((widget) => widget is Skeletonizer),
      findsOneWidget,
    );
    expect(find.byKey(const Key('content-skeleton')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.bySemanticsLabel('Loading...'), findsOneWidget);
  });

  testWidgets('empty view calls its refresh action', (tester) async {
    var refreshes = 0;
    await tester.pumpWidget(
      _host(
        EmptyView(message: 'Nothing here', onRefresh: () => refreshes++),
        const Locale('en'),
      ),
    );

    expect(find.text('Nothing here'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();

    expect(refreshes, 1);
  });

  testWidgets('error view shows the localized failure and retries', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      _host(
        ErrorView(
          failure: const ConflictFailure(serverCode: 'STATE_CONFLICT'),
          onRetry: () => retries++,
        ),
        const Locale('en'),
      ),
    );

    expect(
      find.text(
        'This action is not possible right now. Refresh and try again.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Retry'));
    await tester.pump();

    expect(retries, 1);
  });

  testWidgets('error view stays on screen in a short viewport', (tester) async {
    tester.view.physicalSize = const Size(390, 200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    var retries = 0;
    await tester.pumpWidget(
      _host(
        ErrorView(
          failure: const NoConnectionFailure(),
          onRetry: () => retries++,
        ),
        const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();

    // No overflow, the title is inside the viewport, and the content
    // scrolls so Retry can be reached by scrolling.
    expect(tester.takeException(), isNull);
    final viewRect = tester.getRect(find.byType(ErrorView));
    expect(viewRect.top, greaterThanOrEqualTo(0));
    expect(viewRect.bottom, lessThanOrEqualTo(200));
    final titleRect = tester.getRect(find.text('Something went wrong'));
    expect(titleRect.top, greaterThanOrEqualTo(viewRect.top));
    expect(titleRect.bottom, lessThanOrEqualTo(viewRect.bottom));

    await tester.scrollUntilVisible(find.text('Retry'), 100);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(retries, 1);
  });

  testWidgets('failure text is available in Arabic', (tester) async {
    await tester.pumpWidget(
      _host(
        ErrorView(failure: const NoConnectionFailure(), onRetry: () {}),
        const Locale('ar'),
      ),
    );

    expect(find.text('لا يوجد اتصال بالإنترنت.'), findsOneWidget);
  });
}
