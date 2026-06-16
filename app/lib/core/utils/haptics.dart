import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Semantic haptics for key moments only (swipe fire, destructive confirm,
/// submit success/failure). Deliberately NOT wired into ordinary taps.
abstract final class Haptics {
  /// A swipe action fired (full swipe or revealed-button tap).
  static void impact() => HapticFeedback.mediumImpact();

  /// A swipe committed to a new bottom-nav tab (selection change). Lighter
  /// than [impact]; deliberately NOT wired into tab taps, only the gesture.
  static void selection() => HapticFeedback.selectionClick();

  /// An async operation succeeded (form submitted).
  static void success() => HapticFeedback.lightImpact();

  /// Destructive action confirmed, or an async operation failed.
  static void warning() {
    if (defaultTargetPlatform == TargetPlatform.android) {
      // On Android, heavyImpact maps to CONTEXT_CLICK — a weak tick that
      // feels LIGHTER than mediumImpact. vibrate() maps to LONG_PRESS,
      // the familiar strong buzz. (On iOS vibrate() is the harsh full
      // ringer vibration, hence the branch.)
      HapticFeedback.vibrate();
    } else {
      HapticFeedback.heavyImpact();
    }
  }
}
