import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/incident_status.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_segmented_control.dart';
import 'package:smart_dispatch_mobile/core/widgets/filter_control.dart';
import 'package:smart_dispatch_mobile/core/widgets/incident_card.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_label.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/incident_status_label.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/my_incidents_controller.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/routes/citizen_routes.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/citizen_nav_bar.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

enum _IncidentsFilter { all, open, resolved }

/// Citizen's full incident list (`My incidents` in Penpot) with All / Open /
/// Resolved filter and Open vs Resolved card styles.
class MyIncidentsScreen extends ConsumerStatefulWidget {
  const MyIncidentsScreen({super.key});

  @override
  ConsumerState<MyIncidentsScreen> createState() => _MyIncidentsScreenState();
}

class _MyIncidentsScreenState extends ConsumerState<MyIncidentsScreen> {
  final _scrollController = ScrollController();
  _IncidentsFilter _filter = _IncidentsFilter.all;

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
      unawaited(ref.read(myIncidentsProvider(null).notifier).loadMore());
    }
  }

  void _openReport() => const ReportIncidentRoute().go(context);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final styles = context.appTextStyles;
    final incidents = ref.watch(myIncidentsProvider(null));
    final notifier = ref.read(myIncidentsProvider(null).notifier);

    return Scaffold(
      key: const Key('my-incidents-screen'),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Text(
                l10n.myIncidentsTitle,
                style: styles.title.copyWith(color: colors.ink),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: FilterControl<_IncidentsFilter>(
                key: const Key('my-incidents-filter-bar'),
                options: [
                  SegmentOption(
                    value: _IncidentsFilter.all,
                    label: l10n.myIncidentsFilterAll,
                  ),
                  SegmentOption(
                    value: _IncidentsFilter.open,
                    label: l10n.myIncidentsFilterOpen,
                  ),
                  SegmentOption(
                    value: _IncidentsFilter.resolved,
                    label: l10n.myIncidentsFilterResolved,
                  ),
                ],
                selected: _filter,
                onChanged: (value) => setState(() => _filter = value),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Expanded(
              child: incidents.when(
                loading: () => LoadingView(
                  skeleton: ListView.builder(
                    key: const Key('my-incidents-loading'),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: 3,
                    itemBuilder: (context, index) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Container(
                        height: 152,
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(AppRadii.card),
                          border: Border.all(color: colors.line),
                        ),
                      ),
                    ),
                  ),
                ),
                error: (error, _) => ErrorView(
                  failure: error is Failure
                      ? error
                      : UnexpectedFailure(cause: error),
                  onRetry: () => ref.invalidate(myIncidentsProvider(null)),
                ),
                data: (state) {
                  final openItems = state.items
                      .where((i) => i.status != IncidentStatus.resolved)
                      .toList();
                  final resolvedItems = state.items
                      .where((i) => i.status == IncidentStatus.resolved)
                      .toList();
                  final visibleOpen = _filter == _IncidentsFilter.resolved
                      ? const <Incident>[]
                      : openItems;
                  final visibleResolved = _filter == _IncidentsFilter.open
                      ? const <Incident>[]
                      : resolvedItems;

                  if (visibleOpen.isEmpty && visibleResolved.isEmpty) {
                    return RefreshIndicator(
                      onRefresh: notifier.refresh,
                      child: ListView(
                        key: const Key('my-incidents-empty-list'),
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          EmptyState(
                            key: const Key('citizen-home-empty'),
                            title: l10n.myIncidentsEmptyTitle,
                            message: _filter == _IncidentsFilter.all
                                ? l10n.myIncidentsEmptyMessage
                                : l10n.myIncidentsFilteredEmpty,
                            actionLabel: _filter == _IncidentsFilter.all
                                ? l10n.reportIncidentAction
                                : l10n.myIncidentsClearFilterAction,
                            onAction: _filter == _IncidentsFilter.all
                                ? _openReport
                                : () => setState(
                                    () => _filter = _IncidentsFilter.all,
                                  ),
                          ),
                        ],
                      ),
                    );
                  }

                  return RefreshIndicator(
                    onRefresh: notifier.refresh,
                    child: ListView(
                      key: const Key('my-incidents-list'),
                      controller: _scrollController,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        if (state.refreshError != null) ...[
                          Text(
                            failureMessage(state.refreshError!, l10n),
                            key: const Key('my-incidents-refresh-error'),
                            textAlign: TextAlign.center,
                            style: styles.meta.copyWith(color: colors.danger),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        if (visibleOpen.isNotEmpty) ...[
                          Text(
                            l10n.myIncidentsFilterOpen,
                            style: styles.heading.copyWith(color: colors.ink),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          for (final item in visibleOpen) ...[
                            IncidentCard(
                              key: Key('incident-tile-${item.id}'),
                              referenceLabel:
                                  '#${item.id.toString().padLeft(4, '0')}',
                              severity: item.severity,
                              description: item.description,
                              reportedAt: item.createdAt,
                              assignedAt: item.assignedAt,
                              arrivedAt: item.arrivedAt,
                              resolvedAt: item.resolvedAt,
                              onTap: () => unawaited(
                                IncidentDetailRoute(id: item.id)
                                    .push<Object?>(context),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
                        ],
                        if (visibleResolved.isNotEmpty) ...[
                          if (visibleOpen.isNotEmpty)
                            const SizedBox(height: AppSpacing.sm),
                          Text(
                            l10n.myIncidentsFilterResolved,
                            style: styles.heading.copyWith(color: colors.ink),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          for (final item in visibleResolved) ...[
                            IncidentCardResolved(
                              key: Key('incident-tile-${item.id}'),
                              description: item.description,
                              resolvedLabel: incidentStatusLabel(
                                item.status,
                                l10n,
                              ),
                              severityAndTimeLabel:
                                  '${severityLabel(item.severity, l10n)} · ${_formatShortTime(item.resolvedAt ?? item.createdAt, l10n)}',
                              onTap: () => unawaited(
                                IncidentDetailRoute(id: item.id)
                                    .push<Object?>(context),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
                        ],
                        if (state.moreError != null)
                          AppButton(
                            key: const Key('my-incidents-load-more-retry'),
                            label: l10n.retry,
                            variant: AppButtonVariant.secondary,
                            onPressed: () => unawaited(notifier.loadMore()),
                          )
                        else if (state.hasMore)
                          AppButton(
                            key: const Key('my-incidents-load-more'),
                            label: l10n.myIncidentsLoadMoreAction,
                            variant: AppButtonVariant.secondary,
                            onPressed: () => unawaited(notifier.loadMore()),
                          ),
                        const SizedBox(height: AppSpacing.lg),
                        AppButton(
                          key: const Key('citizen-report-button'),
                          label: l10n.reportIncidentAction,
                          onPressed: _openReport,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const CitizenNavBar(selectedIndex: 1),
    );
  }

  String _formatShortTime(DateTime date, AppLocalizations l10n) =>
      DateFormat.MMMd(l10n.localeName).add_Hm().format(date.toLocal());
}
