import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/repositories/incident_repository.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/use_cases/report_incident.dart';

class MockIncidentRepository extends Mock implements IncidentRepository {}

final _location = GeoPoint(latitude: 24.713552, longitude: 46.675297);
final _incident = Incident(
  id: 12,
  location: _location,
  severity: Severity(4),
  description: 'Car crash',
  status: IncidentStatus.pending,
  createdAt: DateTime.utc(2026, 12, 21, 10),
);

void main() {
  setUpAll(() {
    registerFallbackValue(_location);
    registerFallbackValue(Severity(1));
  });

  late MockIncidentRepository repository;
  late ReportIncident reportIncident;

  setUp(() {
    repository = MockIncidentRepository();
    reportIncident = ReportIncident(repository);
  });

  test('trims the description and sends the shown location', () async {
    when(
      () => repository.report(
        location: _location,
        severity: Severity(4),
        description: 'Car crash',
      ),
    ).thenAnswer((_) async => _incident);

    final result = await reportIncident(
      location: _location,
      severity: Severity(4),
      description: '  Car crash  ',
    );

    expect(result, _incident);
    verify(
      () => repository.report(
        location: _location,
        severity: Severity(4),
        description: 'Car crash',
      ),
    ).called(1);
  });

  test('accepts a description of exactly 500 characters', () async {
    final description = 'a' * 500;
    when(
      () => repository.report(
        location: _location,
        severity: Severity(1),
        description: description,
      ),
    ).thenAnswer((_) async => _incident);

    await expectLater(
      reportIncident(
        location: _location,
        severity: Severity(1),
        description: description,
      ),
      completes,
    );
  });

  test('rejects empty and whitespace-only descriptions', () async {
    for (final description in ['', '   ', '\n\t ']) {
      await expectLater(
        reportIncident(
          location: _location,
          severity: Severity(1),
          description: description,
        ),
        throwsA(isA<ValidationFailure>()),
      );
    }
    verifyNever(
      () => repository.report(
        location: any(named: 'location'),
        severity: any(named: 'severity'),
        description: any(named: 'description'),
      ),
    );
  });

  test(
    'rejects descriptions longer than 500 characters after trimming',
    () async {
      await expectLater(
        reportIncident(
          location: _location,
          severity: Severity(1),
          description: ' ${'a' * 501} ',
        ),
        throwsA(isA<ValidationFailure>()),
      );
      verifyNever(
        () => repository.report(
          location: any(named: 'location'),
          severity: any(named: 'severity'),
          description: any(named: 'description'),
        ),
      );
    },
  );

  test('propagates repository failures unchanged', () async {
    when(
      () => repository.report(
        location: _location,
        severity: Severity(4),
        description: 'Car crash',
      ),
    ).thenAnswer((_) async => throw const ConflictFailure());

    await expectLater(
      reportIncident(
        location: _location,
        severity: Severity(4),
        description: 'Car crash',
      ),
      throwsA(isA<ConflictFailure>()),
    );
  });
}
