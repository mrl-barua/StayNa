import '../../../l10n/l10n.dart';

/// Which role(s) an FAQ entry applies to; [FaqScreen] filters by the
/// signed-in user's role, always including [both].
enum FaqAudience { tenant, owner, both }

/// [question] and [answer] are functions of [AppLocalizations] rather than
/// plain strings so this static list can live outside a [BuildContext] while
/// still resolving fully localized copy at display time (`entry.question(
/// context.l10n)`).
class FaqEntry {
  const FaqEntry({
    required this.audience,
    required this.question,
    required this.answer,
  });

  final FaqAudience audience;
  final String Function(AppLocalizations l10n) question;
  final String Function(AppLocalizations l10n) answer;
}
