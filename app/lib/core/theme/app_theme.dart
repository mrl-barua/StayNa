import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_spacing.dart';

/// Font families bundled in pubspec.yaml. Screens never name a family; they
/// take a style from the text theme.
abstract final class AppFonts {
  /// Amounts, screen titles, card titles, names.
  static const display = 'Bricolage Grotesque';

  /// Everything else.
  static const text = 'DM Sans';

  /// ₱ only — DM Sans has no peso glyph.
  static const pesoFallback = 'Peso';
}

/// Masigla theme (DESIGN.md §UI/UX): cards on a toned ground, pills, circles,
/// no borders, no dividers, no shadows.
///
/// Button hierarchy, one accent action per screen:
/// - [FilledButton] / [ElevatedButton]: the primary action — accent pill.
/// - [AppButtonStyles.ink]: the second action — ink pill.
/// - [OutlinedButton]: everything else — surface pill, no border.
/// - [TextButton]: inline links and dialog actions.
/// Destructive actions use [AppButtonStyles.dangerTint] and, for the final
/// confirm, [AppButtonStyles.dangerFilled].
abstract final class AppTheme {
  static ThemeData build(AppColors c, Brightness brightness) {
    final textTheme = _textTheme(c);
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: c.onAccent,
      secondary: c.accent,
      onSecondary: c.onAccent,
      error: c.danger,
      onError: c.overdueBg,
      surface: c.surface,
      onSurface: c.textPrimary,
      outline: c.sunk,
      scrim: c.scrim,
    );

    const pill = StadiumBorder();
    final cardShape = RoundedRectangleBorder(borderRadius: AppRadius.cardAll);
    final press = c.textPrimary.withValues(alpha: 0.08);

    ButtonStyle pillButton({
      required Color background,
      required Color foreground,
      Color? pressed,
    }) =>
        ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(64, Sizes.control)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: Insets.xl),
          ),
          shape: const WidgetStatePropertyAll(pill),
          side: const WidgetStatePropertyAll(BorderSide.none),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                // Stay readable through disabled/loading states so an
                // in-button spinner remains visible.
                ? background.withValues(alpha: 0.45)
                : states.contains(WidgetState.pressed)
                    ? (pressed ?? background)
                    : background,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? foreground.withValues(alpha: 0.7)
                : foreground,
          ),
          iconColor: WidgetStatePropertyAll(foreground),
          overlayColor:
              WidgetStatePropertyAll(foreground.withValues(alpha: 0.10)),
          iconSize: const WidgetStatePropertyAll(IconSizes.md),
        );

    final primaryButtonStyle = pillButton(
      background: c.accent,
      foreground: c.onAccent,
      pressed: c.accentPressed,
    );

    OutlineInputBorder fieldBorder([BorderSide side = BorderSide.none]) =>
        OutlineInputBorder(borderRadius: AppRadius.cardAll, borderSide: side);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: AppFonts.text,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: c.background,
      dividerColor: c.sunk,
      textTheme: textTheme,
      iconTheme: IconThemeData(color: c.textPrimary, size: IconSizes.lg),
      extensions: [c],
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      filledButtonTheme: FilledButtonThemeData(style: primaryButtonStyle),
      // No shadow tier, so any ElevatedButton renders as Filled.
      elevatedButtonTheme: ElevatedButtonThemeData(style: primaryButtonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: pillButton(background: c.surface, foreground: c.textPrimary),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.accent,
          disabledForegroundColor: c.textSecondary,
          minimumSize: const Size(Sizes.control, Sizes.control),
          padding: const EdgeInsets.symmetric(horizontal: Insets.md),
          shape: pill,
          textStyle: textTheme.labelLarge,
        ).copyWith(
          overlayColor:
              WidgetStatePropertyAll(c.accent.withValues(alpha: 0.10)),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, Sizes.control)),
          shape: const WidgetStatePropertyAll(pill),
          side: const WidgetStatePropertyAll(BorderSide.none),
          textStyle: WidgetStatePropertyAll(textTheme.labelMedium),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) ? c.surface : c.sunk,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? c.textPrimary
                : c.textSecondary,
          ),
          iconColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? c.textPrimary
                : c.textSecondary,
          ),
          overlayColor: WidgetStatePropertyAll(press),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.ink,
        foregroundColor: c.onInk,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: pill,
        extendedTextStyle: textTheme.labelLarge,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize:
              const WidgetStatePropertyAll(Size(Sizes.control, Sizes.control)),
          iconSize: const WidgetStatePropertyAll(IconSizes.lg),
          overlayColor: WidgetStatePropertyAll(press),
        ),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: Insets.screenH,
        minVerticalPadding: Insets.md,
        iconColor: c.textPrimary,
        textColor: c.textPrimary,
        titleTextStyle: textTheme.titleMedium,
        subtitleTextStyle: textTheme.bodySmall,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: c.ink,
        checkmarkColor: c.onInk,
        showCheckmark: false,
        side: BorderSide.none,
        shape: pill,
        labelStyle: textTheme.labelMedium,
        secondaryLabelStyle: textTheme.labelMedium!.copyWith(color: c.onInk),
        padding: const EdgeInsets.symmetric(
          horizontal: Insets.md,
          vertical: Insets.sm,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        // 18 vertical around a 16/1.45 line gives the 56-tall pill; the same
        // radius-28 border reads as a rounded card on multi-line text areas.
        contentPadding:
            const EdgeInsets.symmetric(horizontal: Insets.xl, vertical: 18),
        border: fieldBorder(),
        enabledBorder: fieldBorder(),
        disabledBorder: fieldBorder(),
        focusedBorder: fieldBorder(BorderSide(color: c.accent, width: 2)),
        errorBorder: fieldBorder(BorderSide(color: c.danger, width: 2)),
        focusedErrorBorder: fieldBorder(BorderSide(color: c.danger, width: 2)),
        hintStyle: textTheme.bodyLarge!.copyWith(color: c.textSecondary),
        helperStyle: textTheme.bodySmall,
        errorStyle: textTheme.bodySmall!.copyWith(color: c.danger),
        prefixIconColor: c.textSecondary,
        suffixIconColor: c.textSecondary,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.background,
        modalBackgroundColor: c.background,
        modalBarrierColor: c.scrim,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: true,
        dragHandleColor: c.sunk,
        shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        barrierColor: c.scrim,
        elevation: 0,
        shape: cardShape,
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyLarge,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.controlAll),
        textStyle: textTheme.bodyLarge,
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: cardShape,
      ),
      dividerTheme: DividerThemeData(color: c.sunk, thickness: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.accent,
        linearTrackColor: c.sunk,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: c.textPrimary,
        unselectedLabelColor: c.textSecondary,
        indicatorColor: c.textPrimary,
        dividerColor: Colors.transparent,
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
        backgroundColor: c.ink,
        elevation: 0,
        shape: pill,
        contentTextStyle: textTheme.bodyMedium!.copyWith(color: c.onInk),
      ),
    );
  }

  /// Scale: hero amount 72 / display 48 and 34 / title 22 / body 16 /
  /// small 13. Tracking is a percentage of the size (hero −4%, display −3%,
  /// title −1%). Display styles carry tabular figures for money.
  static TextTheme _textTheme(AppColors c) {
    TextStyle display(double size, double height, double tracking) => TextStyle(
          fontFamily: AppFonts.display,
          fontSize: size,
          fontWeight: FontWeight.w700,
          height: height,
          letterSpacing: size * tracking,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: c.textPrimary,
        );
    TextStyle text(
      double size,
      FontWeight weight, {
      Color? color,
      double height = 1.45,
    }) =>
        TextStyle(
          fontFamily: AppFonts.text,
          fontFamilyFallback: const [AppFonts.pesoFallback],
          fontSize: size,
          fontWeight: weight,
          height: height,
          letterSpacing: 0,
          color: color ?? c.textPrimary,
        );
    return TextTheme(
      displayLarge: display(72, 0.85, -0.04),
      displayMedium: display(48, 0.95, -0.03),
      displaySmall: display(34, 0.95, -0.03),
      headlineSmall: display(28, 1.05, -0.02),
      titleLarge: display(22, 1.15, -0.01),
      titleMedium: text(16, FontWeight.w600, height: 1.3),
      titleSmall: text(14, FontWeight.w600, height: 1.3),
      bodyLarge: text(16, FontWeight.w400),
      bodyMedium: text(14, FontWeight.w400),
      bodySmall: text(13, FontWeight.w400, color: c.textSecondary, height: 1.4),
      labelLarge: text(16, FontWeight.w600, height: 1.2),
      labelMedium: text(14, FontWeight.w600, height: 1.2),
      labelSmall: text(13, FontWeight.w600, height: 1.2),
    );
  }
}

/// Widget-level button variants beyond the themed defaults.
abstract final class AppButtonStyles {
  static ButtonStyle _fill(Color background, Color foreground) => ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? background.withValues(alpha: 0.45)
              : background,
        ),
        foregroundColor: WidgetStatePropertyAll(foreground),
        iconColor: WidgetStatePropertyAll(foreground),
        overlayColor:
            WidgetStatePropertyAll(foreground.withValues(alpha: 0.10)),
      );

  /// Ink pill for a screen's second action (on a [FilledButton]).
  static ButtonStyle ink(BuildContext context) =>
      _fill(context.colors.ink, context.colors.onInk);

  /// Overdue-tint pill that opens a destructive flow (on a [FilledButton]).
  static ButtonStyle dangerTint(BuildContext context) =>
      _fill(context.colors.overdueBg, context.colors.danger);

  /// Solid fill for the final confirm of a destructive flow.
  static ButtonStyle dangerFilled(BuildContext context) =>
      _fill(context.colors.dangerSolid, Colors.white);

  /// Danger-coloured text button (inline/dialog destructive action).
  static ButtonStyle dangerText(BuildContext context) {
    final danger = context.colors.danger;
    return ButtonStyle(
      foregroundColor: WidgetStatePropertyAll(danger),
      overlayColor: WidgetStatePropertyAll(danger.withValues(alpha: 0.10)),
    );
  }
}
