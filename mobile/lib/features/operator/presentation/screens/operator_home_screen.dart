import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_controller.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/widgets/sign_out_button.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/active_assignment_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/mission_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/operator_duty_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/operator_location_sender.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/routes/operator_routes.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/widgets/active_mission_card.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/widgets/operator_location_banners.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/widgets/operator_status_card.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Operator home: duty toggle, connection and location publishing state.
class OperatorHomeScreen extends ConsumerWidget {
  const OperatorHomeScreen({super.key});

  static const Duration _locationPeriod = Duration(milliseconds: 2500);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final duty = ref.watch(operatorDutyControllerProvider);
    final sender = ref.watch(operatorLocationSenderProvider(_locationPeriod));
    final connection = ref.watch(realtimeConnectionControllerProvider);
    final activeAssignment = ref.watch(activeAssignmentControllerProvider);
    final assignment = activeAssignment.value?.assignment;

    // A newly created assignment (or one restored on load/reconnect)
    // opens the mission at once. Backing out of the mission does not
    // retrigger this: only an assignment-id transition navigates.
    ref.listen(activeAssignmentControllerProvider, (previous, next) {
      final before = previous?.value?.assignment;
      final after = next.value?.assignment;
      if (after == null || after.id == before?.id) return;
      // Only push from home itself: when the app opens directly on
      // the mission route, this screen still sits underneath it in
      // the stack and must not push a second copy.
      final currentPath = GoRouter.of(context)
          .routerDelegate
          .currentConfiguration
          .uri
          .path;
      if (currentPath != '/operator') return;
      // Defer to after the frame: pushing synchronously inside the
      // provider notification is dropped by go_router.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        unawaited(const MissionRoute().push<Object?>(context));
      });
    });

    return Scaffold(
      key: const Key('operator-home-screen'),
      appBar: AppBar(
        title: Text(l10n.operatorHomeTitle),
        actions: const [SignOutButton()],
      ),
      body: duty.error != null && duty.value?.operator == null
          ? ErrorView(
              failure: duty.error is Failure
                  ? duty.error! as Failure
                  : UnexpectedFailure(cause: duty.error),
              onRetry: () => ref.invalidate(operatorDutyControllerProvider),
            )
          : duty.when(
              loading: () => _LoadingDuty(),
              error: (error, _) => ErrorView(
                failure: error is Failure
                    ? error
                    : UnexpectedFailure(cause: error),
                onRetry: () => ref.invalidate(operatorDutyControllerProvider),
              ),
              data: (state) {
                final operator = state.operator;
                if (operator == null) return _LoadingDuty();
                final blockedFailure =
                    sender.blockedFailure ?? state.locationBlockedFailure;
                final toggleError = state.actionFailure;
                return ListView(
                  key: const Key('operator-home-content'),
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    OperatorStatusCard(
                      operator: operator,
                      isUpdating: state.isUpdating,
                      connectionStatus: connection,
                      onDutyChanged: (onDuty) => unawaited(
                        ref
                            .read(operatorDutyControllerProvider.notifier)
                            .setStatus(
                              onDuty
                                  ? OperatorStatus.available
                                  : OperatorStatus.offDuty,
                            ),
                      ),
                    ),
                    if (assignment != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      ActiveMissionCard(
                        assignment: assignment,
                        onTap: () => unawaited(
                          const MissionRoute().push<Object?>(context),
                        ),
                      ),
                    ],
                    if (toggleError != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        toggleError is ConflictFailure &&
                                toggleError.serverCode == 'OPERATOR_BUSY'
                            ? l10n.operatorBusyConflict
                            : failureMessage(toggleError, l10n),
                        key: const Key('operator-duty-error'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    OperatorLocationBanners(
                      showNotSending: sender.showNotSending,
                      blockedFailure: blockedFailure,
                      onRequestPermission: () =>
                          unawaited(_requestPermission(context, ref)),
                      onOpenAppSettings: () => unawaited(
                        _openSettings(
                          context,
                          ref,
                          ref.read(locationRepositoryProvider).openAppSettings,
                        ),
                      ),
                      onOpenLocationSettings: () => unawaited(
                        _openSettings(
                          context,
                          ref,
                          ref
                              .read(locationRepositoryProvider)
                              .openLocationSettings,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }

  Future<void> _requestPermission(BuildContext context, WidgetRef ref) async {
    try {
      final permission = await ref
          .read(locationRepositoryProvider)
          .requestPermission();
      if (!context.mounted) return;
      if (permission == LocationPermissionState.granted) {
        ref.read(operatorDutyControllerProvider.notifier).clearLocationBlock();
        ref
            .read(operatorLocationSenderProvider(_locationPeriod).notifier)
            .permissionGranted();
        ref
            .read(missionControllerProvider.notifier)
            .restartLocationSubscription();
      }
    } on Failure catch (failure) {
      if (!context.mounted) return;
      _showFailure(context, failure);
    }
  }

  Future<void> _openSettings(
    BuildContext context,
    WidgetRef ref,
    Future<bool> Function() open,
  ) async {
    try {
      await open();
    } on Failure catch (failure) {
      if (!context.mounted) return;
      _showFailure(context, failure);
    }
  }

  void _showFailure(BuildContext context, Failure failure) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failureMessage(failure, l10n))));
  }
}

class _LoadingDuty extends StatelessWidget {
  const _LoadingDuty();

  @override
  Widget build(BuildContext context) {
    return LoadingView(
      skeleton: ListView(
        key: const Key('operator-duty-loading'),
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Card(
            child: SizedBox(
              height: 160,
              child: Text(AppLocalizations.of(context).loading),
            ),
          ),
        ],
      ),
    );
  }
}
