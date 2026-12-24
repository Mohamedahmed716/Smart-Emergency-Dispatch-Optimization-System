import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/incident_status.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_controller.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_status.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_session_signal.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_banner.dart';
import 'package:smart_dispatch_mobile/core/widgets/response_line.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_indicator.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/incident_detail_controller.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/relative_time.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// One incident with its lifecycle and details (`Incident detail` in
/// Penpot): status card with response line, then a details card with
/// the severity indicator and description. No map or assigned-unit
/// card, per the approved design.
class IncidentDetailScreen extends ConsumerStatefulWidget {
  const IncidentDetailScreen({super.key, required this.id});

  final int id;

  @override
  ConsumerState<IncidentDetailScreen> createState() =>
      _IncidentDetailScreenState();
}

class _IncidentDetailScreenState extends ConsumerState<IncidentDetailScreen> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final incident = ref.watch(incidentDetailProvider(widget.id));
    final notifier = ref.read(incidentDetailProvider(widget.id).notifier);
    final isSignedInRealtime = ref.watch(realtimeSessionSignalProvider) != null;
    final realtimeStatus = ref.watch(realtimeConnectionControllerProvider);
    final isOffline =
        isSignedInRealtime &&
        realtimeStatus == RealtimeConnectionStatus.disconnected;

    return Scaffold(
      key: const Key('incident-detail-screen'),
      appBar: AppBar(
        title: Text(
          l10n.incidentDetailTitle(widget.id.toString().padLeft(4, '0')),
        ),
      ),
      body: incident.when(
        loading: () => LoadingView(
          skeleton: ListView(
            key: const Key('incident-detail-loading'),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Container(
                height: 152,
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: colors.line),
                ),
              ),
            ],
          ),
        ),
        error: (error, _) => ErrorView(
          failure: error is Failure ? error : UnexpectedFailure(cause: error),
          onRetry: () => ref.invalidate(incidentDetailProvider(widget.id)),
        ),
        data: (data) => RefreshIndicator(
          onRefresh: notifier.refresh,
          child: ListView(
            key: const Key('incident-detail-list'),
            controller: _scrollController,
            padding: const EdgeInsets.all(AppSpacing.lg),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              if (isOffline) ...[
                AppBanner(
                  variant: AppBannerVariant.offline,
                  message: l10n.offlineBanner,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              _StatusCard(incident: data),
              const SizedBox(height: AppSpacing.lg),
              _DetailsCard(incident: data),
            ],
          ),
        ),
      ),
    );
  }
}

/// Status card: headline, subtitle and the response line.
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.incident});

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final styles = context.appTextStyles;
    final (headline, subtitle) = switch (incident.status) {
      IncidentStatus.pending => (
        l10n.citizenWaitingForUnit,
        l10n.incidentDetailWaitingSubtitle,
      ),
      IncidentStatus.assigned => (
        l10n.incidentDetailAssignedHeadline,
        l10n.incidentDetailUpdatedAt(
          relativeIncidentTime(incident.assignedAt ?? incident.createdAt, l10n),
        ),
      ),
      IncidentStatus.arrived => (
        l10n.incidentDetailArrivedHeadline,
        l10n.incidentDetailUpdatedAt(
          relativeIncidentTime(incident.arrivedAt ?? incident.createdAt, l10n),
        ),
      ),
      IncidentStatus.resolved => (
        l10n.incidentStatusResolved,
        l10n.incidentDetailClosedAt(
          DateFormat.Hm(l10n.localeName)
              .format((incident.resolvedAt ?? incident.createdAt).toLocal()),
        ),
      ),
    };
    return Container(
      key: const Key('incident-detail-status-card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            headline,
            key: const Key('incident-detail-headline'),
            style: styles.title.copyWith(color: colors.ink),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(subtitle, style: styles.meta.copyWith(color: colors.ink2)),
          const SizedBox(height: AppSpacing.sm),
          ResponseLine(
            reportedAt: incident.createdAt.toLocal(),
            assignedAt: incident.assignedAt?.toLocal(),
            arrivedAt: incident.arrivedAt?.toLocal(),
            resolvedAt: incident.resolvedAt?.toLocal(),
          ),
        ],
      ),
    );
  }
}

/// Details card: severity indicator and the report description.
class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.incident});

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final styles = context.appTextStyles;
    return Container(
      key: const Key('incident-detail-card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SeverityIndicator(severity: incident.severity),
          const SizedBox(height: AppSpacing.sm),
          Text(
            incident.description,
            style: styles.body.copyWith(color: colors.ink),
          ),
        ],
      ),
    );
  }
}
