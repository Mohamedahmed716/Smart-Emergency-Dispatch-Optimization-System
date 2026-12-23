import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';

/// Drag-to-confirm control on the dark mission panel: nightLine track,
/// 56×44 radius-6 nightAction handle with the chevron icon, label in
/// nightInk starting after the handle's travel start (76dp inset).
class SlideToConfirm extends StatefulWidget {
  const SlideToConfirm({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onConfirmed;
  final bool enabled;

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm>
    with SingleTickerProviderStateMixin {
  static const double _inset = AppSpacing.xs;
  static const double _handleWidth = 56;
  static const double _confirmFraction = 0.8;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  )..addListener(_onTick);

  double _fraction = 0;
  double _releaseFrom = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTick() {
    if (!mounted) return;
    setState(() => _fraction = _releaseFrom * (1 - _controller.value));
  }

  void _release() {
    if (_fraction >= _confirmFraction) {
      widget.onConfirmed();
      setState(() => _fraction = 0);
      _releaseFrom = 0;
      _controller.reset();
    } else {
      _releaseFrom = _fraction;
      _controller.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final night = AppColors.dark;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.label,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final travel = constraints.maxWidth - _handleWidth - _inset * 2;
          final handleStart = _inset + _fraction * travel;
          return GestureDetector(
            onHorizontalDragUpdate: widget.enabled
                ? (details) {
                    if (travel <= 0) return;
                    _controller.stop();
                    final delta = isRtl ? -details.delta.dx : details.delta.dx;
                    setState(
                      () => _fraction = (_fraction + delta / travel)
                          .clamp(0, 1)
                          .toDouble(),
                    );
                  }
                : null,
            onHorizontalDragEnd: widget.enabled ? (_) => _release() : null,
            child: Container(
              height: AppSpacing.controlHeight,
              decoration: BoxDecoration(
                color: night.line,
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Stack(
                children: [
                  PositionedDirectional(
                    start: _inset + _handleWidth + AppSpacing.lg,
                    end: AppSpacing.lg,
                    top: 0,
                    bottom: 0,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.appTextStyles.label.copyWith(
                          color: widget.enabled ? night.ink : night.ink2,
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    start: handleStart,
                    top: _inset,
                    bottom: _inset,
                    width: _handleWidth,
                    child: Container(
                      decoration: BoxDecoration(
                        color: widget.enabled ? night.action : night.ink2,
                        borderRadius: BorderRadius.circular(AppRadii.handle),
                      ),
                      alignment: Alignment.center,
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: Center(
                          child: Transform.flip(
                            flipX: isRtl,
                            child: SvgPicture.asset(
                              'assets/icons/slide_chevron.svg',
                              width: 18,
                              height: 16,
                              colorFilter: ColorFilter.mode(
                                night.onAction,
                                BlendMode.srcIn,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
