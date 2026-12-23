import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/core/map/map_tile_provider.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_banner.dart';
import 'package:smart_dispatch_mobile/core/widgets/location_picker.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/report_location_controller.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/report_location_state.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Location status, permission flow, and draggable-pin map on the report
/// screen.
class ReportLocationSection extends ConsumerWidget {
  const ReportLocationSection({
    super.key,
    required this.enabled,
    required this.pinPoint,
    required this.onPinMoved,
  });

  static const double lowAccuracyThresholdMeters = 50;

  final bool enabled;
  final GeoPoint? pinPoint;
  final ValueChanged<GeoPoint> onPinMoved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final location = ref.watch(reportLocationControllerProvider);
    final controller = ref.read(reportLocationControllerProvider.notifier);
    final tileProvider = ref.watch(mapTileProviderProvider);

    return location.when(
      loading: () => const _LocatingNotice(),
      error: (error, _) => ErrorView(
        failure: error is Failure ? error : UnexpectedFailure(cause: error),
        onRetry: controller.refresh,
      ),
      data: (state) => switch (state) {
        ReportLocationReady(:final fix) => _ReadyLocation(
          fix: fix,
          pinPoint: pinPoint ?? fix.point,
          enabled: enabled,
          tileProvider: tileProvider,
          onPinMoved: onPinMoved,
        ),
        ReportLocationServiceDisabled() => _NeededContent(
          body: l10n.reportLocationServiceOff,
        ),
        ReportLocationPermissionDenied() => _NeededContent(
          body: l10n.reportLocationNeededBody,
        ),
        ReportLocationPermanentlyDenied() => _NeededContent(
          body: l10n.reportLocationBlockedBody,
        ),
      },
    );
  }
}

class _LocatingNotice extends StatelessWidget {
  const _LocatingNotice();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return Container(
      key: const Key('report-location-loading'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.line),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: colors.action,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              l10n.reportLocationLocating,
              style: context.appTextStyles.body.copyWith(color: colors.ink2),
            ),
          ),
        ],
      ),
    );
  }
}

/// `Location needed` content (Penpot): heading and explanation while
/// location access is missing. The action itself is the docked button
/// on the report screen, matching the board layout.
class _NeededContent extends StatelessWidget {
  const _NeededContent({required this.body});

  final String body;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final styles = context.appTextStyles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.reportLocationNeededTitle,
          style: styles.title.copyWith(color: colors.ink),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(body, style: styles.body.copyWith(color: colors.ink2)),
      ],
    );
  }
}

class _ReadyLocation extends StatelessWidget {
  const _ReadyLocation({
    required this.fix,
    required this.pinPoint,
    required this.enabled,
    required this.tileProvider,
    required this.onPinMoved,
  });

  final LocationFix fix;
  final GeoPoint pinPoint;
  final bool enabled;
  final TileProvider tileProvider;
  final ValueChanged<GeoPoint> onPinMoved;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final meters = fix.accuracyInMeters.round();
    final lowAccuracy =
        fix.accuracyInMeters > ReportLocationSection.lowAccuracyThresholdMeters;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (lowAccuracy) ...[
          AppBanner(
            key: const Key('report-location-low-accuracy-hint'),
            variant: AppBannerVariant.weakGps,
            message: l10n.reportWeakGpsBanner,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        LocationPicker(
          gpsPoint: fix.point,
          pinPoint: pinPoint,
          accuracyMeters: fix.accuracyInMeters,
          onPinMoved: onPinMoved,
          tileProvider: tileProvider,
          hintLabel: l10n.reportLocationHint,
          accuracyLabel: l10n.reportLocationAccurateAbout(meters),
          attributionLabel: l10n.mapOsmAttribution,
          mapKey: const Key('report-location-map'),
          enabled: enabled,
        ),
      ],
    );
  }
}
