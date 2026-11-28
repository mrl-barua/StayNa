import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// The StayNa mark: a door in a room. Drawn from the logo's 120-unit geometry
/// (ink square with radius 34, butter door, ink knob), so it is crisp at any
/// size and needs no asset. Brand colours are fixed in both themes.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 64});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'StayNa',
      child: CustomPaint(
        size: Size.square(size),
        painter: _DoorPainter(
          room: AppColors.light.ink,
          door: AppColors.light.butter,
        ),
      ),
    );
  }
}

class _DoorPainter extends CustomPainter {
  const _DoorPainter({required this.room, required this.door});

  final Color room;
  final Color door;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 120;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(34 * u)),
      Paint()..color = room,
    );
    // M37 98 V58 a23 23 0 0 1 46 0 v40 z
    final doorPath = Path()
      ..moveTo(37 * u, 98 * u)
      ..lineTo(37 * u, 58 * u)
      ..arcToPoint(Offset(83 * u, 58 * u), radius: Radius.circular(23 * u))
      ..lineTo(83 * u, 98 * u)
      ..close();
    canvas.drawPath(doorPath, Paint()..color = door);
    canvas.drawCircle(Offset(71 * u, 74 * u), 5.5 * u, Paint()..color = room);
  }

  @override
  bool shouldRepaint(_DoorPainter old) => old.room != room || old.door != door;
}
