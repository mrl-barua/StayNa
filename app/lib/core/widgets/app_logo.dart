import 'package:flutter/material.dart';

/// The StayNa app mark: a house with a negative-space "S". The PNG is
/// transparent, so the cut-out "S" reveals whatever surface sits behind it —
/// it reads white on light backgrounds and dark on the dark theme with no
/// per-theme asset needed. Square-ish; sized by its longest edge.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/logo/stayna_logo.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'StayNa',
    );
  }
}
