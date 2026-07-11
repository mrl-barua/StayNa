import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_spacing.dart';

/// Flat content-first theme (design-system/MASTER.md).
/// Type scale 12/14/16/20/24/32, spacing 4/8 system, radius 8/12,
/// no shadows beyond elevation 1.
///
/// Button hierarchy (MASTER.md "primary button", one per screen):
/// - [FilledButton] / [ElevatedButton]: primary confirm/submit — solid accent.
/// - [OutlinedButton]: secondary — visible 1.5 border, on-surface label.
/// - [TextButton]: tertiary/inline only (links, dialog actions, footers).
/// Destructive actions use [AppButtonStyles.dangerFilled]/[dangerText].
abstract final class AppTheme {
  static ThemeData build(AppColors c, Brightness brightness) {
    final textTheme = _textTheme(c);
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: Colors.white,
      secondary: c.accent,
      onSecondary: Colors.white,
      error: c.danger,
      onError: Colors.white,
      surface: c.surface,
      onSurface: c.textPrimary,
      outline: c.divider,
    );

    // Accent-tinted selection fill (pill-nav convention: 12% light, 20% dark).
    final accentTint =
        c.accent.withValues(alpha: brightness == Brightness.dark ? 0.20 : 0.12);
    final controlShape =
        RoundedRectangleBorder(borderRadius: AppRadius.controlAll);

    // Shared geometry for the solid primary button (Filled + Elevated).
    final primaryButtonStyle = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: Insets.xl),
      ),
      shape: WidgetStatePropertyAll(controlShape),
      textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
      elevation: const WidgetStatePropertyAll(0),
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            // Keep the accent readable through disabled/loading states so an
            // in-button spinner (white) stays visible in both themes.
            ? c.accent.withValues(alpha: 0.45)
            : states.contains(WidgetState.pressed)
                ? c.accentPressed
                : c.accent,
      ),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? Colors.white.withValues(alpha: 0.85)
            : Colors.white,
      ),
      overlayColor: WidgetStatePropertyAll(
        Colors.white.withValues(alpha: 0.10),
      ),
      iconColor: const WidgetStatePropertyAll(Colors.white),
      iconSize: const WidgetStatePropertyAll(IconSizes.md),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: c.background,
      dividerColor: c.divider,
      textTheme: textTheme,
      iconTheme: IconThemeData(color: c.textPrimary, size: IconSizes.lg),
      extensions: [c],
      appBarTheme: AppBarTheme(
        backgroundColor: c.surface,
        foregroundColor: c.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        shape: Border(bottom: BorderSide(color: c.divider, width: 0.5)),
      ),
      filledButtonTheme: FilledButtonThemeData(style: primaryButtonStyle),
      // Elevated maps onto the same solid primary look: the flat design
      // system has no shadow tier, so any ElevatedButton renders as Filled.
      elevatedButtonTheme: ElevatedButtonThemeData(style: primaryButtonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: Insets.lg),
          ),
          shape: WidgetStatePropertyAll(controlShape),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? c.textSecondary
                : c.textPrimary,
          ),
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.pressed)
                  ? c.textSecondary
                  : c.divider,
              width: 1.5,
            ),
          ),
          overlayColor: WidgetStatePropertyAll(
            c.textPrimary.withValues(alpha: 0.08),
          ),
          iconSize: const WidgetStatePropertyAll(IconSizes.md),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.accent,
          disabledForegroundColor: c.textSecondary,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: Insets.md),
          shape: controlShape,
          textStyle: textTheme.labelLarge,
        ).copyWith(
          overlayColor: WidgetStatePropertyAll(
            c.accent.withValues(alpha: 0.10),
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 44)),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          side: WidgetStatePropertyAll(BorderSide(color: c.divider)),
          textStyle: WidgetStatePropertyAll(textTheme.labelMedium),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? accentTint
                : c.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? c.accent
                : c.textSecondary,
          ),
          iconColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? c.accent
                : c.textSecondary,
          ),
          overlayColor: WidgetStatePropertyAll(
            c.accent.withValues(alpha: 0.10),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.accent,
        foregroundColor: Colors.white,
        elevation: 1,
        focusElevation: 1,
        hoverElevation: 1,
        highlightElevation: 1,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        extendedTextStyle: textTheme.labelLarge,
      ),
      iconButtonTheme: IconButtonThemeData(
        // ≥48dp tap target with visible press feedback; color is inherited so
        // app bars, tinted icons and destructive icons keep their own tones.
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          iconSize: const WidgetStatePropertyAll(IconSizes.lg),
          overlayColor: WidgetStatePropertyAll(
            c.textPrimary.withValues(alpha: 0.08),
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: Insets.screenH,
        minVerticalPadding: Insets.md,
        iconColor: c.textSecondary,
        textColor: c.textPrimary,
        titleTextStyle: textTheme.bodyLarge,
        subtitleTextStyle:
            textTheme.bodySmall!.copyWith(color: c.textSecondary),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: accentTint,
        checkmarkColor: c.accent,
        side: BorderSide(color: c.divider),
        shape: const StadiumBorder(),
        labelStyle: textTheme.labelMedium,
        padding: const EdgeInsets.symmetric(
          horizontal: Insets.md,
          vertical: Insets.sm,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: c.divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: c.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: c.accent, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: c.danger),
        ),
        helperStyle: textTheme.bodySmall,
        errorStyle: textTheme.bodySmall!.copyWith(color: c.danger),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        elevation: 1,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.surface,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardAll,
          side: BorderSide(color: c.divider, width: 0.5),
        ),
        textStyle: textTheme.bodyMedium,
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: c.divider, width: 0.5),
        ),
      ),
      dividerTheme: DividerThemeData(color: c.divider, thickness: 0.5),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.accent,
        linearTrackColor: c.divider,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: c.accent,
        unselectedLabelColor: c.textSecondary,
        indicatorColor: c.accent,
        dividerColor: c.divider,
        labelStyle: textTheme.labelMedium,
        unselectedLabelStyle: textTheme.labelMedium,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.accent,
        selectionColor: c.accent.withValues(alpha: 0.30),
        selectionHandleColor: c.accent,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: brightness == Brightness.light
            ? const Color(0xFF111111)
            : const Color(0xFF262626),
        contentTextStyle:
            textTheme.bodyMedium!.copyWith(color: Colors.white),
      ),
    );
  }

  static TextTheme _textTheme(AppColors c) {
    TextStyle s(
      double size,
      FontWeight weight, {
      Color? color,
      double height = 1.5,
      double spacing = 0,
    }) =>
        TextStyle(
          fontSize: size,
          fontWeight: weight,
          height: height,
          letterSpacing: spacing,
          color: color ?? c.textPrimary,
        );
    // Scale 12/14/16/20/24/32 (MASTER.md). Headings tighten line-height and
    // tracking as they grow; labels gain a touch of tracking for clarity.
    return TextTheme(
      displaySmall: s(32, FontWeight.w700, height: 1.25, spacing: -0.5),
      headlineSmall: s(24, FontWeight.w700, height: 1.3, spacing: -0.25),
      titleLarge: s(20, FontWeight.w600, height: 1.3),
      titleMedium: s(16, FontWeight.w600, height: 1.4),
      titleSmall: s(14, FontWeight.w600, height: 1.4),
      bodyLarge: s(16, FontWeight.w400),
      bodyMedium: s(14, FontWeight.w400),
      bodySmall: s(12, FontWeight.w400, color: c.textSecondary),
      labelLarge: s(16, FontWeight.w500, spacing: 0.1),
      labelMedium: s(14, FontWeight.w500, spacing: 0.1),
      labelSmall: s(12, FontWeight.w500, spacing: 0.2),
    );
  }
}

/// Widget-level overrides for the destructive-action convention
/// (MASTER.md: destructive = danger color, confirmation dialog first).
abstract final class AppButtonStyles {
  /// Solid danger fill for the confirming primary of a destructive flow.
  static ButtonStyle dangerFilled(BuildContext context) {
    final colors = context.colors;
    return ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? colors.danger.withValues(alpha: 0.45)
            : colors.danger,
      ),
      foregroundColor: const WidgetStatePropertyAll(Colors.white),
    );
  }

  /// Danger-tinted text button (inline/dialog destructive action).
  static ButtonStyle dangerText(BuildContext context) {
    final danger = context.colors.danger;
    return ButtonStyle(
      foregroundColor: WidgetStatePropertyAll(danger),
      overlayColor: WidgetStatePropertyAll(danger.withValues(alpha: 0.10)),
    );
  }
}
