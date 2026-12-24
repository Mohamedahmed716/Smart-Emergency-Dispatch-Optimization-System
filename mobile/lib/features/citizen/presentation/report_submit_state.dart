import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';

/// Submission phases of a report.
sealed class ReportSubmitState {
  const ReportSubmitState();
}

final class ReportSubmitIdle extends ReportSubmitState {
  const ReportSubmitIdle();
}

final class ReportSubmitSending extends ReportSubmitState {
  const ReportSubmitSending();
}

/// The POST timed out; the app is checking whether the report was stored.
final class ReportSubmitVerifying extends ReportSubmitState {
  const ReportSubmitVerifying();
}

final class ReportSubmitted extends ReportSubmitState {
  const ReportSubmitted(this.incident);

  final Incident incident;
}

/// A failure that proves nothing was created; retrying is safe.
final class ReportSubmitFailed extends ReportSubmitState {
  const ReportSubmitFailed(this.failure);

  final Failure failure;
}

/// The POST timed out and the follow-up check found no matching incident.
final class ReportSubmitNotReceived extends ReportSubmitState {
  const ReportSubmitNotReceived();
}

/// Delivery is unknown and the follow-up check failed. Resubmitting stays
/// blocked until [ReportIncidentController.checkAgain] resolves it.
final class ReportSubmitUnverified extends ReportSubmitState {
  const ReportSubmitUnverified(this.failure);

  final Failure failure;
}
