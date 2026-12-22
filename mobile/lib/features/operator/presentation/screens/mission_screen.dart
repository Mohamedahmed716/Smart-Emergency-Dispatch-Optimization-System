import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/core/map/map_tile_provider.dart';
import 'package:smart_dispatch_mobile/core/theme/app_severity.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_badge.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_label.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/mission_route_math.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/mission_state.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/active_assignment_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/mission_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/operator_duty_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/operator_location_sender.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/widgets/operator_location_banners.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/widgets/operator_marker_animator.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Full-screen mission map: the operator moving toward the incident
/// along the drawn route, with the incident summary in a bottom sheet.
class MissionScreen extends ConsumerStatefulWidget {
  const MissionScreen({super.key});

  @override
  ConsumerState<MissionScreen> createState() => _MissionScreenState();
}

class _MissionScreenState extends ConsumerState<MissionScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _locationPeriod = Duration(milliseconds: 2500);

  final MapController _mapController = MapController();
  final OperatorMarkerAnimator _animator = OperatorMarkerAnimator();
  late final AnimationController _ticker;

  bool _following = true;
  bool _cameraFitted = false;
  LocationFix? _lastFix;

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(vsync: this, duration: _animator.duration)
      ..addListener(_onTick);
  }

  void _onTick() {
    if (!mounted) return;
    setState(() {});
    final position = _animator.positionNow();
    if (_following && position != null) {
      _mapController.move(
        LatLng(position.latitude, position.longitude),
        _mapController.camera.zoom,
      );
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final active = ref.watch(activeAssignmentControllerProvider);
    final mission = ref.watch(missionControllerProvider);
    final sender = ref.watch(operatorLocationSenderProvider(_locationPeriod));
    final tileProvider = ref.watch(mapTileProviderProvider);

    ref.listen(missionControllerProvider, (_, next) {
      final fix = next.fix;
      if (fix == null || fix == _lastFix) return;
      final previousFix = _lastFix;
      _lastFix = fix;
      _animator.retarget(
        fix.point,
        headingDegrees: missionHeadingDegrees(
          previous: previousFix,
          current: fix,
        ),
      );
      _ticker.forward(from: 0);
      _maybeFitCamera(next);
    });

    ref.listen(activeAssignmentControllerProvider, (previous, next) {
      final before = previous?.value?.assignment;
      final after = next.value?.assignment;
      if (before != null && after == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/operator');
          }
        });
      }
    });

    return Scaffold(
      key: const Key('mission-screen'),
      appBar: AppBar(title: Text(l10n.missionTitle)),
      body: active.when(
        loading: () => LoadingView(
          skeleton: SizedBox(
            key: const Key('mission-loading'),
            height: double.infinity,
            child: ColoredBox(
              color: theme.colorScheme.surfaceContainerHighest,
              child: Center(child: Text(l10n.loading)),
            ),
          ),
        ),
        error: (error, _) => ErrorView(
          failure: error is Failure ? error : UnexpectedFailure(cause: error),
          onRetry: () => ref.invalidate(activeAssignmentControllerProvider),
        ),
        data: (state) {
          final assignment = state.assignment;
          if (assignment == null) {
            return EmptyView(
              message: l10n.operatorHomeEmpty,
              onRefresh: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/operator');
                }
              },
            );
          }
          return Stack(
            children: [
              _MissionMap(
                key: const Key('mission-map'),
                mapController: _mapController,
                assignment: assignment,
                mission: mission,
                animatedPoint: _animator.positionNow() ?? mission.fix?.point,
                headingDegrees: _animator.headingNow(),
                tileProvider: tileProvider,
                onUserPan: () {
                  if (_following) setState(() => _following = false);
                },
              ),
              if (mission.fix == null)
                Positioned(
                  top: AppSpacing.md,
                  left: AppSpacing.md,
                  right: AppSpacing.md,
                  child: _NoticeCard(
                    key: const Key('mission-waiting-location'),
                    text: l10n.missionWaitingForLocation,
                  ),
                ),
              if (state.refreshFailure != null) ...[
                Positioned(
                  top: AppSpacing.md,
                  left: AppSpacing.md,
                  right: AppSpacing.md,
                  child: _NoticeCard(
                    key: const Key('mission-refresh-failed'),
                    text: l10n.missionRefreshFailed,
                  ),
                ),
              ],
              Positioned(
                top: AppSpacing.md,
                left: AppSpacing.md,
                right: AppSpacing.md,
                child: OperatorLocationBanners(
                  showNotSending: sender.showNotSending,
                  blockedFailure: sender.blockedFailure,
                  onRequestPermission: () =>
                      unawaited(_requestPermission(context)),
                  onOpenAppSettings: () => unawaited(
                    _openSettings(
                      context,
                      ref.read(locationRepositoryProvider).openAppSettings,
                    ),
                  ),
                  onOpenLocationSettings: () => unawaited(
                    _openSettings(
                      context,
                      ref.read(locationRepositoryProvider).openLocationSettings,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: AppSpacing.md,
                bottom: _sheetClearance(context),
                child: FloatingActionButton(
                  key: const Key('mission-recentre-button'),
                  tooltip: l10n.missionRecentreAction,
                  onPressed: _recentre,
                  child: const Icon(Icons.my_location),
                ),
              ),
              Positioned(
                left: AppSpacing.md,
                right: AppSpacing.md,
                bottom: AppSpacing.md,
                child: _MissionSheet(assignment: assignment, mission: mission),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Space above the bottom edge reserved for the sheet, so the
  /// recenter button sits just above it.
  double _sheetClearance(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return AppSpacing.md + AppSpacing.xxl * 3 * textScale;
  }

  void _maybeFitCamera(MissionState? mission) {
    if (_cameraFitted) return;
    final assignment = mission?.assignment;
    final fix = mission?.fix;
    if (assignment == null || fix == null) return;
    _cameraFitted = true;
    final incident = assignment.incident.location;
    final operator = fix.point;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints([
            LatLng(operator.latitude, operator.longitude),
            LatLng(incident.latitude, incident.longitude),
          ]),
          padding: const EdgeInsets.all(AppSpacing.xxl * 2),
        ),
      );
    });
  }

  void _recentre() {
    setState(() => _following = true);
    final position = _animator.positionNow();
    if (position != null) {
      _mapController.move(
        LatLng(position.latitude, position.longitude),
        _mapController.camera.zoom,
      );
    }
  }

  Future<void> _requestPermission(BuildContext context) async {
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

class _MissionMap extends StatelessWidget {
  const _MissionMap({
    super.key,
    required this.mapController,
    required this.assignment,
    required this.mission,
    required this.animatedPoint,
    required this.headingDegrees,
    required this.tileProvider,
    required this.onUserPan,
  });

  final MapController mapController;
  final Assignment assignment;
  final MissionState mission;
  final GeoPoint? animatedPoint;
  final double? headingDegrees;
  final TileProvider tileProvider;
  final VoidCallback onUserPan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final incident = assignment.incident;
    final incidentPoint = LatLng(
      incident.location.latitude,
      incident.location.longitude,
    );
    final styles = Theme.of(context).extension<AppSeverityStyles>();
    if (styles == null) {
      throw StateError('AppSeverityStyles is missing from the theme');
    }
    final severityStyle = styles.styleFor(incident.severity);
    final fix = mission.fix;
    final drawn = mission.displayedPoints;
    final operatorPoint = animatedPoint == null
        ? null
        : LatLng(animatedPoint!.latitude, animatedPoint!.longitude);

    return FlutterMap(
      mapController: mapController,
      options: MapOptions(
        initialCenter: incidentPoint,
        initialZoom: 15.5,
        backgroundColor: theme.colorScheme.surfaceContainerHighest,
        onPositionChanged: (camera, hasGesture) {
          if (hasGesture) onUserPan();
        },
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.dispatch.smart_dispatch_mobile',
          tileProvider: tileProvider,
        ),
        if (fix != null)
          CircleLayer(
            circles: [
              CircleMarker(
                point: LatLng(fix.point.latitude, fix.point.longitude),
                radius: fix.accuracyInMeters,
                useRadiusInMeter: true,
                color: theme.colorScheme.primary.withValues(alpha: 0.12),
                borderColor: theme.colorScheme.primary.withValues(alpha: 0.4),
                borderStrokeWidth: 1,
              ),
            ],
          ),
        if (drawn.length >= 2)
          PolylineLayer(
            polylines: [
              Polyline(
                points: [
                  for (final point in drawn)
                    LatLng(point.latitude, point.longitude),
                ],
                strokeWidth: 4,
                color: theme.colorScheme.primary,
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            Marker(
              point: incidentPoint,
              width: 44,
              height: 44,
              alignment: Alignment.topCenter,
              child: Semantics(
                container: true,
                label: l10n.missionIncidentSemantics(
                  severityLabel(incident.severity, l10n),
                ),
                child: Container(
                  key: const Key('mission-incident-marker'),
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: severityStyle.color,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    severityStyle.icon,
                    size: 22,
                    color: severityStyle.onColor,
                  ),
                ),
              ),
            ),
            if (operatorPoint != null)
              Marker(
                point: operatorPoint,
                width: 48,
                height: 48,
                alignment: Alignment.topCenter,
                child: Semantics(
                  container: true,
                  label: l10n.missionOperatorSemantics,
                  child: Transform.rotate(
                    angle: (headingDegrees ?? 0) * math.pi / 180,
                    child: Icon(
                      Icons.navigation,
                      key: const Key('mission-operator-marker'),
                      size: 36,
                      color: theme.colorScheme.primary,
                    ),
                  ),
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
    );
  }
}

class _MissionSheet extends StatelessWidget {
  const _MissionSheet({required this.assignment, required this.mission});

  final Assignment assignment;
  final MissionState? mission;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final incident = assignment.incident;
    final distance = mission?.distanceRemainingMeters;
    final eta = mission?.etaSeconds;
    final isFallback = mission?.plan?.isFallback ?? false;
    return Card(
      key: const Key('mission-bottom-sheet'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              incident.description,
              key: const Key('mission-description'),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SeverityBadge(severity: incident.severity),
                if (distance != null)
                  Text(
                    l10n.missionDistanceAway(_formatDistance(distance, l10n)),
                    key: const Key('mission-distance'),
                    style: theme.textTheme.bodyMedium,
                  ),
                if (eta != null)
                  Text(
                    l10n.missionEta((eta / 60).ceil()),
                    key: const Key('mission-eta'),
                    style: theme.textTheme.bodyMedium,
                  ),
              ],
            ),
            if (isFallback) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.missionRouteFallbackNote,
                key: const Key('mission-fallback-note'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDistance(double meters, AppLocalizations l10n) {
    final locale = l10n.localeName;
    if (meters >= 1000) {
      final kilometers = NumberFormat('#,##0.0', locale).format(meters / 1000);
      return l10n.missionDistanceKilometers(kilometers);
    }
    final wholeMeters = NumberFormat('#,##0', locale).format(meters.round());
    return l10n.missionDistanceMeters(wholeMeters);
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Text(text, style: theme.textTheme.bodyMedium),
      ),
    );
  }
}
