import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palettes.dart';
import '../../../l10n/l10n.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/auth_user.dart';
import '../../branding/application/branding_providers.dart';
import '../../branding/domain/brand.dart';

/// Appearance settings. Role-aware:
/// - Owners set the brand (preset + optional accent) — it propagates to their
///   tenants — plus their personal brightness.
/// - Tenants only choose their personal brightness; the brand is read-only,
///   shown as "set by your landlord".
class AppearanceScreen extends ConsumerWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOwner =
        ref.watch(authControllerProvider).valueOrNull?.role == UserRole.owner;
    final brand = ref.watch(brandProvider);
    final themeMode = ref.watch(themeModeProvider);
    final appLocale = ref.watch(appLocaleProvider);
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(title: const Text('Appearance')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          // Language — personal, every user.
          _SectionHeader(l10n.languageTitle),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<Locale?>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: null,
                  label: Text(l10n.languageSystemDefault),
                ),
                ButtonSegment(
                  value: const Locale('en'),
                  label: Text(l10n.languageEnglish),
                ),
                ButtonSegment(
                  value: const Locale('fil'),
                  label: Text(l10n.languageFilipino),
                ),
              ],
              selected: {appLocale},
              onSelectionChanged: (selection) =>
                  ref.read(appLocaleProvider.notifier).set(selection.first),
            ),
          ),

          // Brightness — personal, every user.
          const _SectionHeader('Brightness'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Light'),
                ),
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto_outlined),
                  label: Text('System'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Dark'),
                ),
              ],
              selected: {themeMode},
              onSelectionChanged: (selection) =>
                  ref.read(themeModeProvider.notifier).set(selection.first),
            ),
          ),

          if (isOwner) ...[
            const _SectionHeader('Theme'),
            for (final preset in BrandPreset.values)
              _PresetTile(
                preset: preset,
                selected: brand.preset == preset,
                onTap: () => _save(context, ref, brand.copyWith(preset: preset)),
              ),
            const _SectionHeader('Accent color'),
            _AccentGrid(
              selected: brand.accent,
              onSelect: (color) =>
                  _save(context, ref, brand.copyWith(accent: color)),
              onUsePreset: () =>
                  _save(context, ref, brand.copyWith(clearAccent: true)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text(
                'Your theme applies to your tenants too.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ] else ...[
            const _SectionHeader('Theme'),
            ListTile(
              leading: _PalettePreview(kBrandPalettes[brand.preset]!),
              title: Text(brand.preset.label),
              subtitle: const Text('Set by your landlord'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _save(BuildContext context, WidgetRef ref, Brand next) async {
    try {
      await ref.read(brandProvider.notifier).save(next);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(apiErrorMessage(error, context.l10n))),
        );
      }
    }
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelMedium!.copyWith(
              color: context.colors.textSecondary,
              letterSpacing: 0.5,
            ),
      ),
    );
  }
}

/// Three dots (background, surface, accent) previewing a palette's light variant.
class _PalettePreview extends StatelessWidget {
  const _PalettePreview(this.palette);

  final BrandPalette palette;

  @override
  Widget build(BuildContext context) {
    final c = palette.light;
    Widget dot(Color color) => Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: context.colors.divider),
          ),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        dot(c.background),
        const SizedBox(width: 4),
        dot(c.surface),
        const SizedBox(width: 4),
        dot(c.accent),
      ],
    );
  }
}

class _PresetTile extends StatelessWidget {
  const _PresetTile({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final BrandPreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: _PalettePreview(kBrandPalettes[preset]!),
      title: Text(preset.label),
      trailing: selected
          ? Icon(Icons.check_circle, color: context.colors.accent)
          : null,
    );
  }
}

class _AccentGrid extends StatelessWidget {
  const _AccentGrid({
    required this.selected,
    required this.onSelect,
    required this.onUsePreset,
  });

  /// The custom accent, or null when the preset's own accent is in use.
  final Color? selected;
  final ValueChanged<Color> onSelect;
  final VoidCallback onUsePreset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          // "Use the preset's accent" (clears the custom override).
          _AccentDot(
            color: context.colors.surface,
            selected: selected == null,
            icon: Icons.format_color_reset_outlined,
            onTap: onUsePreset,
          ),
          for (final color in kCustomAccentSwatches)
            _AccentDot(
              color: color,
              selected: selected == color,
              onTap: () => onSelect(color),
            ),
        ],
      ),
    );
  }
}

class _AccentDot extends StatelessWidget {
  const _AccentDot({
    required this.color,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? colors.textPrimary : colors.divider,
            width: selected ? 3 : 1,
          ),
        ),
        child: icon != null
            ? Icon(icon, size: 18, color: colors.textSecondary)
            : selected
                ? Icon(Icons.check, size: 18, color: onAccentFor(color))
                : null,
      ),
    );
  }
}
