import 'dart:ui';

import 'package:flutter/material.dart';

/// A reusable translucent surface for cards, navigation, sheets and dialogs.
///
/// Set [blurEnabled] to false to use the same tint and border without a
/// BackdropFilter. This is useful on slower devices or when accessibility
/// settings prefer reduced visual effects.
class GlassSurface extends StatefulWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 20,
    this.tint,
    this.blurSigma = 18,
    this.blurEnabled = true,
    this.onTap,
    this.pressScale = 0.985,
    this.borderOpacity,
    this.shadowOpacity,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? tint;
  final double blurSigma;
  final bool blurEnabled;
  final VoidCallback? onTap;
  final double pressScale;
  final double? borderOpacity;
  final double? shadowOpacity;

  @override
  State<GlassSurface> createState() => _GlassSurfaceState();
}

class _GlassSurfaceState extends State<GlassSurface> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final baseTint = widget.tint ??
        (isDark ? const Color(0xFF172844) : scheme.surface);
    final fillOpacity = isDark ? 0.52 : 0.76;
    final edgeColor = isDark ? Colors.white : Colors.black;
    final borderOpacity =
        widget.borderOpacity ?? (isDark ? 0.16 : 0.09);
    final shadowOpacity =
        widget.shadowOpacity ?? (isDark ? 0.20 : 0.08);

    final surface = AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      padding: widget.padding,
      decoration: BoxDecoration(
        color: baseTint.withOpacity(fillOpacity),
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(
          color: edgeColor.withOpacity(borderOpacity),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(shadowOpacity),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.white.withOpacity(isDark ? 0.035 : 0.32),
            blurRadius: 1,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: widget.child,
    );

    final clipped = ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: widget.blurEnabled && widget.blurSigma > 0
          ? BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: widget.blurSigma,
                sigmaY: widget.blurSigma,
              ),
              child: surface,
            )
          : surface,
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: widget.onTap,
      onTapDown: widget.onTap == null ? null : (_) => _setPressed(true),
      onTapUp: widget.onTap == null ? null : (_) => _setPressed(false),
      onTapCancel: widget.onTap == null ? null : () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressScale : 1,
        duration: const Duration(milliseconds: 220),
        curve: Curves.elasticOut,
        child: clipped,
      ),
    );
  }
}
