import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Non-interactive map preview pinned at the incident location.
class IncidentLocationMap extends StatelessWidget {
  const IncidentLocationMap({
    super.key,
    required this.point,
    required this.tileProvider,
  });

  static const double height = 200;

  final GeoPoint point;
  final TileProvider tileProvider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final center = LatLng(point.latitude, point.longitude);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.incidentLocationMapSemantics,
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: SizedBox(
          height: height,
          child: FlutterMap(
            key: const Key('incident-location-map'),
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
              MarkerLayer(
                markers: [
                  Marker(
                    point: center,
                    width: 40,
                    height: 40,
                    alignment: Alignment.topCenter,
                    child: Icon(
                      Icons.location_on,
                      key: const Key('incident-location-pin'),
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
