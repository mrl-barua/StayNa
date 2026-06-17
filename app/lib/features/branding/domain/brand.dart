import 'package:flutter/material.dart';

import '../../../core/theme/app_palettes.dart';

/// The owner-controlled app brand: a preset plus an optional custom accent.
/// Persisted server-side per owner and propagated to their tenants. The
/// brightness (light/dark) is a separate, personal preference (see
/// `ThemeModeController`), not part of the brand.
@immutable
class Brand {
  const Brand({required this.preset, this.accent});

  final BrandPreset preset;

  /// Custom accent override. Null means use [preset]'s own accent.
  final Color? accent;

  /// Used before any brand is known: logged out, first launch, or no tenancy.
  static const fallback = Brand(preset: BrandPreset.defaultBrand);

  Brand copyWith({
    BrandPreset? preset,
    Color? accent,
    bool clearAccent = false,
  }) {
    return Brand(
      preset: preset ?? this.preset,
      accent: clearAccent ? null : (accent ?? this.accent),
    );
  }

  /// Parses the `{ preset, accent }` shape from GET /branding/me and the
  /// `branding` field embedded in GET /tenancies/me.
  factory Brand.fromJson(Map<String, dynamic> json) => Brand(
        preset: BrandPreset.fromApi(json['preset'] as String?),
        accent: hexToColor(json['accent'] as String?),
      );

  /// Body for PUT /branding/me. The write field is `accentHex` (the read field
  /// is `accent`).
  Map<String, dynamic> toUpdateJson() => {
        'preset': preset.api,
        'accentHex': colorToHex(accent),
      };

  @override
  bool operator ==(Object other) =>
      other is Brand && other.preset == preset && other.accent == accent;

  @override
  int get hashCode => Object.hash(preset, accent);
}
