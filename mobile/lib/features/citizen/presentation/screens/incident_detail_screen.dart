import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/map/map_tile_provider.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/incident_detail_controller.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/incident_location_map.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/incident_status_chip.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/severity_badge.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// One incident with its lifecycle, location and assigned unit.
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
    final incident = ref.watch(incidentDetailProvider(widget.id));
    final notifier = ref.read(incidentDetailProvider(widget.id).notifier);

    return Scaffold(
      key: const Key('incident-detail-screen'),
      appBar: AppBar(title: Text(l10n.incidentDetailTitle(widget.id))),
      body: incident.when(
        loading: () => LoadingView(
          skeleton: ListView(
            key: const Key('incident-detail-loading'),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Card(
                child: SizedBox(
                  height: 160,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(l10n.loading),
                  ),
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
              Card(
                key: const Key('incident-detail-card'),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SeverityBadge(severity: data.severity),
                          IncidentStatusChip(
                            key: const Key('incident-detail-status'),
                            status: data.status,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        l10n.reportDescriptionLabel,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(data.description),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              IncidentLocationMap(
                point: data.location,
                tileProvider: ref.watch(mapTileProviderProvider),
              ),
              const SizedBox(height: AppSpacing.lg),
              _Timestamps(incident: data),
              if (data.assignment != null) ...[
                const SizedBox(height: AppSpacing.lg),
                _AssignedUnit(incident: data),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Timestamps extends StatelessWidget {
  const _Timestamps({required this.incident});

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final rows = <(String, DateTime?)>[
      (l10n.incidentDetailCreatedLabel, incident.createdAt),
      (l10n.incidentDetailAssignedAtLabel, incident.assignedAt),
      (l10n.incidentDetailArrivedAtLabel, incident.arrivedAt),
      (l10n.incidentDetailResolvedAtLabel, incident.resolvedAt),
    ];
    final format = DateFormat.yMMMd(l10n.localeName).add_jm();
    return Column(
      key: const Key('incident-detail-timestamps'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (label, at) in rows)
          if (at != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(format.format(at), style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
      ],
    );
  }
}

class _AssignedUnit extends StatelessWidget {
  const _AssignedUnit({required this.incident});

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final assignment = incident.assignment!;
    return Card(
      key: const Key('incident-detail-assignment'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.assignedUnitTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Text(
              assignment.operatorName,
              key: const Key('incident-detail-operator-name'),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Text(l10n.reportStatusLabel),
                const SizedBox(width: AppSpacing.sm),
                IncidentStatusChip(
                  key: const Key('incident-detail-assignment-status'),
                  status: assignment.status,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
