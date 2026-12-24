import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_repository.dart';
import 'package:smart_dispatch_mobile/core/map/map_tile_provider.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/incident_providers.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/repositories/incident_repository.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/routes/citizen_routes.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

import '../../../../helpers/fake_tile_provider.dart';

class MockLocationRepository extends Mock implements LocationRepository {}

class MockIncidentRepository extends Mock implements IncidentRepository {}

void main() {
  testWidgets('navigates from the citizen home to the report screen', (
    tester,
  ) async {
    final location = MockLocationRepository();
    final incidents = MockIncidentRepository();
    when(() => location.checkAvailability()).thenAnswer(
      (_) async => const LocationAvailability(
        serviceEnabled: true,
        permission: LocationPermissionState.denied,
      ),
    );
    when(() => location.requestPermission())
        .thenAnswer((_) async => LocationPermissionState.granted);
    when(() => location.getCurrentLocation()).thenAnswer(
      (_) async => LocationFix(
        point: GeoPoint(latitude: 24.713552, longitude: 46.675297),
        accuracyInMeters: 12,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          locationRepositoryProvider.overrideWithValue(location),
          incidentRepositoryProvider.overrideWithValue(incidents),
          mapTileProviderProvider.overrideWithValue(FakeTileProvider()),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: GoRouter(
            initialLocation: '/citizen',
            routes: [$citizenHomeRoute],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('citizen-home-screen')), findsOneWidget);
    expect(find.text('Report an incident'), findsOneWidget);

    await tester.tap(find.byKey(const Key('citizen-report-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-incident-screen')), findsOneWidget);
    expect(find.text('Allow location access'), findsOneWidget);
  });
}
