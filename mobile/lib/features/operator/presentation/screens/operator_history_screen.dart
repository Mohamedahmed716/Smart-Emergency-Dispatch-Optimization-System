import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/incident_card.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_label.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/incident_status_label.dart';
import 'package:smart_dispatch_mobile/core/domain/incident_status.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/operator_history_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/widgets/operator_nav_bar.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Operator resolved-mission history (`Operator history` in Penpot),
/// grouped by day with resolved cards.
class OperatorHistoryScreen extends ConsumerWidget {
  const OperatorHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final styles = context.appTextStyles;
    final history = ref.watch(operatorHistoryProvider);
    final notifier = ref.read(operatorHistoryProvider.notifier);

    return Scaffold(
      key: const Key('operator-history-screen'),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: notifier.refresh,
          child: history.when(
            loading: () => LoadingView(
              skeleton: ListView.builder(
                key: const Key('operator-history-loading'),
                padding: const EdgeInsets.all(AppSpacing.lg),
                itemCount: 3,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Container(
                    height: 107,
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
              onRetry: () => ref.invalidate(operatorHistoryProvider),
            ),
            data: (page) {
              if (page.items.isEmpty) {
                return ListView(
                  key: const Key('operator-history-empty-list'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    Text(
                      l10n.navHistory,
                      style: styles.title.copyWith(color: colors.ink),
                    ),
                    EmptyState(
                      key: const Key('operator-history-empty'),
                      title: l10n.operatorHistoryEmptyTitle,
                      message: l10n.operatorHistoryEmptyMessage,
                    ),
                  ],
                );
              }
              final groups = _groupByDay(page.items, l10n);
              return ListView(
                key: const Key('operator-history-list'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  Text(
                    l10n.navHistory,
                    style: styles.title.copyWith(color: colors.ink),
                  ),
                  for (final (heading, items) in groups) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      heading,
                      style: styles.heading.copyWith(color: colors.ink),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    for (final item in items) ...[
                      IncidentCardResolved(
                        key: Key('operator-history-${item.id}'),
                        description: item.incident.description,
                        resolvedLabel: incidentStatusLabel(
                          IncidentStatus.resolved,
                          l10n,
                        ),
                        severityAndTimeLabel:
                            '${severityLabel(item.incident.severity, l10n)} · ${_timeLabel(item, l10n)}',
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                  ],
                ],
              );
            },
          ),
        ),
      ),
      bottomNavigationBar: const OperatorNavBar(selectedIndex: 1),
    );
  }

  String _timeLabel(Assignment assignment, AppLocalizations l10n) {
    final at =
        assignment.resolvedAt ??
        assignment.assignedAt ??
        assignment.incident.createdAt;
    return DateFormat.Hm(l10n.localeName).format(at.toLocal());
  }

  List<(String, List<Assignment>)> _groupByDay(
    List<Assignment> items,
    AppLocalizations l10n,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final groups = <String, List<Assignment>>{};
    final order = <String>[];
    for (final item in items) {
      final at = (item.resolvedAt ?? item.assignedAt ?? item.incident.createdAt)
          .toLocal();
      final day = DateTime(at.year, at.month, at.day);
      final heading = day == today
          ? l10n.operatorHistoryToday
          : day == yesterday
          ? l10n.operatorHistoryYesterday
          : DateFormat.MMMd(l10n.localeName).format(at);
      if (!groups.containsKey(heading)) {
        groups[heading] = [];
        order.add(heading);
      }
      groups[heading]!.add(item);
    }
    return [for (final heading in order) (heading, groups[heading]!)];
  }
}
