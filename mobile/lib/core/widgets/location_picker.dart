import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';

/// Interactive map for choosing the incident location, inside the
/// design-system bordered card: 180-high map (mapLand background,
/// accuracy disc at the GPS fix, draggable Penpot pin) over a caption
/// block (label above meta accuracy text). Reports pin moves through
/// [onPinMoved].
class LocationPicker extends StatefulWidget {
  const LocationPicker({
    super.key,
    required this.gpsPoint,
    required this.pinPoint,
    required this.accuracyMeters,
    required this.onPinMoved,
    required this.tileProvider,
    required this.hintLabel,
    required this.accuracyLabel,
    required this.attributionLabel,
    this.mapKey,
    this.enabled = true,
  });

  final GeoPoint gpsPoint;
  final GeoPoint pinPoint;
  final double accuracyMeters;
  final ValueChanged<GeoPoint> onPinMoved;
  final TileProvider tileProvider;
  final String hintLabel;
  final String accuracyLabel;
  final String attributionLabel;
  final Key? mapKey;
  final bool enabled;

  @override
  State<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPicker> {
  final MapController _controller = MapController();
  final GlobalKey _mapKey = GlobalKey();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  LatLng _latLngOf(GeoPoint point) => LatLng(point.latitude, point.longitude);

  void _moveToGlobal(Offset globalPosition) {
    final box = _mapKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return;
    final local = box.globalToLocal(globalPosition);
    final latLng = _controller.camera.screenOffsetToLatLng(local);
    widget.onPinMoved(
      GeoPoint(latitude: latLng.latitude, longitude: latLng.longitude),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 180,
            child: GestureDetector(
              key: _mapKey,
              onTapDown: widget.enabled
                  ? (details) => _moveToGlobal(details.globalPosition)
                  : null,
              child: FlutterMap(
                key: widget.mapKey,
                mapController: _controller,
                options: MapOptions(
                  initialCenter: _latLngOf(widget.pinPoint),
                  initialZoom: 15.5,
                  backgroundColor: colors.mapLand,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.none,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.dispatch.smart_dispatch_mobile',
                    tileProvider: widget.tileProvider,
                  ),
                  CircleLayer(
                    circles: [
                      CircleMarker(
                        point: _latLngOf(widget.gpsPoint),
                        radius: widget.accuracyMeters,
                        useRadiusInMeter: true,
                        color: colors.accuracy,
                      ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _latLngOf(widget.pinPoint),
                        width: 40,
                        height: 40,
                        alignment: Alignment.topCenter,
                        child: GestureDetector(
                          onPanUpdate: widget.enabled
                              ? (details) =>
                                    _moveToGlobal(details.globalPosition)
                              : null,
                          child: SvgPicture.asset(
                            'assets/icons/pin.svg',
                            width: 26.7,
                            height: 36.7,
                            colorFilter: ColorFilter.mode(
                              colors.action,
                              BlendMode.srcIn,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SimpleAttributionLayer.singleLink(
                    text: widget.attributionLabel,
                    showFlutterMapPrefix: false,
                    backgroundColor: colors.mapLand,
                    foregroundColor: colors.ink2,
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.hintLabel,
                  style: context.appTextStyles.label.copyWith(
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.accuracyLabel,
                  style: context.appTextStyles.meta.copyWith(
                    color: colors.ink2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
