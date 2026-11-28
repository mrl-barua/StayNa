import 'package:flutter/material.dart';

/// Masigla colour tokens (DESIGN.md §UI/UX). Widgets must use these via
/// `context.colors`, never raw hex.
///
/// Depth is a one-step change in tone: [background] (ground) → [surface] →
/// [sunk]. [ink] is the dark field for hero cards and the tab bar; [butter] is
/// reserved for money still owed. Status colours come as foreground/background
/// chip pairs: [success]/[paidBg], [warning]/[partialBg], [danger]/[overdueBg],
/// [neutral]/[neutralBg], [info]/[infoBg].
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.sunk,
    required this.ink,
    required this.onInk,
    required this.inkRaised,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.accentPressed,
    required this.onAccent,
    required this.butter,
    required this.onButter,
    required this.success,
    required this.paidBg,
    required this.warning,
    required this.partialBg,
    required this.danger,
    required this.overdueBg,
    required this.dangerSolid,
    required this.neutral,
    required this.neutralBg,
    required this.info,
    required this.infoBg,
    required this.scrim,
  });

  /// Screen ground.
  final Color background;

  /// Cards, fields, controls at rest.
  final Color surface;

  /// Segmented-control track, placeholders, empty pips.
  final Color sunk;

  /// Dark field: hero cards, tab bar, secondary buttons.
  final Color ink;
  final Color onInk;

  /// A surface sitting on an [ink] field.
  final Color inkRaised;
  final Color textPrimary;

  /// Secondary text only.
  final Color textSecondary;
  final Color accent;
  final Color accentPressed;

  /// Readable foreground on [accent]; picked by contrast because owners can
  /// choose their own accent.
  final Color onAccent;

  /// A full colour field behind any amount still owed.
  final Color butter;
  final Color onButter;

  /// Paid chip foreground (and success text).
  final Color success;
  final Color paidBg;

  /// Partial chip foreground (and warning text).
  final Color warning;
  final Color partialBg;

  /// Overdue chip foreground, error text, destructive button label.
  final Color danger;
  final Color overdueBg;

  /// Fill for the final confirm of a destructive action (white label).
  final Color dangerSolid;

  /// Unpaid, Full, inactive.
  final Color neutral;
  final Color neutralBg;

  /// In progress.
  final Color info;
  final Color infoBg;

  /// Flat scrim behind sheets and dialogs.
  final Color scrim;

  /// The active tab: a white pill with dark text in both themes.
  Color get navActive => onInk;
  Color get onNavActive => onButter;

  /// Icon on the active tab pill: the accent when it reads on white (3:1 for
  /// a non-text mark), otherwise ink.
  Color get navActiveIcon =>
      1.05 / (accent.computeLuminance() + 0.05) >= 3 ? accent : onButter;

  /// The old hairline token. Masigla has no lines; what used to be a divider
  /// is now the [sunk] tone.
  Color get divider => sunk;

  static const light = AppColors(
    background: Color(0xFFF1F1EF),
    surface: Color(0xFFFFFFFF),
    sunk: Color(0xFFE4E4E0),
    ink: Color(0xFF111114),
    onInk: Color(0xFFFFFFFF),
    inkRaised: Color(0xFF26262B),
    textPrimary: Color(0xFF111114),
    textSecondary: Color(0xFF4A4A52),
    accent: Color(0xFF0762EB),
    accentPressed: Color(0xFF0552C6),
    onAccent: Color(0xFFFFFFFF),
    butter: Color(0xFFFFD84D),
    onButter: Color(0xFF111114),
    success: Color(0xFF0B5A33),
    paidBg: Color(0xFFD5F2E0),
    warning: Color(0xFF6B4200),
    partialBg: Color(0xFFFFEDB3),
    danger: Color(0xFF96200F),
    overdueBg: Color(0xFFFFDCD3),
    dangerSolid: Color(0xFF96200F),
    neutral: Color(0xFF3F3F46),
    neutralBg: Color(0xFFE4E4E0),
    info: Color(0xFF0A3F9E),
    infoBg: Color(0xFFD6E6FF),
    scrim: Color(0x8C111114),
  );

  static const dark = AppColors(
    background: Color(0xFF0E0E10),
    surface: Color(0xFF1C1C20),
    sunk: Color(0xFF34343A),
    ink: Color(0xFF26262B),
    onInk: Color(0xFFF4F4F5),
    inkRaised: Color(0xFF34343A),
    textPrimary: Color(0xFFF4F4F5),
    textSecondary: Color(0xFFA1A1AA),
    accent: Color(0xFF4C9BFF),
    accentPressed: Color(0xFF7AB5FF),
    // White on #4C9BFF is only ~2.8:1, so the dark accent carries ink text.
    onAccent: Color(0xFF111114),
    butter: Color(0xFFFFD84D),
    onButter: Color(0xFF111114),
    success: Color(0xFF8FE3B3),
    paidBg: Color(0xFF12351F),
    warning: Color(0xFFFFD98A),
    partialBg: Color(0xFF3D2C00),
    danger: Color(0xFFFFB4A5),
    overdueBg: Color(0xFF4A1A12),
    dangerSolid: Color(0xFF96200F),
    neutral: Color(0xFFD4D4D8),
    neutralBg: Color(0xFF34343A),
    info: Color(0xFFA9C8FF),
    infoBg: Color(0xFF12284F),
    scrim: Color(0x8C111114),
  );

  /// Only the accent is themeable at runtime (owner presets and custom
  /// accents); every other token is fixed.
  @override
  AppColors copyWith({Color? accent, Color? accentPressed, Color? onAccent}) {
    return AppColors(
      background: background,
      surface: surface,
      sunk: sunk,
      ink: ink,
      onInk: onInk,
      inkRaised: inkRaised,
      textPrimary: textPrimary,
      textSecondary: textSecondary,
      accent: accent ?? this.accent,
      accentPressed: accentPressed ?? this.accentPressed,
      onAccent: onAccent ?? this.onAccent,
      butter: butter,
      onButter: onButter,
      success: success,
      paidBg: paidBg,
      warning: warning,
      partialBg: partialBg,
      danger: danger,
      overdueBg: overdueBg,
      dangerSolid: dangerSolid,
      neutral: neutral,
      neutralBg: neutralBg,
      info: info,
      infoBg: infoBg,
      scrim: scrim,
    );
  }

  // shortcut: theme changes snap at the midpoint instead of cross-fading 25
  // tokens; switch to per-field Color.lerp if the snap is ever noticeable.
  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) =>
      other is AppColors && t >= 0.5 ? other : this;
}

extension AppColorsX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
