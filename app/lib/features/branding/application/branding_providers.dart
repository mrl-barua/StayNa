import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palettes.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/auth_user.dart';
import '../../my_room/application/my_room_providers.dart';
import '../data/branding_repository.dart';
import '../domain/brand.dart';

/// The SharedPreferences instance. Overridden in main() with the already-loaded
/// instance so the brand and theme mode are available synchronously on the
/// first frame (no theme flash).
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(
    'sharedPrefsProvider must be overridden in main()',
  ),
);

const _themeModeKey = 'theme_mode';
const _brandCacheKey = 'cached_brand';

/// Personal Light/Dark/System preference — local to the device and available to
/// every user (owner and tenant). Defaults to system, matching the app's prior
/// behavior (no `themeMode` was set).
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() =>
      _decode(ref.watch(sharedPrefsProvider).getString(_themeModeKey));

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await ref.read(sharedPrefsProvider).setString(_themeModeKey, mode.name);
  }

  static ThemeMode _decode(String? value) => switch (value) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
}

final themeModeProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

const _appLocaleKey = 'app_locale';

/// Personal language preference — null means "follow the system locale" (and
/// falls back to English if the system locale isn't one StayNa supports).
/// Local to the device, available to every user.
class AppLocaleController extends Notifier<Locale?> {
  @override
  Locale? build() =>
      _decode(ref.watch(sharedPrefsProvider).getString(_appLocaleKey));

  Future<void> set(Locale? locale) async {
    state = locale;
    await ref
        .read(sharedPrefsProvider)
        .setString(_appLocaleKey, _encode(locale));
  }

  static Locale? _decode(String? value) => switch (value) {
        'en' => const Locale('en'),
        'fil' => const Locale('fil'),
        _ => null,
      };

  static String _encode(Locale? locale) => switch (locale?.languageCode) {
        'en' => 'en',
        'fil' => 'fil',
        _ => 'system',
      };
}

final appLocaleProvider =
    NotifierProvider<AppLocaleController, Locale?>(AppLocaleController.new);

/// The authoritative brand from the network, resolved by role: owners read
/// GET /branding/me; tenants read the brand embedded in tenancies/me (zero
/// extra round-trips). Null while logged out or before it resolves.
final _brandSourceProvider = FutureProvider<Brand?>((ref) async {
  final auth = ref.watch(authControllerProvider).valueOrNull;
  if (auth == null) return null;
  if (auth.role == UserRole.owner) {
    return await ref.watch(brandingRepositoryProvider).fetchMine();
  }
  final myRoom = await ref.watch(myRoomProvider.future);
  return myRoom?.brand;
});

/// The active brand. Seeds synchronously from a local cache for a flash-free
/// first frame, then updates when the network source resolves. Owners mutate it
/// via [save] (optimistic, reverts on failure).
class BrandController extends Notifier<Brand> {
  @override
  Brand build() {
    final prefs = ref.watch(sharedPrefsProvider);

    // Fold in the network brand as it changes, without rebuilding from scratch
    // (a rebuild would clobber an in-flight optimistic save).
    ref.listen(_brandSourceProvider, (_, next) {
      final brand = next.valueOrNull;
      if (brand != null && brand != state) {
        state = brand;
        _writeCache(prefs, brand);
      }
    });

    // Initial value: an already-resolved network brand if present, else the
    // last cached brand, else the default.
    final fromSource = ref.read(_brandSourceProvider).valueOrNull;
    return fromSource ?? _readCache(prefs) ?? Brand.fallback;
  }

  /// Owner-only. Applies [next] immediately, persists to the server, and
  /// reverts if the request fails so the caller can surface the error.
  Future<void> save(Brand next) async {
    final prefs = ref.read(sharedPrefsProvider);
    final previous = state;
    state = next;
    _writeCache(prefs, next);
    try {
      final saved = await ref.read(brandingRepositoryProvider).save(next);
      state = saved;
      _writeCache(prefs, saved);
    } catch (_) {
      state = previous;
      _writeCache(prefs, previous);
      rethrow;
    }
  }

  Brand? _readCache(SharedPreferences prefs) {
    final raw = prefs.getString(_brandCacheKey);
    if (raw == null) return null;
    try {
      return Brand.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  // Cache uses the read shape ({preset, accent}) so Brand.fromJson restores it.
  void _writeCache(SharedPreferences prefs, Brand brand) {
    prefs.setString(
      _brandCacheKey,
      jsonEncode({
        'preset': brand.preset.api,
        'accent': colorToHex(brand.accent),
      }),
    );
  }
}

final brandProvider =
    NotifierProvider<BrandController, Brand>(BrandController.new);

/// Light + dark token sets resolved from the active brand, fed to MaterialApp.
@immutable
class ResolvedColors {
  const ResolvedColors(this.light, this.dark);
  final AppColors light;
  final AppColors dark;
}

final resolvedColorsProvider = Provider<ResolvedColors>((ref) {
  final brand = ref.watch(brandProvider);
  final palette =
      kBrandPalettes[brand.preset] ?? kBrandPalettes[BrandPreset.defaultBrand]!;
  final accent = brand.accent;
  if (accent == null) {
    return ResolvedColors(palette.light, palette.dark);
  }
  // Custom accent overrides just the accent token; the pressed shade is derived
  // so contrast/visibility holds in both brightnesses.
  return ResolvedColors(
    palette.light.copyWith(
      accent: accent,
      accentPressed: accentPressedFor(accent, Brightness.light),
      onAccent: onAccentFor(accent),
    ),
    palette.dark.copyWith(
      accent: accent,
      accentPressed: accentPressedFor(accent, Brightness.dark),
      onAccent: onAccentFor(accent),
    ),
  );
});
