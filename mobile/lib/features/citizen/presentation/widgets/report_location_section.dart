import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/core/map/map_tile_provider.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/report_location_controller.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/report_location_state.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/report_location_map.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Location status and permission flow on the report screen.
class ReportLocationSection extends ConsumerWidget {
  const ReportLocationSection({super.key, required this.enabled});

  static const double lowAccuracyThresholdMeters = 50;

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final location = ref.watch(reportLocationControllerProvider);
    final controller = ref.read(reportLocationControllerProvider.notifier);
    final tileProvider = ref.watch(mapTileProviderProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.reportLocationSectionTitle,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        location.when(
          loading: () => const _LocatingNotice(),
          error: (error, _) => ErrorView(
            failure: error is Failure ? error : UnexpectedFailure(cause: error),
            onRetry: controller.refresh,
          ),
          data: (state) => switch (state) {
            ReportLocationReady(:final fix) => _ReadyLocation(
              fix: fix,
              enabled: enabled,
              tileProvider: tileProvider,
              onRefresh: controller.refresh,
            ),
            ReportLocationServiceDisabled() => _ActionCard(
              message: l10n.reportLocationServiceOff,
              actionLabel: l10n.reportLocationTurnOnAction,
              actionKey: const Key('report-location-open-location-settings'),
              onAction: enabled
                  ? () => unawaited(
                      _openSettings(context, controller.openLocationSettings),
                    )
                  : null,
            ),
            ReportLocationPermissionDenied() => _ActionCard(
              message: l10n.reportLocationExplanation,
              actionLabel: l10n.reportLocationAllowAction,
              actionKey: const Key('report-location-allow'),
              onAction: enabled
                  ? () => unawaited(controller.requestPermission())
                  : null,
            ),
            ReportLocationPermanentlyDenied() => _ActionCard(
              message: l10n.reportLocationPermanentlyDenied,
              actionLabel: l10n.reportLocationOpenSettings,
              actionKey: const Key('report-location-open-settings'),
              outlined: true,
              onAction: enabled
                  ? () => unawaited(
                      _openSettings(context, controller.openAppSettings),
                    )
                  : null,
            ),
          },
        ),
      ],
    );
  }

  Future<void> _openSettings(
    BuildContext context,
    Future<bool> Function() open,
  ) async {
    try {
      await open();
    } on Failure catch (failure) {
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failureMessage(failure, l10n))));
    }
  }
}

class _LocatingNotice extends StatelessWidget {
  const _LocatingNotice();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      key: const Key('report-location-loading'),
      children: [
        const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(l10n.reportLocationLocating)),
      ],
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.message,
    required this.actionLabel,
    required this.actionKey,
    required this.onAction,
    this.outlined = false,
  });

  final String message;
  final String actionLabel;
  final Key actionKey;
  final VoidCallback? onAction;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(message),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: AppSpacing.touchTarget,
          child: outlined
              ? OutlinedButton(
                  key: actionKey,
                  onPressed: onAction,
                  child: Text(actionLabel),
                )
              : FilledButton(
                  key: actionKey,
                  onPressed: onAction,
                  child: Text(actionLabel),
                ),
        ),
      ],
    );
  }
}

class _ReadyLocation extends StatelessWidget {
  const _ReadyLocation({
    required this.fix,
    required this.enabled,
    required this.tileProvider,
    required this.onRefresh,
  });

  final LocationFix fix;
  final bool enabled;
  final TileProvider tileProvider;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final meters = fix.accuracyInMeters.round();
    final lowAccuracy =
        fix.accuracyInMeters > ReportLocationSection.lowAccuracyThresholdMeters;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportLocationMap(fix: fix, tileProvider: tileProvider),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.reportLocationAccuracy(meters),
                key: const Key('report-location-accuracy'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            IconButton(
              key: const Key('report-location-refresh'),
              tooltip: l10n.reportLocationRefreshTooltip,
              onPressed: enabled ? onRefresh : null,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        if (lowAccuracy)
          Text(
            l10n.reportLocationLowAccuracyHint,
            key: const Key('report-location-low-accuracy-hint'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
      ],
    );
  }
}
