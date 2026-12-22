import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/report_location_map.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

import '../../../../helpers/fake_tile_provider.dart';

final _fix = LocationFix(
  point: GeoPoint(latitude: 24.713552, longitude: 46.675297),
  accuracyInMeters: 35,
);

Widget _host({Locale locale = const Locale('en')}) => MaterialApp(
  theme: AppTheme.light(),
  locale: locale,
  localizationsDelegates: [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: ReportLocationMap(fix: _fix, tileProvider: FakeTileProvider()),
  ),
);

void main() {
  testWidgets('shows the map pinned at the fix with its accuracy circle', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pump();

    final map = tester.widget<FlutterMap>(
      find.byKey(const Key('report-location-map')),
    );
    expect(map.options.initialCenter, LatLng(24.713552, 46.675297));
    expect(map.options.interactionOptions.flags, InteractiveFlag.none);

    final markers = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
    expect(markers.markers, hasLength(1));
    expect(
      markers.markers.single.point,
      LatLng(_fix.point.latitude, _fix.point.longitude),
    );
    expect(find.byKey(const Key('report-location-pin')), findsOneWidget);

    final circles = tester.widget<CircleLayer>(find.byType(CircleLayer));
    expect(circles.circles, hasLength(1));
    final circle = circles.circles.single;
    expect(circle.point, LatLng(_fix.point.latitude, _fix.point.longitude));
    expect(circle.radius, _fix.accuracyInMeters);
    expect(circle.useRadiusInMeter, isTrue);

    final tiles = tester.widget<TileLayer>(find.byType(TileLayer));
    expect(tiles.urlTemplate, 'https://tile.openstreetmap.org/{z}/{x}/{y}.png');
    expect(tiles.tileProvider, isA<FakeTileProvider>());
    expect(
      tiles.tileProvider.headers['User-Agent'],
      'flutter_map (com.dispatch.smart_dispatch_mobile)',
    );
  });

  testWidgets('shows OpenStreetMap attribution and a map semantics label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host());
    await tester.pump();

    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    expect(find.bySemanticsLabel('Map showing your location'), findsOneWidget);

    handle.dispose();
  });

  testWidgets('localizes the attribution and semantics label in Arabic', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(locale: const Locale('ar')));
    await tester.pump();

    expect(find.text('© مساهمو OpenStreetMap'), findsOneWidget);
    expect(find.bySemanticsLabel('خريطة تعرض موقعك'), findsOneWidget);

    handle.dispose();
  });
}
