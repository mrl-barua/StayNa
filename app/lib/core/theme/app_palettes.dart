import 'package:flutter/material.dart';

import 'app_colors.dart';

/// App brand presets. The string values mirror the backend `BrandPreset` enum.
/// An owner picks one and it propagates to their tenants. Each preset resolves
/// to a full light + dark token set (see [kBrandPalettes]).
enum BrandPreset {
  defaultBrand('DEFAULT', 'Default'),
  japanese('JAPANESE', 'Japanese'),
  forest('FOREST', 'Forest'),
  sunset('SUNSET', 'Sunset');

  const BrandPreset(this.api, this.label);

  /// Value exchanged with the API.
  final String api;

  /// Human-readable name for the picker.
  final String label;

  /// Tolerant parse: an unknown value (e.g. a preset added server-side before
  /// the app updates) degrades to [defaultBrand] instead of throwing.
  static BrandPreset fromApi(String? value) => BrandPreset.values.firstWhere(
        (preset) => preset.api == value,
        orElse: () => BrandPreset.defaultBrand,
      );
}

/// A preset resolved to its light and dark token sets.
@immutable
class BrandPalette {
  const BrandPalette({required this.light, required this.dark});

  final AppColors light;
  final AppColors dark;
}

/// Presets are accents: ground, surface, ink, butter and status colours are
/// the same in every preset (DESIGN.md §UI/UX, owner theming).
BrandPalette _accentPalette(Color light, Color dark) => BrandPalette(
      light: AppColors.light.copyWith(
        accent: light,
        accentPressed: accentPressedFor(light, Brightness.light),
        onAccent: onAccentFor(light),
      ),
      dark: AppColors.dark.copyWith(
        accent: dark,
        accentPressed: accentPressedFor(dark, Brightness.dark),
        onAccent: onAccentFor(dark),
      ),
    );

final Map<BrandPreset, BrandPalette> kBrandPalettes = {
  BrandPreset.defaultBrand:
      const BrandPalette(light: AppColors.light, dark: AppColors.dark),
  BrandPreset.japanese:
      _accentPalette(const Color(0xFFBC002D), const Color(0xFFE2474B)),
  BrandPreset.forest:
      _accentPalette(const Color(0xFF2E7D52), const Color(0xFF3FA76A)),
  BrandPreset.sunset:
      _accentPalette(const Color(0xFFE2603F), const Color(0xFFF0764E)),
};

/// Curated accent swatches offered to owners. The label colour on each is
/// resolved by [onAccentFor].
const List<Color> kCustomAccentSwatches = [
  Color(0xFF0762EB), // blue (default)
  Color(0xFF1877F2), // royal blue
  Color(0xFF6D28D9), // violet
  Color(0xFF9333EA), // purple
  Color(0xFFBC002D), // crimson
  Color(0xFFE2603F), // coral
  Color(0xFFB45309), // amber
  Color(0xFF2E7D52), // forest
  Color(0xFF0E7C6B), // teal
  Color(0xFF0E7490), // cyan
  Color(0xFFDB2777), // magenta
  Color(0xFF475569), // slate
];

/// A readable foreground for content sitting on [accent]: white when it
/// reaches 4.5:1, otherwise whichever of white or ink contrasts more.
Color onAccentFor(Color accent) {
  const ink = Color(0xFF111114);
  final l = accent.computeLuminance();
  final onWhite = 1.05 / (l + 0.05);
  final onInk = (l + 0.05) / (ink.computeLuminance() + 0.05);
  return onWhite >= 4.5 || onWhite >= onInk ? Colors.white : ink;
}

/// Derives a pressed/hover shade from a custom [accent]: darken for light/mid
/// accents, lighten slightly for already-dark accents so the press state stays
/// visible in dark mode.
Color accentPressedFor(Color accent, Brightness brightness) {
  final hsl = HSLColor.fromColor(accent);
  final delta = brightness == Brightness.dark ? 0.08 : -0.10;
  return hsl.withLightness((hsl.lightness + delta).clamp(0.0, 1.0)).toColor();
}

/// `#RRGGBB` -> Color. Null/blank/malformed -> null (use the preset accent).
Color? hexToColor(String? hex) {
  if (hex == null || hex.isEmpty) return null;
  final value = hex.replaceFirst('#', '');
  if (value.length != 6) return null;
  final parsed = int.tryParse(value, radix: 16);
  return parsed == null ? null : Color(0xFF000000 | parsed);
}

/// Color -> `#RRGGBB` (alpha dropped). Null -> null.
String? colorToHex(Color? color) {
  if (color == null) return null;
  final rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}
