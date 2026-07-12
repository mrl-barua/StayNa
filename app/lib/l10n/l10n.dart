import 'package:flutter/widgets.dart';

import 'gen/app_localizations.dart';

export 'gen/app_localizations.dart';

/// Shorthand for the generated [AppLocalizations] lookup, mirroring the
/// existing `context.colors` pattern: `context.l10n.commonRetry`.
///
/// English + Filipino: the strings live in `lib/l10n/app_en.arb` and
/// `lib/l10n/app_fil.arb`, with the generated code in `lib/l10n/gen/`
/// (checked in; regenerate with `flutter gen-l10n` after editing an ARB —
/// plain flutter tool, NOT build_runner). The active locale is chosen by
/// `appLocaleProvider` (system by default, or pinned via the language picker
/// in Appearance settings).
extension L10nX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
