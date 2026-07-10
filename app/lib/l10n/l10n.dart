import 'package:flutter/widgets.dart';

import 'gen/app_localizations.dart';

export 'gen/app_localizations.dart';

/// Shorthand for the generated [AppLocalizations] lookup, mirroring the
/// existing `context.colors` pattern: `context.l10n.commonRetry`.
///
/// English only for now — the strings live in `lib/l10n/app_en.arb` and the
/// generated code in `lib/l10n/gen/` (checked in; regenerate with
/// `flutter gen-l10n` after editing the ARB — plain flutter tool, NOT
/// build_runner).
extension L10nX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
