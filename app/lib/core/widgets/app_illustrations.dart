import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// The reusable empty/error illustration set (design-system §7: flat layered
/// shapes, no binary assets). Every color derives from the active palette so
/// the art follows brand presets, custom accents, and light/dark for free.
enum AppIllustrationKind {
  /// Generic "nothing here yet" — an open box with floating sparkles.
  emptyBox,

  /// Positive empty state — big check, "all caught up".
  allCaughtUp,

  /// Error / offline — a cloud with a broken connection.
  disconnected,

  /// Search returned nothing — a magnifier over empty lines.
  searchNoResults,
}

/// Vector illustration themed from [AppColors]: accent-tinted backdrop,
/// hairline detail in `divider`, motif strokes in `textSecondary`, semantic
/// `danger` only on the disconnected mark. Decorative — excluded from
/// semantics; the surrounding empty/error state carries the text.
class AppIllustration extends StatelessWidget {
  const AppIllustration(
    this.kind, {
    super.key,
    this.size = 128,
    this.icon,
  });

  final AppIllustrationKind kind;
  final double size;

  /// Optional screen-specific icon floated into the [AppIllustrationKind
  /// .emptyBox] scene, so existing empty states keep their contextual glyph.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Pill-nav tint convention: 12% accent in light, 20% in dark.
    final tint = colors.accent.withValues(alpha: dark ? 0.20 : 0.12);
    final painter = switch (kind) {
      AppIllustrationKind.emptyBox => _EmptyBoxPainter(colors, tint),
      AppIllustrationKind.allCaughtUp => _AllCaughtUpPainter(colors, tint),
      AppIllustrationKind.disconnected => _DisconnectedPainter(colors, tint),
      AppIllustrationKind.searchNoResults =>
        _SearchNoResultsPainter(colors, tint),
    };
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: painter),
            if (icon != null && kind == AppIllustrationKind.emptyBox)
              Align(
                alignment: const Alignment(0, -0.48),
                child: Icon(icon, size: size * 0.26,
                    color: colors.textSecondary),
              ),
          ],
        ),
      ),
    );
  }
}

/// Shared scaffolding: normalizes the canvas to a 120×120 grid and provides
/// the common paints and sparkle accents.
abstract class _IllustrationPainter extends CustomPainter {
  _IllustrationPainter(this.colors, this.tint);

  final AppColors colors;
  final Color tint;

  /// Unit for the 120-grid coordinates used by subclasses.
  late double u;

  Paint get _tintFill => Paint()..color = tint;
  Paint get _surfaceFill => Paint()..color = colors.surface;

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width * u
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Offset p(double x, double y) => Offset(x * u, y * u);

  /// A little four-point sparkle (plus sign), the set's shared accent mark.
  void sparkle(Canvas canvas, double x, double y, double r, Color color) {
    final paint = _stroke(color, 2);
    canvas.drawLine(p(x - r, y), p(x + r, y), paint);
    canvas.drawLine(p(x, y - r), p(x, y + r), paint);
  }

  void dot(Canvas canvas, double x, double y, double r, Color color) {
    canvas.drawCircle(p(x, y), r * u, Paint()..color = color);
  }

  @override
  void paint(Canvas canvas, Size size) {
    u = size.shortestSide / 120;
    draw(canvas);
  }

  void draw(Canvas canvas);

  @override
  bool shouldRepaint(covariant _IllustrationPainter old) =>
      old.colors != colors || old.tint != tint;
}

class _EmptyBoxPainter extends _IllustrationPainter {
  _EmptyBoxPainter(super.colors, super.tint);

  @override
  void draw(Canvas canvas) {
    final line = _stroke(colors.textSecondary, 2);

    // Accent-tinted backdrop.
    canvas.drawCircle(p(60, 66), 46 * u, _tintFill);

    // Open box: back opening, then the front face over it.
    final opening = RRect.fromRectAndRadius(
      Rect.fromLTRB(34 * u, 56 * u, 86 * u, 66 * u),
      Radius.circular(3 * u),
    );
    canvas.drawRRect(opening, Paint()..color = colors.divider);
    canvas.drawRRect(opening, line);

    final front = RRect.fromRectAndRadius(
      Rect.fromLTRB(34 * u, 62 * u, 86 * u, 98 * u),
      Radius.circular(4 * u),
    );
    canvas.drawRRect(front, _surfaceFill);
    canvas.drawRRect(front, line);

    // Lid flaps folded outward.
    canvas.drawLine(p(34, 62), p(23, 50), line);
    canvas.drawLine(p(86, 62), p(97, 50), line);

    // Front-face seam.
    canvas.drawLine(p(60, 66), p(60, 94), _stroke(colors.divider, 2));

    // Sparkles drifting out of the box.
    sparkle(canvas, 26, 30, 4, colors.divider);
    sparkle(canvas, 96, 38, 3, colors.accent.withValues(alpha: 0.55));
    dot(canvas, 88, 20, 2.5, colors.divider);
    dot(canvas, 16, 68, 2, colors.accent.withValues(alpha: 0.4));
  }
}

class _AllCaughtUpPainter extends _IllustrationPainter {
  _AllCaughtUpPainter(super.colors, super.tint);

  @override
  void draw(Canvas canvas) {
    canvas.drawCircle(p(60, 60), 48 * u, _tintFill);

    // Orbiting hairline arc.
    canvas.drawArc(
      Rect.fromCircle(center: p(60, 60), radius: 41 * u),
      -2.4, // radians
      1.6,
      false,
      _stroke(colors.divider, 2),
    );

    // Check medallion.
    canvas.drawCircle(p(60, 60), 30 * u, _surfaceFill);
    canvas.drawCircle(p(60, 60), 30 * u, _stroke(colors.divider, 2));
    final check = Path()
      ..moveTo(46 * u, 61 * u)
      ..lineTo(56 * u, 71 * u)
      ..lineTo(76 * u, 49 * u);
    canvas.drawPath(check, _stroke(colors.accent, 5));

    sparkle(canvas, 22, 34, 4, colors.accent.withValues(alpha: 0.55));
    sparkle(canvas, 100, 44, 3, colors.divider);
    dot(canvas, 92, 92, 2.5, colors.accent.withValues(alpha: 0.4));
    dot(canvas, 26, 90, 2, colors.divider);
  }
}

class _DisconnectedPainter extends _IllustrationPainter {
  _DisconnectedPainter(super.colors, super.tint);

  @override
  void draw(Canvas canvas) {
    canvas.drawCircle(p(60, 54), 44 * u, _tintFill);

    // Cloud silhouette: union of lobes + base, filled then outlined.
    var cloud = Path()
      ..addOval(Rect.fromCircle(center: p(45, 58), radius: 14 * u));
    cloud = Path.combine(
      PathOperation.union,
      cloud,
      Path()..addOval(Rect.fromCircle(center: p(62, 48), radius: 18 * u)),
    );
    cloud = Path.combine(
      PathOperation.union,
      cloud,
      Path()..addOval(Rect.fromCircle(center: p(77, 60), radius: 12 * u)),
    );
    cloud = Path.combine(
      PathOperation.union,
      cloud,
      Path()
        ..addRRect(RRect.fromRectAndRadius(
          Rect.fromLTRB(44 * u, 58 * u, 78 * u, 72 * u),
          Radius.circular(6 * u),
        )),
    );
    canvas.drawPath(cloud, _surfaceFill);
    canvas.drawPath(cloud, _stroke(colors.textSecondary, 2));

    // Severed connection under the cloud, break marked in danger.
    final wire = _stroke(colors.textSecondary, 2);
    canvas.drawLine(p(30, 92), p(50, 92), wire);
    canvas.drawLine(p(70, 92), p(90, 92), wire);
    final zap = Path()
      ..moveTo(62 * u, 84 * u)
      ..lineTo(56 * u, 92 * u)
      ..lineTo(64 * u, 92 * u)
      ..lineTo(58 * u, 100 * u);
    canvas.drawPath(zap, _stroke(colors.danger, 2.5));

    sparkle(canvas, 98, 30, 3, colors.divider);
    dot(canvas, 22, 32, 2.5, colors.divider);
  }
}

class _SearchNoResultsPainter extends _IllustrationPainter {
  _SearchNoResultsPainter(super.colors, super.tint);

  @override
  void draw(Canvas canvas) {
    canvas.drawCircle(p(54, 52), 42 * u, _tintFill);

    // Lens with "empty result" lines inside.
    canvas.drawCircle(p(54, 50), 26 * u, _surfaceFill);
    canvas.drawCircle(p(54, 50), 26 * u, _stroke(colors.textSecondary, 2.5));
    canvas.drawLine(p(44, 45), p(64, 45), _stroke(colors.divider, 3));
    canvas.drawLine(p(44, 53), p(58, 53), _stroke(colors.divider, 3));
    dot(canvas, 63, 58, 2.5, colors.accent.withValues(alpha: 0.55));

    // Handle.
    canvas.drawLine(p(73, 69), p(92, 88), _stroke(colors.textSecondary, 6));

    sparkle(canvas, 96, 28, 4, colors.divider);
    dot(canvas, 18, 84, 2.5, colors.accent.withValues(alpha: 0.4));
    dot(canvas, 30, 16, 2, colors.divider);
  }
}
