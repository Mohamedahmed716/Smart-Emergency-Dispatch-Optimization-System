import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/location/data/location_providers.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_availability.dart';
import 'package:smart_dispatch_mobile/core/location/domain/location_fix.dart';
import 'package:smart_dispatch_mobile/core/map/map_tile_provider.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_controller.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_status.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_severity.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_banner.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_indicator.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_label.dart';
import 'package:smart_dispatch_mobile/core/widgets/slide_to_confirm.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment_status.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/mission_route_math.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/mission_state.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/active_assignment_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/mission_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/operator_duty_controller.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/providers/operator_location_sender.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/widgets/operator_location_banners.dart';
import 'package:smart_dispatch_mobile/features/operator/presentation/widgets/operator_marker_animator.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Full-screen mission map (`Operator mission` in Penpot): light map with
/// the route, and a dark night-token panel docked at the bottom. The
/// panel slides to confirm arrival, then offers Mark resolved.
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
  bool _actionBusy = false;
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
    final colors = context.appColors;
    final active = ref.watch(activeAssignmentControllerProvider);
    final mission = ref.watch(missionControllerProvider);
    final sender = ref.watch(operatorLocationSenderProvider(_locationPeriod));
    final tileProvider = ref.watch(mapTileProviderProvider);
    final connection = ref.watch(realtimeConnectionControllerProvider);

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
      body: active.when(
        loading: () => LoadingView(
          skeleton: SizedBox(
            key: const Key('mission-loading'),
            height: double.infinity,
            child: ColoredBox(
              color: colors.mapLand,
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
          final topBanners = <Widget>[
            OperatorLocationBanners(
              showNotSending: sender.showNotSending,
              blockedFailure: sender.blockedFailure,
              onRequestPermission: () => unawaited(_requestPermission(context)),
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
            if (connection == RealtimeConnectionStatus.connecting) ...[
              const SizedBox(height: AppSpacing.md),
              AppBanner(
                variant: AppBannerVariant.reconnecting,
                message: l10n.operatorConnectionReconnecting,
              ),
            ] else if (connection == RealtimeConnectionStatus.disconnected) ...[
              const SizedBox(height: AppSpacing.md),
              AppBanner(
                variant: AppBannerVariant.offline,
                message: l10n.offlineBanner,
              ),
            ],
          ];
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
              Positioned(
                top: AppSpacing.lg,
                left: AppSpacing.lg,
                right: AppSpacing.lg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (mission.fix == null)
                      _NoticeCard(
                        key: const Key('mission-waiting-location'),
                        text: l10n.missionWaitingForLocation,
                      ),
                    if (state.refreshFailure != null) ...[
                      if (mission.fix == null)
                        const SizedBox(height: AppSpacing.md),
                      _NoticeCard(
                        key: const Key('mission-refresh-failed'),
                        text: l10n.missionRefreshFailed,
                      ),
                    ],
                    ...topBanners,
                  ],
                ),
              ),
              Positioned(
                left: AppSpacing.lg,
                right: AppSpacing.lg,
                bottom: AppSpacing.lg,
                child: _MissionPanel(
                  assignment: assignment,
                  mission: mission,
                  busy: _actionBusy,
                  onArrive: () => unawaited(_arrive()),
                  onResolve: () => unawaited(_resolve()),
                ),
              ),
            ],
          );
        },
      ),
    );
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
          padding: const EdgeInsets.all(AppSpacing.xxxl * 2),
        ),
      );
    });
  }

  Future<void> _arrive() async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await ref.read(activeAssignmentControllerProvider.notifier).arrive();
    } on Failure catch (failure) {
      if (mounted) _showFailure(failure);
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _resolve() async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await ref.read(activeAssignmentControllerProvider.notifier).resolve();
    } on Failure catch (failure) {
      if (mounted) _showFailure(failure);
    } finally {
      if (mounted) setState(() => _actionBusy = false);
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
      _showFailure(failure);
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
      _showFailure(failure);
    }
  }

  void _showFailure(Failure failure) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failureMessage(failure, l10n))));
  }
}

/// Dark mission panel: night severity indicator, figure distance (or
/// Arrived), description, and the slide/button action.
class _MissionPanel extends StatelessWidget {
  const _MissionPanel({
    required this.assignment,
    required this.mission,
    required this.busy,
    required this.onArrive,
    required this.onResolve,
  });

  final Assignment assignment;
  final MissionState mission;
  final bool busy;
  final VoidCallback onArrive;
  final VoidCallback onResolve;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final night = AppColors.dark;
    final theme = Theme.of(context);
    final incident = assignment.incident;
    final distance = mission.distanceRemainingMeters;
    final isFallback = mission.plan?.isFallback ?? false;
    final arrived = assignment.status == AssignmentStatus.arrived;
    return Theme(
      data: theme.copyWith(extensions: [night, AppTextStyles.standard]),
      child: Builder(
        builder: (context) {
          final styles = context.appTextStyles;
          return Container(
            key: const Key('mission-bottom-sheet'),
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: night.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SeverityIndicator(severity: incident.severity),
                const SizedBox(height: AppSpacing.md),
                if (arrived)
                  Text(
                    l10n.incidentStatusArrived,
                    style: styles.figure.copyWith(color: night.ink),
                  )
                else if (distance != null)
                  Text(
                    _formatDistance(distance, l10n),
                    key: const Key('mission-distance'),
                    style: styles.figure.copyWith(color: night.ink),
                  ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  incident.description,
                  key: const Key('mission-description'),
                  style: styles.body.copyWith(color: night.ink2),
                ),
                if (isFallback) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    l10n.missionRouteFallbackNote,
                    key: const Key('mission-fallback-note'),
                    style: styles.meta.copyWith(color: night.ink2),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                if (arrived)
                  FilledButton(
                    key: const Key('mission-resolve-action'),
                    onPressed: busy ? null : onResolve,
                    style: FilledButton.styleFrom(
                      backgroundColor: night.action,
                      foregroundColor: night.onAction,
                      minimumSize: const Size.fromHeight(
                        AppSpacing.controlHeight,
                      ),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.control),
                      ),
                      textStyle: styles.label,
                    ),
                    child: Text(l10n.missionMarkResolved),
                  )
                else
                  SlideToConfirm(
                    key: const Key('mission-arrive-action'),
                    label: l10n.missionSlideArrive,
                    enabled: !busy,
                    onConfirmed: onArrive,
                  ),
              ],
            ),
          );
        },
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
    final colors = context.appColors;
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
        backgroundColor: colors.mapLand,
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
                color: colors.accuracy,
                borderColor: colors.accuracyHalo,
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
                color: colors.action,
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            Marker(
              point: incidentPoint,
              width: 36,
              height: 36,
              alignment: Alignment.center,
              child: Semantics(
                container: true,
                label: l10n.missionIncidentSemantics(
                  severityLabel(incident.severity, l10n),
                ),
                child: Container(
                  key: const Key('mission-incident-marker'),
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: severityStyle.color,
                    borderRadius: BorderRadius.circular(AppRadii.control),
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
                width: 40,
                height: 40,
                alignment: Alignment.center,
                child: Semantics(
                  container: true,
                  label: l10n.missionOperatorSemantics,
                  child: Transform.rotate(
                    angle: (headingDegrees ?? 0) * math.pi / 180,
                    child: Container(
                      key: const Key('mission-operator-marker'),
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: colors.action,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.navigation,
                        size: 18,
                        color: colors.onAction,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        SimpleAttributionLayer.singleLink(
          text: l10n.mapAttributionOpenStreetMap,
          showFlutterMapPrefix: false,
          backgroundColor: colors.mapLand,
          foregroundColor: colors.ink2,
        ),
      ],
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final styles = context.appTextStyles;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: colors.line),
      ),
      child: Text(text, style: styles.body.copyWith(color: colors.ink)),
    );
  }
}
