import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_repository.dart';
import 'package:smart_dispatch_mobile/core/map/map_tile_provider.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/incident_providers.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_page.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/repositories/incident_repository.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/routes/citizen_routes.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/severity_picker.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

import '../../../../helpers/fake_tile_provider.dart';

class MockLocationRepository extends Mock implements LocationRepository {}

class MockIncidentRepository extends Mock implements IncidentRepository {}

final _point = GeoPoint(latitude: 24.713552, longitude: 46.675297);
final _fix = LocationFix(point: _point, accuracyInMeters: 12);

const _granted = LocationAvailability(
  serviceEnabled: true,
  permission: LocationPermissionState.granted,
);
const _denied = LocationAvailability(
  serviceEnabled: true,
  permission: LocationPermissionState.denied,
);
const _deniedForever = LocationAvailability(
  serviceEnabled: true,
  permission: LocationPermissionState.deniedForever,
);
const _serviceOff = LocationAvailability(
  serviceEnabled: false,
  permission: LocationPermissionState.granted,
);

Incident _incident({
  int id = 12,
  String description = 'Car crash',
  int severity = 4,
  IncidentStatus status = IncidentStatus.pending,
  DateTime? createdAt,
}) => Incident(
  id: id,
  location: _point,
  severity: Severity(severity),
  description: description,
  status: status,
  createdAt: createdAt ?? DateTime.now().toUtc(),
);

IncidentPage _page(List<Incident> items) =>
    IncidentPage(items: items, page: 1, limit: 5, total: items.length);

Future<void> _pumpScreen(
  WidgetTester tester, {
  required MockLocationRepository location,
  required MockIncidentRepository incidents,
  Locale locale = const Locale('en'),
  double textScale = 1,
}) async {
  when(() => incidents.watchStatusUpdates(any()))
      .thenAnswer((_) => const Stream.empty());
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        locationRepositoryProvider.overrideWithValue(location),
        incidentRepositoryProvider.overrideWithValue(incidents),
        currentUserIdProvider.overrideWith((ref) => 3),
        mapTileProviderProvider.overrideWithValue(FakeTileProvider()),
      ],
      child: MaterialApp.router(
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
        routerConfig: GoRouter(
          initialLocation: '/citizen/report',
          routes: [$citizenHomeRoute],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _stubReady(MockLocationRepository location, {LocationFix? fix}) {
  when(() => location.checkAvailability()).thenAnswer((_) async => _granted);
  when(() => location.getCurrentLocation())
      .thenAnswer((_) async => fix ?? _fix);
}

Future<void> _ensureAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Future<void> _selectSeverity(WidgetTester tester, int level) =>
    _ensureAndTap(tester, find.byKey(Key('severity-option-$level')));

Future<void> _enterDescription(WidgetTester tester, String text) async {
  final field = find.byKey(const Key('report-description-field'));
  await tester.ensureVisible(field);
  await tester.pump();
  await tester.enterText(field, text);
  await tester.pump();
}

Future<void> _fillForm(
  WidgetTester tester, {
  String description = 'Car crash',
  int level = 4,
}) async {
  await _enterDescription(tester, description);
  await _selectSeverity(tester, level);
}

Future<void> _tapSubmit(WidgetTester tester) =>
    _ensureAndTap(tester, find.byKey(const Key('report-submit')));

Future<void> _dismissSnackBar(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

String _descriptionText(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byKey(const Key('report-description-field')),
        matching: find.byType(EditableText),
      ),
    )
    .controller
    .text;

FilledButton _submitButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byKey(const Key('report-submit')));

void _stubReport(
  MockIncidentRepository incidents,
  Future<Incident> Function() answer, {
  String description = 'Car crash',
  int level = 4,
}) {
  when(
    () => incidents.report(
      location: _point,
      severity: Severity(level),
      description: description,
    ),
  ).thenAnswer((_) => answer());
}

void main() {
  setUpAll(() {
    registerFallbackValue(_point);
    registerFallbackValue(Severity(1));
  });

  late MockLocationRepository location;
  late MockIncidentRepository incidents;

  setUp(() {
    location = MockLocationRepository();
    incidents = MockIncidentRepository();
  });

  testWidgets('explains location and requests permission before locating', (
    tester,
  ) async {
    when(() => location.checkAvailability()).thenAnswer((_) async => _denied);
    when(() => location.requestPermission())
        .thenAnswer((_) async => LocationPermissionState.granted);
    when(() => location.getCurrentLocation()).thenAnswer((_) async => _fix);

    await _pumpScreen(tester, location: location, incidents: incidents);

    expect(
      find.text(
        'Your location is attached to the report so responders can reach you.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('report-location-map')), findsNothing);

    await _ensureAndTap(tester, find.byKey(const Key('report-location-allow')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-location-map')), findsOneWidget);
    expect(find.text('Accuracy ±12 m'), findsOneWidget);
    verify(() => location.requestPermission()).called(1);
    verify(() => location.getCurrentLocation()).called(1);
  });

  testWidgets('shows the settings shortcut when permission is blocked', (
    tester,
  ) async {
    when(() => location.checkAvailability())
        .thenAnswer((_) async => _deniedForever);
    when(() => location.openAppSettings()).thenAnswer((_) async => true);

    await _pumpScreen(tester, location: location, incidents: incidents);

    expect(
      find.text('Location access is blocked. Allow it in app settings.'),
      findsOneWidget,
    );
    await _ensureAndTap(
      tester,
      find.byKey(const Key('report-location-open-settings')),
    );

    verify(() => location.openAppSettings()).called(1);
    verifyNever(() => location.getCurrentLocation());
  });

  testWidgets('offers to turn on location services when they are off', (
    tester,
  ) async {
    when(() => location.checkAvailability())
        .thenAnswer((_) async => _serviceOff);
    when(() => location.openLocationSettings()).thenAnswer((_) async => true);

    await _pumpScreen(tester, location: location, incidents: incidents);

    expect(find.text('Location services are off.'), findsOneWidget);
    await _ensureAndTap(
      tester,
      find.byKey(const Key('report-location-open-location-settings')),
    );

    verify(() => location.openLocationSettings()).called(1);
    verifyNever(() => location.getCurrentLocation());
  });

  testWidgets('re-checks location when the app resumes', (tester) async {
    when(() => location.checkAvailability())
        .thenAnswer((_) async => _serviceOff);

    await _pumpScreen(tester, location: location, incidents: incidents);
    expect(find.text('Location services are off.'), findsOneWidget);

    _stubReady(location);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-location-map')), findsOneWidget);
    expect(find.text('Accuracy ±12 m'), findsOneWidget);
  });

  testWidgets('shows a low accuracy hint but still sends the report', (
    tester,
  ) async {
    _stubReady(
      location,
      fix: LocationFix(point: _point, accuracyInMeters: 120),
    );
    final incident = _incident();
    _stubReport(incidents, () async => incident);

    await _pumpScreen(tester, location: location, incidents: incidents);

    expect(find.text('Accuracy ±120 m'), findsOneWidget);
    expect(
      find.text('Accuracy is low. You can still send the report.'),
      findsOneWidget,
    );

    await _fillForm(tester);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-success')), findsOneWidget);
    verify(
      () => incidents.report(
        location: _point,
        severity: Severity(4),
        description: 'Car crash',
      ),
    ).called(1);
  });

  testWidgets('validates required severity and description before sending', (
    tester,
  ) async {
    _stubReady(location);

    await _pumpScreen(tester, location: location, incidents: incidents);

    await _tapSubmit(tester);
    await tester.pump();

    expect(find.text('Choose a severity level.'), findsOneWidget);
    expect(find.text('Describe what is happening.'), findsOneWidget);
    verifyNever(
      () => incidents.report(
        location: any(named: 'location'),
        severity: any(named: 'severity'),
        description: any(named: 'description'),
      ),
    );

    await _enterDescription(tester, '   ');
    await _selectSeverity(tester, 4);
    await _tapSubmit(tester);
    await tester.pump();

    expect(find.text('Describe what is happening.'), findsOneWidget);
    verifyNever(
      () => incidents.report(
        location: any(named: 'location'),
        severity: any(named: 'severity'),
        description: any(named: 'description'),
      ),
    );
  });

  testWidgets('shows a 500 character counter and enforces the limit', (
    tester,
  ) async {
    _stubReady(location);
    final incident = _incident();
    _stubReport(incidents, () async => incident, description: 'a' * 500);

    await _pumpScreen(tester, location: location, incidents: incidents);

    expect(find.text('0/500'), findsOneWidget);

    await _enterDescription(tester, 'a' * 501);

    expect(find.text('500/500'), findsOneWidget);
    expect(_descriptionText(tester).length, 500);

    await _selectSeverity(tester, 4);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-success')), findsOneWidget);
    verify(
      () => incidents.report(
        location: _point,
        severity: Severity(4),
        description: 'a' * 500,
      ),
    ).called(1);
  });

  testWidgets('keeps the draft after a failure and allows retrying', (
    tester,
  ) async {
    _stubReady(location);
    _stubReport(incidents, () async => throw const ConflictFailure());

    await _pumpScreen(tester, location: location, incidents: incidents);
    await _fillForm(tester);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'This action is not possible right now. Refresh and try again.',
      ),
      findsOneWidget,
    );
    expect(_descriptionText(tester), 'Car crash');
    expect(
      tester.widget<SeverityPicker>(find.byType(SeverityPicker)).value,
      Severity(4),
    );
    expect(_submitButton(tester).onPressed, isNotNull);

    await _dismissSnackBar(tester);
    final incident = _incident();
    _stubReport(incidents, () async => incident);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-success')), findsOneWidget);
    verify(
      () => incidents.report(
        location: _point,
        severity: Severity(4),
        description: 'Car crash',
      ),
    ).called(2);
  });

  testWidgets('disables the form and shows a spinner while sending', (
    tester,
  ) async {
    _stubReady(location);
    final response = Completer<Incident>();
    _stubReport(incidents, () => response.future);

    await _pumpScreen(tester, location: location, incidents: incidents);
    await _fillForm(tester);
    await _tapSubmit(tester);
    await tester.pump();

    expect(_submitButton(tester).onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const Key('report-description-field')),
          )
          .enabled,
      isFalse,
    );

    await _selectSeverity(tester, 1);
    expect(
      tester.widget<SeverityPicker>(find.byType(SeverityPicker)).value,
      Severity(4),
    );

    await tester.tap(find.byKey(const Key('report-submit')));
    await tester.pump();
    verify(
      () => incidents.report(
        location: _point,
        severity: Severity(4),
        description: 'Car crash',
      ),
    ).called(1);

    response.complete(_incident());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-success')), findsOneWidget);
  });

  testWidgets('verifies a timed-out report and shows the success view', (
    tester,
  ) async {
    _stubReady(location);
    _stubReport(incidents, () async => throw const TimeoutFailure());
    final page = Completer<IncidentPage>();
    when(() => incidents.getMine(page: 1, limit: 5))
        .thenAnswer((_) => page.future);

    await _pumpScreen(tester, location: location, incidents: incidents);
    await _fillForm(tester);
    await _tapSubmit(tester);
    await tester.pump();

    expect(find.byKey(const Key('report-verifying')), findsOneWidget);
    expect(
      find.text(
        'The request timed out. Checking whether your report was received…',
      ),
      findsOneWidget,
    );
    expect(_submitButton(tester).onPressed, isNull);

    page.complete(_page([_incident(status: IncidentStatus.pending)]));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-success')), findsOneWidget);
    expect(find.text('Report sent'), findsOneWidget);
    expect(find.text('Report #12'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Status'), findsOneWidget);
    verify(() => incidents.getMine(page: 1, limit: 5)).called(1);
    verify(
      () => incidents.report(
        location: _point,
        severity: Severity(4),
        description: 'Car crash',
      ),
    ).called(1);

    await _ensureAndTap(tester, find.byKey(const Key('report-success-done')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('citizen-home-screen')), findsOneWidget);
  });

  testWidgets('View status opens the newly reported incident detail', (
    tester,
  ) async {
    _stubReady(location);
    final reported = _incident(id: 31, status: IncidentStatus.assigned);
    _stubReport(incidents, () async => reported);
    when(() => incidents.getById(31)).thenAnswer((_) async => reported);

    await _pumpScreen(tester, location: location, incidents: incidents);
    await _fillForm(tester);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-success')), findsOneWidget);
    await _ensureAndTap(
      tester,
      find.byKey(const Key('report-success-view-status')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('incident-detail-screen')), findsOneWidget);
    expect(find.text('Incident #31'), findsOneWidget);
    expect(find.text('Assigned'), findsOneWidget);
    verify(() => incidents.getById(31)).called(1);
  });

  testWidgets('blocks resubmission while timed-out delivery is unverified', (
    tester,
  ) async {
    _stubReady(location);
    _stubReport(incidents, () async => throw const TimeoutFailure());
    when(() => incidents.getMine(page: 1, limit: 5))
        .thenAnswer((_) async => throw const ServerFailure(statusCode: 500));

    await _pumpScreen(tester, location: location, incidents: incidents);
    await _fillForm(tester);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-unverified')), findsOneWidget);
    expect(
      find.text(
        'The request timed out and we could not check whether your report was received. Check again before sending.',
      ),
      findsWidgets,
    );
    expect(_submitButton(tester).onPressed, isNull);
    expect(find.text('Check again'), findsOneWidget);

    await _dismissSnackBar(tester);
    await _tapSubmit(tester);
    verify(
      () => incidents.report(
        location: _point,
        severity: Severity(4),
        description: 'Car crash',
      ),
    ).called(1);

    when(() => incidents.getMine(page: 1, limit: 5))
        .thenAnswer((_) async => _page([_incident(id: 43)]));
    await _ensureAndTap(tester, find.byKey(const Key('report-check-again')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-success')), findsOneWidget);
    expect(find.text('Report #43'), findsOneWidget);
    verify(() => incidents.getMine(page: 1, limit: 5)).called(2);
  });

  testWidgets('allows resubmitting when a timed-out report was not received', (
    tester,
  ) async {
    _stubReady(location);
    _stubReport(incidents, () async => throw const TimeoutFailure());
    when(() => incidents.getMine(page: 1, limit: 5))
        .thenAnswer((_) async => _page([]));

    await _pumpScreen(tester, location: location, incidents: incidents);
    await _fillForm(tester);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(
      find.text('Your report was not received. You can send it again.'),
      findsOneWidget,
    );
    expect(_submitButton(tester).onPressed, isNotNull);

    await _dismissSnackBar(tester);
    final incident = _incident(id: 44);
    _stubReport(incidents, () async => incident);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-success')), findsOneWidget);
    expect(find.text('Report #44'), findsOneWidget);
    verify(
      () => incidents.report(
        location: _point,
        severity: Severity(4),
        description: 'Car crash',
      ),
    ).called(2);
  });

  testWidgets('shows a location error with a retry action', (tester) async {
    var calls = 0;
    when(() => location.checkAvailability()).thenAnswer((_) async => _granted);
    when(() => location.getCurrentLocation()).thenAnswer((_) async {
      calls++;
      if (calls == 1) throw const LocationTimeoutFailure();
      return _fix;
    });

    await _pumpScreen(tester, location: location, incidents: incidents);

    expect(find.text('Something went wrong'), findsOneWidget);
    expect(
      find.text(
        'Could not get your location in time. Move to an open area and try again.',
      ),
      findsOneWidget,
    );

    await _ensureAndTap(tester, find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-location-map')), findsOneWidget);
    expect(find.text('Accuracy ±12 m'), findsOneWidget);
    expect(calls, 2);
  });

  testWidgets('renders Arabic strings in RTL with large text', (tester) async {
    _stubReady(location);

    await _pumpScreen(
      tester,
      location: location,
      incidents: incidents,
      locale: const Locale('ar'),
      textScale: 2,
    );

    expect(
      Directionality.of(
        tester.element(find.byKey(const Key('report-incident-screen'))),
      ),
      TextDirection.rtl,
    );
    expect(find.text('الإبلاغ عن حادث'), findsOneWidget);
    expect(find.text('الموقع'), findsOneWidget);
    expect(find.text('الدقة ±12 م'), findsOneWidget);
    expect(find.text('درجة الخطورة'), findsOneWidget);
    expect(find.text('منخفض'), findsOneWidget);
    expect(find.text('حرج'), findsOneWidget);
    expect(find.text('الوصف'), findsWidgets);
    expect(find.text('إرسال البلاغ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
