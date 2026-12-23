import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_dialog.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/screens/settings_screen.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/active_assignment_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/operator_duty_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/widgets/operator_nav_bar.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Operator Settings (`Settings, operator` in Penpot) with the duty-aware
/// sign-out rules: confirming while on duty, blocked during a mission.
class OperatorSettingsScreen extends ConsumerWidget {
  const OperatorSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final status = ref
        .watch(operatorDutyControllerProvider)
        .value
        ?.operator
        ?.status;
    final hasActiveAssignment =
        ref.watch(activeAssignmentControllerProvider).value?.assignment != null;
    final onMission = status == OperatorStatus.onMission || hasActiveAssignment;
    final onDuty = status != null && status.isOnDuty && !onMission;

    return SettingsScreen(
      bottomNavigationBar: const OperatorNavBar(selectedIndex: 2),
      signOutEnabled: !onMission,
      signOutDisabledHint: onMission ? l10n.settingsResolveMissionHint : null,
      onConfirmSignOut: onDuty
          ? (context) => showAppConfirmDialog(
              context,
              title: l10n.settingsSignOutOnDutyTitle,
              message: l10n.settingsSignOutOnDutyMessage,
              confirmLabel: l10n.settingsGoOffDutyAndSignOut,
              cancelLabel: l10n.settingsStaySignedIn,
            )
          : null,
    );
  }
}
