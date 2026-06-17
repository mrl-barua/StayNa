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

/// The source of preset palettes. [BrandPreset.defaultBrand] reuses the existing
/// tokens verbatim, so installs that never customize look identical to before.
///
/// Every accent here is dark enough that white button labels stay readable (the
/// app's white-on-accent convention), matching the original `#0095F6`. Adding a
/// lighter accent would require threading [onAccentFor] into `AppTheme.build`.
const Map<BrandPreset, BrandPalette> kBrandPalettes = {
  BrandPreset.defaultBrand: BrandPalette(
    light: AppColors.light,
    dark: AppColors.dark,
  ),
  BrandPreset.japanese: BrandPalette(
    light: AppColors(
      background: Color(0xFFFAF7F2),
      surface: Color(0xFFFFFFFF),
      textPrimary: Color(0xFF1A1A1A),
      textSecondary: Color(0xFF6B6B6B),
      divider: Color(0xFFE3DCD0),
      accent: Color(0xFFBC002D),
      accentPressed: Color(0xFF8E0021),
      success: Color(0xFF1B873F),
      warning: Color(0xFFB45309),
      danger: Color(0xFFDC2626),
    ),
    dark: AppColors(
      background: Color(0xFF14110F),
      surface: Color(0xFF1E1A17),
      textPrimary: Color(0xFFF3EFE9),
      textSecondary: Color(0xFFADA89F),
      divider: Color(0xFF2C2723),
      accent: Color(0xFFE2474B),
      accentPressed: Color(0xFFC0343A),
      success: Color(0xFF4ADE80),
      warning: Color(0xFFFBBF24),
      danger: Color(0xFFF87171),
    ),
  ),
  BrandPreset.forest: BrandPalette(
    light: AppColors(
      background: Color(0xFFF5F8F4),
      surface: Color(0xFFFFFFFF),
      textPrimary: Color(0xFF12241A),
      textSecondary: Color(0xFF5B6B60),
      divider: Color(0xFFD8E2D5),
      accent: Color(0xFF2E7D52),
      accentPressed: Color(0xFF225E3D),
      success: Color(0xFF1B873F),
      warning: Color(0xFFB45309),
      danger: Color(0xFFDC2626),
    ),
    dark: AppColors(
      background: Color(0xFF0C140F),
      surface: Color(0xFF152019),
      textPrimary: Color(0xFFEAF1EA),
      textSecondary: Color(0xFF9DB0A2),
      divider: Color(0xFF243029),
      accent: Color(0xFF3FA76A),
      accentPressed: Color(0xFF2E8553),
      success: Color(0xFF4ADE80),
      warning: Color(0xFFFBBF24),
      danger: Color(0xFFF87171),
    ),
  ),
  BrandPreset.sunset: BrandPalette(
    light: AppColors(
      background: Color(0xFFFFF8F3),
      surface: Color(0xFFFFFFFF),
      textPrimary: Color(0xFF2A1A12),
      textSecondary: Color(0xFF7A6258),
      divider: Color(0xFFF0E0D5),
      accent: Color(0xFFE2603F),
      accentPressed: Color(0xFFBE4A2D),
      success: Color(0xFF1B873F),
      warning: Color(0xFFB45309),
      danger: Color(0xFFDC2626),
    ),
    dark: AppColors(
      background: Color(0xFF160F0B),
      surface: Color(0xFF211711),
      textPrimary: Color(0xFFF6EEE8),
      textSecondary: Color(0xFFB6A398),
      divider: Color(0xFF2F2219),
      accent: Color(0xFFF0764E),
      accentPressed: Color(0xFFCE5C3A),
      success: Color(0xFF4ADE80),
      warning: Color(0xFFFBBF24),
      danger: Color(0xFFF87171),
    ),
  ),
};

/// Curated accent swatches offered to owners. All are dark enough that white
/// button labels stay readable, so no per-accent foreground handling is needed.
const List<Color> kCustomAccentSwatches = [
  Color(0xFF0095F6), // blue (default)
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

/// A readable foreground for content sitting on [accent] (e.g. a check mark on
/// a swatch). Near-black for light accents, white otherwise. Every shipped
/// accent is dark enough that this returns white.
Color onAccentFor(Color accent) =>
    accent.computeLuminance() > 0.45 ? const Color(0xFF111111) : Colors.white;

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
