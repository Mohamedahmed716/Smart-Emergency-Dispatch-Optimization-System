import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Non-interactive map preview with the pin fixed at the current fix.
class ReportLocationMap extends StatelessWidget {
  const ReportLocationMap({
    super.key,
    required this.fix,
    required this.tileProvider,
  });

  static const double height = 200;

  final LocationFix fix;
  final TileProvider tileProvider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final center = LatLng(fix.point.latitude, fix.point.longitude);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.reportLocationMapSemantics,
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: SizedBox(
          height: height,
          child: FlutterMap(
            key: const Key('report-location-map'),
            options: MapOptions(
              initialCenter: center,
              initialZoom: 15.5,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.none,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.dispatch.smart_dispatch_mobile',
                tileProvider: tileProvider,
              ),
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: center,
                    radius: fix.accuracyInMeters,
                    useRadiusInMeter: true,
                    color: theme.colorScheme.primary.withValues(alpha: 0.12),
                    borderColor: theme.colorScheme.primary.withValues(
                      alpha: 0.4,
                    ),
                    borderStrokeWidth: 1,
                  ),
                ],
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: center,
                    width: 40,
                    height: 40,
                    alignment: Alignment.topCenter,
                    child: Icon(
                      Icons.location_on,
                      key: const Key('report-location-pin'),
                      size: 40,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
              SimpleAttributionLayer.singleLink(
                text: l10n.mapAttributionOpenStreetMap,
                showFlutterMapPrefix: false,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                foregroundColor: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
