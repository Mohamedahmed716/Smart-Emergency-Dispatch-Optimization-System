import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_status.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/operator_status_label.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Current duty status, the duty switch, and the realtime connection.
class OperatorStatusCard extends StatelessWidget {
  const OperatorStatusCard({
    super.key,
    required this.operator,
    required this.isUpdating,
    required this.connectionStatus,
    required this.onDutyChanged,
  });

  final Operator operator;
  final bool isUpdating;
  final RealtimeConnectionStatus connectionStatus;
  final ValueChanged<bool> onDutyChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final onMission = operator.status == OperatorStatus.onMission;
    final enabled = !isUpdating && !onMission;
    return Card(
      key: const Key('operator-duty-card'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    operatorStatusLabel(operator.status, l10n),
                    key: const Key('operator-duty-status'),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                _ConnectionChip(status: connectionStatus),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            SwitchListTile(
              key: const Key('operator-duty-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(
                operator.status.isOnDuty
                    ? l10n.operatorGoOffDutyAction
                    : l10n.operatorGoOnDutyAction,
              ),
              subtitle: Text(l10n.operatorDutyHint),
              value: operator.status.isOnDuty,
              onChanged: enabled ? onDutyChanged : null,
            ),
            if (isUpdating) ...[
              const SizedBox(height: AppSpacing.sm),
              const LinearProgressIndicator(key: Key('operator-duty-updating')),
            ],
          ],
        ),
      ),
    );
  }
}

class _ConnectionChip extends StatelessWidget {
  const _ConnectionChip({required this.status});

  final RealtimeConnectionStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final (label, color) = switch (status) {
      RealtimeConnectionStatus.connected => (
        l10n.operatorConnectionLive,
        theme.colorScheme.primary,
      ),
      RealtimeConnectionStatus.connecting => (
        l10n.operatorConnectionReconnecting,
        theme.colorScheme.tertiary,
      ),
      RealtimeConnectionStatus.disconnected => (
        l10n.operatorConnectionDisconnected,
        theme.colorScheme.error,
      ),
    };
    return Semantics(
      label: label,
      child: Row(
        key: const Key('operator-connection-status'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: AppSpacing.sm, color: color),
          const SizedBox(width: AppSpacing.xs),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
