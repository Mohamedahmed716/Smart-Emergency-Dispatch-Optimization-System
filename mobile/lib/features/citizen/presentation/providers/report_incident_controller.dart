import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/incident_providers.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/use_cases/report_incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/report_submit_state.dart';

part 'generated/report_incident_controller.g.dart';

@riverpod
class ReportIncidentController extends _$ReportIncidentController {
  static const int _checkLimit = 5;
  static const Duration _clockSkewTolerance = Duration(minutes: 5);
  static const double _coordinateTolerance = 0.0001;

  _TimeoutAttempt? _unverifiedAttempt;

  @override
  ReportSubmitState build() => const ReportSubmitIdle();

  Future<void> submit({
    required GeoPoint location,
    required Severity severity,
    required String description,
  }) async {
    final current = state;
    if (current is ReportSubmitSending ||
        current is ReportSubmitVerifying ||
        current is ReportSubmitted ||
        current is ReportSubmitUnverified) {
      return;
    }

    state = const ReportSubmitSending();
    final attempt = _TimeoutAttempt(
      location: location,
      severity: severity,
      description: description.trim(),
      startedAt: DateTime.now().toUtc(),
    );
    try {
      final incident = await ReportIncident(
        ref.read(incidentRepositoryProvider),
      )(location: location, severity: severity, description: description);
      if (!ref.mounted) return;
      _unverifiedAttempt = null;
      state = ReportSubmitted(incident);
    } on TimeoutFailure {
      if (!ref.mounted) return;
      await _verify(attempt);
    } on Failure catch (failure) {
      if (!ref.mounted) return;
      state = ReportSubmitFailed(failure);
    } catch (error, stackTrace) {
      if (!ref.mounted) return;
      state = ReportSubmitFailed(
        UnexpectedFailure(cause: error, stackTrace: stackTrace),
      );
    }
  }

  /// Repeats the check for a timed-out report whose delivery is still unknown.
  Future<void> checkAgain() async {
    final attempt = _unverifiedAttempt;
    if (state is! ReportSubmitUnverified || attempt == null) return;
    await _verify(attempt);
  }

  Future<void> _verify(_TimeoutAttempt attempt) async {
    if (!ref.mounted) return;
    state = const ReportSubmitVerifying();
    try {
      final page = await ref
          .read(incidentRepositoryProvider)
          .getMine(page: 1, limit: _checkLimit);
      if (!ref.mounted) return;
      final match = _findMatch(page.items, attempt);
      _unverifiedAttempt = null;
      if (match != null) {
        state = ReportSubmitted(match);
      } else {
        state = const ReportSubmitNotReceived();
      }
    } on Failure catch (failure) {
      if (!ref.mounted) return;
      _unverifiedAttempt = attempt;
      state = ReportSubmitUnverified(failure);
    } catch (error, stackTrace) {
      if (!ref.mounted) return;
      _unverifiedAttempt = attempt;
      state = ReportSubmitUnverified(
        UnexpectedFailure(cause: error, stackTrace: stackTrace),
      );
    }
  }

  Incident? _findMatch(List<Incident> items, _TimeoutAttempt attempt) {
    final earliest = attempt.startedAt.subtract(_clockSkewTolerance);
    for (final incident in items) {
      if (incident.description != attempt.description) continue;
      if (incident.severity != attempt.severity) continue;
      if (incident.createdAt.toUtc().isBefore(earliest)) continue;
      if ((incident.location.latitude - attempt.location.latitude).abs() >
          _coordinateTolerance) {
        continue;
      }
      if ((incident.location.longitude - attempt.location.longitude).abs() >
          _coordinateTolerance) {
        continue;
      }
      return incident;
    }
    return null;
  }
}

final class _TimeoutAttempt {
  const _TimeoutAttempt({
    required this.location,
    required this.severity,
    required this.description,
    required this.startedAt,
  });

  final GeoPoint location;
  final Severity severity;
  final String description;
  final DateTime startedAt;
}
