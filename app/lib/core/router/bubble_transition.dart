import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../utils/haptics.dart';

/// Holds the screen-space location of the most recent pointer-down so route
/// transitions can originate a circular reveal from where the user tapped.
///
/// Written by the root [Listener] in `main.dart`, read at page-build time by
/// [bubbleRevealPage]. A push always follows immediately after the tap that
/// triggered it, so the last pointer-down is the tap origin.
class TapOrigin {
  TapOrigin._();

  /// Last pointer-down position in global (screen) coordinates, or null if no
  /// pointer event has occurred yet (e.g. a programmatic navigation at startup).
  static Offset? last;
}

/// A go_router page whose entrance is a circular "bubble" reveal expanding from
/// the user's tap point, collapsing back to that point on the way out.
///
/// The destination is clipped to a growing circle while an accent-colored ring
/// sweeps along the circle's edge — so the reveal stays visible even when both
/// screens share a light background. Falls back to a plain fade when animations
/// are disabled (reduced-motion) or no tap origin is known.
Page<dynamic> bubbleRevealPage({
  required Widget child,
  required GoRouterState state,
}) {
  final origin = TapOrigin.last;
  // A short tick the instant the bubble launches, anchoring the reveal to the
  // user's tap. Only for real taps (origin known), not programmatic nav.
  if (origin != null) Haptics.impact();
  return CustomTransitionPage<dynamic>(
    key: state.pageKey,
    // Keep the underlying list page painted so it shows through the transparent
    // area outside the growing circle during the reveal.
    opaque: false,
    transitionDuration: const Duration(milliseconds: 600),
    // Exit faster than enter so back feels responsive.
    reverseTransitionDuration: const Duration(milliseconds: 400),
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (origin == null || MediaQuery.of(context).disableAnimations) {
        return FadeTransition(opacity: animation, child: child);
      }
      final reveal = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final accent = Theme.of(context).extension<AppColors>()?.accent ??
          Theme.of(context).colorScheme.primary;
      return AnimatedBuilder(
        animation: reveal,
        child: child,
        builder: (context, child) {
          final t = reveal.value;
          return Stack(
            children: [
              // The destination, unmasked by the growing circle and easing in
              // from a soft fade so the content settles rather than snaps.
              ClipPath(
                clipper: _CircularRevealClipper(fraction: t, center: origin),
                child: Opacity(
                  opacity: Curves.easeOut.transform(t.clamp(0.0, 1.0)),
                  child: child,
                ),
              ),
              // An accent ring riding the leading edge of the reveal, fading
              // out as the circle fills the screen — this is what makes the
              // "bubble" read against same-colored backgrounds.
              if (t > 0.0 && t < 1.0)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _BubbleEdgePainter(
                        fraction: t,
                        center: origin,
                        color: accent.withValues(alpha: 0.5 * (1.0 - t)),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      );
    },
  );
}

/// Distance from [c] to the farthest corner of a [s]-sized box — the radius the
/// reveal circle must reach to cover the whole screen from any tap point.
double _farthestCornerDistance(Offset c, Size s) {
  final dx = math.max(c.dx, s.width - c.dx);
  final dy = math.max(c.dy, s.height - c.dy);
  return math.sqrt(dx * dx + dy * dy);
}

/// Clips its child to a circle centered at [center], with radius growing from 0
/// to the farthest screen corner as [fraction] goes 0 -> 1, guaranteeing the
/// circle always expands to cover the whole screen regardless of tap location.
class _CircularRevealClipper extends CustomClipper<Path> {
  _CircularRevealClipper({required this.fraction, required this.center});

  final double fraction;
  final Offset center;

  @override
  Path getClip(Size size) {
    final maxRadius = _farthestCornerDistance(center, size);
    return Path()
      ..addOval(Rect.fromCircle(center: center, radius: maxRadius * fraction));
  }

  @override
  bool shouldReclip(_CircularRevealClipper oldClipper) =>
      oldClipper.fraction != fraction || oldClipper.center != center;
}

/// Strokes a circle along the reveal's leading edge so the sweeping boundary is
/// visible. The stroke thins slightly as the circle grows for a softer finish.
class _BubbleEdgePainter extends CustomPainter {
  _BubbleEdgePainter({
    required this.fraction,
    required this.center,
    required this.color,
  });

  final double fraction;
  final Offset center;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = _farthestCornerDistance(center, size) * fraction;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5 * (1.0 - 0.5 * fraction)
      ..color = color;
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(_BubbleEdgePainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.center != center ||
      oldDelegate.color != color;
}
