import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';
import 'package:smart_dispatch_mobile/core/widgets/incident_card.dart';
import 'package:smart_dispatch_mobile/core/widgets/incident_status_label.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/incident_status_label.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/my_incidents_controller.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/relative_time.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/routes/citizen_routes.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/citizen_nav_bar.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Citizen home screen (`Citizen home` in Penpot): greeting, latest active
/// incident card, primary Report action, and compact Recent rows.
class CitizenHomeScreen extends ConsumerWidget {
  const CitizenHomeScreen({super.key});

  String _firstName(String? fullName, AppLocalizations l10n) {
    final trimmed = fullName?.trim() ?? '';
    if (trimmed.isEmpty) return l10n.citizenHomeFallbackName;
    return trimmed.split(RegExp(r'\s+')).first;
  }

  String _initials(String? fullName) {
    final trimmed = fullName?.trim() ?? '';
    if (trimmed.isEmpty) return '';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final styles = context.appTextStyles;
    final user = ref.watch(currentUserProvider);
    final incidents = ref.watch(myIncidentsProvider(null));
    final notifier = ref.read(myIncidentsProvider(null).notifier);
    final isSignedInRealtime = ref.watch(realtimeSessionSignalProvider) != null;
    final realtimeStatus = ref.watch(realtimeConnectionControllerProvider);
    final isOffline =
        isSignedInRealtime &&
        realtimeStatus == RealtimeConnectionStatus.disconnected;

    final initials = _initials(user?.name);
    final items = incidents.value?.items ?? const <Incident>[];
    final active = items
        .where((i) => i.status != IncidentStatus.resolved)
        .firstOrNull;
    final recent = items
        .where((i) => active == null || i.id != active.id)
        .take(3)
        .toList();

    return Scaffold(
      key: const Key('citizen-home-screen'),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: notifier.refresh,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.citizenGreeting(_firstName(user?.name, l10n)),
                      style: styles.title.copyWith(color: colors.ink),
                    ),
                  ),
                  if (initials.isNotEmpty)
                    InkWell(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      onTap: () => const CitizenSettingsRoute().go(context),
                      child: Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(AppRadii.control),
                          border: Border.all(color: colors.line),
                        ),
                        child: Text(
                          initials,
                          style: styles.label.copyWith(color: colors.action),
                        ),
                      ),
                    ),
                ],
              ),
              if (isOffline) ...[
                const SizedBox(height: AppSpacing.lg),
                AppBanner(
                  variant: AppBannerVariant.offline,
                  message: l10n.offlineBanner,
                ),
              ],
              if (incidents.isLoading && incidents.value == null) ...[
                const SizedBox(height: AppSpacing.xl),
                LoadingView(
                  skeleton: Container(
                    key: const Key('my-incidents-loading'),
                    height: 152,
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      border: Border.all(color: colors.line),
                    ),
                  ),
                ),
              ] else if (incidents.hasError && incidents.value == null) ...[
                const SizedBox(height: AppSpacing.xl),
                ErrorView(
                  failure: incidents.error is Failure
                      ? incidents.error! as Failure
                      : UnexpectedFailure(cause: incidents.error),
                  onRetry: () => ref.invalidate(myIncidentsProvider(null)),
                ),
              ] else if (active != null) ...[
                const SizedBox(height: AppSpacing.xl),
                Text(
                  l10n.citizenLatestActiveTitle,
                  style: styles.heading.copyWith(color: colors.ink),
                ),
                const SizedBox(height: AppSpacing.md),
                IncidentCard(
                  key: Key('incident-tile-${active.id}'),
                  referenceLabel: '#${active.id.toString().padLeft(4, '0')}',
                  severity: active.severity,
                  description: active.description,
                  reportedAt: active.createdAt,
                  assignedAt: active.assignedAt,
                  arrivedAt: active.arrivedAt,
                  resolvedAt: active.resolvedAt,
                  onTap: () => unawaited(
                    IncidentDetailRoute(id: active.id).push<Object?>(context),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                key: const Key('citizen-report-button'),
                label: l10n.reportIncidentAction,
                onPressed: () => const ReportIncidentRoute().go(context),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.citizenLocationSharedHint,
                style: styles.meta.copyWith(color: colors.ink2),
                textAlign: TextAlign.center,
              ),
              if (recent.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.citizenRecentTitle,
                        style: styles.heading.copyWith(color: colors.ink),
                      ),
                    ),
                    TextButton(
                      onPressed: () => const MyIncidentsRoute().go(context),
                      child: Text(l10n.citizenSeeAll),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final item in recent) ...[
                  RecentRow(
                    key: Key('incident-tile-${item.id}'),
                    description: item.description,
                    relativeLabel: relativeIncidentTime(item.createdAt, l10n),
                    statusKind: _statusKind(item.status),
                    statusLabel: item.status == IncidentStatus.pending
                        ? l10n.citizenWaitingForUnit
                        : incidentStatusLabel(item.status, l10n),
                    onTap: () => unawaited(
                      IncidentDetailRoute(id: item.id).push<Object?>(context),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: const CitizenNavBar(selectedIndex: 0),
    );
  }

  IncidentStatusKind _statusKind(IncidentStatus status) => switch (status) {
    IncidentStatus.pending => IncidentStatusKind.waiting,
    IncidentStatus.assigned => IncidentStatusKind.assigned,
    IncidentStatus.arrived => IncidentStatusKind.arrived,
    IncidentStatus.resolved => IncidentStatusKind.resolved,
  };
}
