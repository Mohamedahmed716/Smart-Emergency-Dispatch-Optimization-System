import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/widgets/sign_out_button.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/incident_status_label.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/my_incidents_controller.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/routes/citizen_routes.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/incident_list_tile.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// The citizen's incidents: filterable, paged list with live status.
class CitizenHomeScreen extends ConsumerStatefulWidget {
  const CitizenHomeScreen({super.key});

  @override
  ConsumerState<CitizenHomeScreen> createState() => _CitizenHomeScreenState();
}

class _CitizenHomeScreenState extends ConsumerState<CitizenHomeScreen> {
  final _scrollController = ScrollController();
  IncidentStatus? _filter;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      unawaited(ref.read(myIncidentsProvider(_filter).notifier).loadMore());
    }
  }

  void _openReport() => const ReportIncidentRoute().go(context);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final incidents = ref.watch(myIncidentsProvider(_filter));
    final notifier = ref.read(myIncidentsProvider(_filter).notifier);

    return Scaffold(
      key: const Key('citizen-home-screen'),
      appBar: AppBar(
        title: Text(l10n.myIncidentsTitle),
        actions: const [SignOutButton()],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('citizen-report-fab'),
        tooltip: l10n.reportIncidentAction,
        onPressed: _openReport,
        child: const Icon(Icons.add_alert_outlined),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FilterBar(
            filter: _filter,
            onChanged: (value) => setState(() => _filter = value),
          ),
          Expanded(
            child: incidents.when(
              loading: () => LoadingView(
                skeleton: ListView.builder(
                  key: const Key('my-incidents-loading'),
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  itemCount: 3,
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Card(
                      child: SizedBox(
                        height: 96,
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Text(AppLocalizations.of(context).loading),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              error: (error, _) => ErrorView(
                failure: error is Failure
                    ? error
                    : UnexpectedFailure(cause: error),
                onRetry: () => ref.invalidate(myIncidentsProvider(_filter)),
              ),
              data: (state) {
                if (state.items.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: notifier.refresh,
                    child: ListView(
                      key: const Key('my-incidents-empty-list'),
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        EmptyView(
                          key: const Key('citizen-home-empty'),
                          message: _filter == null
                              ? l10n.citizenHomeEmpty
                              : l10n.myIncidentsFilteredEmpty,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        if (_filter != null)
                          SizedBox(
                            height: AppSpacing.touchTarget,
                            child: OutlinedButton(
                              key: const Key('my-incidents-clear-filter'),
                              onPressed: () => setState(() => _filter = null),
                              child: Text(l10n.myIncidentsClearFilterAction),
                            ),
                          )
                        else
                          SizedBox(
                            height: AppSpacing.touchTarget,
                            child: FilledButton.icon(
                              key: const Key('citizen-report-button'),
                              onPressed: _openReport,
                              icon: const Icon(Icons.add_alert_outlined),
                              label: Text(l10n.reportIncidentAction),
                            ),
                          ),
                      ],
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (state.refreshError != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.sm,
                          AppSpacing.lg,
                          0,
                        ),
                        child: Text(
                          failureMessage(state.refreshError!, l10n),
                          key: const Key('my-incidents-refresh-error'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: notifier.refresh,
                        child: ListView.builder(
                          key: const Key('my-incidents-list'),
                          controller: _scrollController,
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount:
                              state.items.length +
                              (state.hasMore || state.moreError != null
                                  ? 1
                                  : 0),
                          itemBuilder: (context, index) {
                            if (index < state.items.length) {
                              final incident = state.items[index];
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.md,
                                ),
                                child: IncidentListTile(
                                  incident: incident,
                                  onTap: () => unawaited(
                                    IncidentDetailRoute(id: incident.id)
                                        .push<Object?>(context),
                                  ),
                                ),
                              );
                            }
                            if (state.moreError != null) {
                              return SizedBox(
                                height: AppSpacing.touchTarget,
                                child: OutlinedButton(
                                  key: const Key(
                                    'my-incidents-load-more-retry',
                                  ),
                                  onPressed: () =>
                                      unawaited(notifier.loadMore()),
                                  child: Text(l10n.retry),
                                ),
                              );
                            }
                            return Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.md,
                              ),
                              child: SizedBox(
                                height: AppSpacing.touchTarget,
                                child: OutlinedButton(
                                  key: const Key('my-incidents-load-more'),
                                  onPressed: () =>
                                      unawaited(notifier.loadMore()),
                                  child: Text(l10n.myIncidentsLoadMoreAction),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.filter, required this.onChanged});

  final IncidentStatus? filter;
  final ValueChanged<IncidentStatus?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = <(IncidentStatus?, String, Key)>[
      (null, l10n.myIncidentsFilterAll, const Key('my-incidents-filter-all')),
      (
        IncidentStatus.pending,
        incidentStatusLabel(IncidentStatus.pending, l10n),
        const Key('my-incidents-filter-pending'),
      ),
      (
        IncidentStatus.assigned,
        incidentStatusLabel(IncidentStatus.assigned, l10n),
        const Key('my-incidents-filter-assigned'),
      ),
      (
        IncidentStatus.arrived,
        incidentStatusLabel(IncidentStatus.arrived, l10n),
        const Key('my-incidents-filter-arrived'),
      ),
      (
        IncidentStatus.resolved,
        incidentStatusLabel(IncidentStatus.resolved, l10n),
        const Key('my-incidents-filter-resolved'),
      ),
    ];
    return SingleChildScrollView(
      key: const Key('my-incidents-filter-bar'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          for (final (value, label, key) in options) ...[
            ChoiceChip(
              key: key,
              label: Text(label),
              selected: filter == value,
              onSelected: (_) => onChanged(value),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}
