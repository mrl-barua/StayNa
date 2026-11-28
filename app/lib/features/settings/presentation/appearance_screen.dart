import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palettes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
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
      appBar: AppTopBar(title: l10n.profileAppearance),
      body: ListView(
        padding: EdgeInsets.only(bottom: navBarInset(context)),
        children: [
          // Language — personal, every user.
          SectionHeader(title: l10n.languageTitle),
          Padding(
            padding: Insets.screenH,
            child: SegmentedControl<Locale?>(
              segments: {
                null: l10n.languageSystemDefault,
                const Locale('en'): l10n.languageEnglish,
                const Locale('fil'): l10n.languageFilipino,
              },
              selected: appLocale,
              onChanged: (locale) =>
                  ref.read(appLocaleProvider.notifier).set(locale),
            ),
          ),

          // Brightness — personal, every user.
          SectionHeader(title: l10n.appearanceBrightness),
          Padding(
            padding: Insets.screenH,
            child: SegmentedControl<ThemeMode>(
              segments: {
                ThemeMode.light: l10n.appearanceLight,
                ThemeMode.system: l10n.appearanceSystem,
                ThemeMode.dark: l10n.appearanceDark,
              },
              selected: themeMode,
              onChanged: (mode) =>
                  ref.read(themeModeProvider.notifier).set(mode),
            ),
          ),

          SectionHeader(title: l10n.appearanceTheme),
          if (isOwner) ...[
            Padding(
              padding: Insets.screenH,
              child: AppCard(
                padding: const EdgeInsets.symmetric(vertical: Insets.sm),
                child: Column(
                  children: [
                    for (final preset in BrandPreset.values)
                      Semantics(
                        inMutuallyExclusiveGroup: true,
                        checked: brand.preset == preset,
                        child: ListRow(
                          leading: Icon(
                            brand.preset == preset
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            color: brand.preset == preset
                                ? context.colors.accent
                                : context.colors.textPrimary,
                          ),
                          title: preset.label,
                          trailing: _PresetDot(preset),
                          onTap: () => _save(
                            context,
                            ref,
                            brand.copyWith(preset: preset),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SectionHeader(title: l10n.appearanceAccent),
            Padding(
              padding: Insets.screenH,
              child: Wrap(
                spacing: Insets.md,
                runSpacing: Insets.md,
                children: [
                  // "Use the preset's accent" (clears the custom override).
                  _AccentDot(
                    color: context.colors.surface,
                    selected: brand.accent == null,
                    label: l10n.appearanceUseThemeAccent,
                    icon: Icons.format_color_reset_outlined,
                    onTap: () =>
                        _save(context, ref, brand.copyWith(clearAccent: true)),
                  ),
                  for (final (index, color) in kCustomAccentSwatches.indexed)
                    _AccentDot(
                      color: color,
                      selected: brand.accent == color,
                      label: l10n.appearanceAccentSwatch('${index + 1}'),
                      onTap: () =>
                          _save(context, ref, brand.copyWith(accent: color)),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Insets.cardPad,
                Insets.md,
                Insets.lg,
                0,
              ),
              child: Text(
                l10n.appearanceTenantsNote,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ] else
            Padding(
              padding: Insets.screenH,
              child: AppCard(
                padding: const EdgeInsets.symmetric(vertical: Insets.sm),
                child: ListRow(
                  title: brand.preset.label,
                  subtitle: l10n.appearanceSetByLandlord,
                  trailing: _PresetDot(brand.preset),
                ),
              ),
            ),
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

/// A preset is an accent: one dot in that accent for the current brightness.
class _PresetDot extends StatelessWidget {
  const _PresetDot(this.preset);

  final BrandPreset preset;

  @override
  Widget build(BuildContext context) {
    final palette = kBrandPalettes[preset]!;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: IconSizes.lg,
      height: IconSizes.lg,
      decoration: ShapeDecoration(
        color: dark ? palette.dark.accent : palette.light.accent,
        shape: const CircleBorder(),
      ),
    );
  }
}

class _AccentDot extends StatelessWidget {
  const _AccentDot({
    required this.color,
    required this.selected,
    required this.label,
    required this.onTap,
    this.icon,
  });

  final Color color;
  final bool selected;

  /// Tooltip and screen-reader label.
  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: Sizes.control,
            height: Sizes.control,
            decoration: ShapeDecoration(
              color: color,
              shape: CircleBorder(
                side: selected
                    ? BorderSide(color: colors.textPrimary, width: 3)
                    : BorderSide.none,
              ),
            ),
            child: icon != null
                ? Icon(icon, size: IconSizes.md, color: colors.textPrimary)
                : selected
                    ? Icon(
                        Icons.check,
                        size: IconSizes.md,
                        color: onAccentFor(color),
                      )
                    : null,
          ),
        ),
      ),
    );
  }
}
