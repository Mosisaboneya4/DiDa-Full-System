import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_icons.dart';

class NfcPulseRing extends StatefulWidget {
  const NfcPulseRing({
    super.key,
    required this.icon,
    this.size = 260,
    this.color = DidaColors.accent,
    this.active = true,
    this.iconSize = 54,
    this.center,
  });

  final IconData icon;
  final double size;
  final Color color;
  final bool active;
  final double iconSize;
  final Widget? center;

  @override
  State<NfcPulseRing> createState() => _NfcPulseRingState();
}

class _NfcPulseRingState extends State<NfcPulseRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant NfcPulseRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ringSize = widget.size * 0.82;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Stack(
            alignment: Alignment.center,
            children: [
              for (var ring = 0; ring < 3; ring++)
                Transform.scale(
                  scale:
                      0.68 +
                      ((_controller.value + ring / 3) % 1) *
                          (widget.active ? 0.36 : 0.24),
                  child: Container(
                    width: ringSize,
                    height: ringSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: widget.color.withValues(
                          alpha: widget.active
                              ? (1 - ((_controller.value + ring / 3) % 1)) *
                                    0.38
                              : 0.1,
                        ),
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
              Container(
                width: widget.size * 0.46,
                height: widget.size * 0.46,
                decoration: BoxDecoration(
                  color: widget.color.withValues(
                    alpha: widget.active ? 0.14 : 0.06,
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.color.withValues(
                      alpha: widget.active ? 0.5 : 0.18,
                    ),
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child:
                    widget.center ??
                    Icon(
                      widget.icon,
                      size: widget.iconSize,
                      color: widget.active
                          ? widget.color
                          : DidaColors.textSecondary,
                    ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class SlideToGoOnline extends StatefulWidget {
  const SlideToGoOnline({
    super.key,
    required this.value,
    required this.onChanged,
    this.busy = false,
  });

  final bool value;
  final bool busy;
  final ValueChanged<bool> onChanged;

  @override
  State<SlideToGoOnline> createState() => _SlideToGoOnlineState();
}

class _SlideToGoOnlineState extends State<SlideToGoOnline> {
  late double _drag = widget.value ? 1 : 0;
  bool _dragging = false;

  @override
  void didUpdateWidget(covariant SlideToGoOnline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dragging && oldWidget.value != widget.value) {
      setState(() => _drag = widget.value ? 1 : 0);
    }
  }

  void _endDrag() {
    final shouldBeOnline = _drag > 0.6;
    final shouldBeOffline = _drag < 0.4;
    setState(() {
      _dragging = false;
      _drag = widget.value ? 1 : 0;
    });
    if (!widget.busy && !widget.value && shouldBeOnline) {
      widget.onChanged(true);
    } else if (!widget.busy && widget.value && shouldBeOffline) {
      widget.onChanged(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const thumb = 54.0;
        const inset = 5.0;
        final travel = math.max(0, constraints.maxWidth - thumb - inset * 2);
        final online = widget.value;

        return Semantics(
          label: online
              ? 'Online. Slide to go offline.'
              : 'Offline. Slide to go online.',
          slider: true,
          child: Container(
            height: thumb + inset * 2,
            decoration: BoxDecoration(
              color: online
                  ? DidaColors.accent.withValues(alpha: 0.1)
                  : DidaColors.surface2,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: online
                    ? DidaColors.accent.withValues(alpha: 0.32)
                    : DidaColors.border,
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: thumb + 12,
                      ),
                      child: Text(
                        widget.busy
                            ? 'Updating status...'
                            : online
                            ? 'Online · slide to go offline'
                            : 'Slide to go online',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: online
                                  ? DidaColors.accent
                                  : DidaColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ),
                ),
                AnimatedPositioned(
                  duration: _dragging
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  left: inset + _drag * travel,
                  top: inset,
                  child: GestureDetector(
                    onHorizontalDragStart: widget.busy
                        ? null
                        : (_) => setState(() => _dragging = true),
                    onHorizontalDragUpdate: widget.busy
                        ? null
                        : (details) {
                            setState(() {
                              _drag = (_drag + details.delta.dx / travel).clamp(
                                0.0,
                                1.0,
                              );
                            });
                          },
                    onHorizontalDragEnd: widget.busy ? null : (_) => _endDrag(),
                    child: Container(
                      width: thumb,
                      height: thumb,
                      decoration: BoxDecoration(
                        color: DidaColors.accent,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: DidaColors.accent.withValues(alpha: 0.24),
                            blurRadius: 18,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: widget.busy
                          ? const Padding(
                              padding: EdgeInsets.all(16),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: DidaColors.onAccent,
                              ),
                            )
                          : Icon(
                              online ? DidaIcons.check : DidaIcons.arrowRight,
                              size: 24,
                              color: DidaColors.onAccent,
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
