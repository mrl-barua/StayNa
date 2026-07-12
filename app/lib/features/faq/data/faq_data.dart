import '../../../l10n/l10n.dart';
import '../domain/faq_entry.dart';

/// Static FAQ copy (IMPROVEMENTS.md §2) — no backend, no asset file. Every
/// answer describes actual implemented behavior; nothing here is aspirational.
/// Copy lives in the ARB (see `faqQ1`..`faqQ12` / `faqA1`..`faqA12`) — this
/// list only carries the role tagging and the localized-getter wiring.
const List<FaqEntry> faqEntries = [
  FaqEntry(
    audience: FaqAudience.both,
    question: _q1,
    answer: _a1,
  ),
  FaqEntry(
    audience: FaqAudience.tenant,
    question: _q2,
    answer: _a2,
  ),
  FaqEntry(
    audience: FaqAudience.tenant,
    question: _q3,
    answer: _a3,
  ),
  FaqEntry(
    audience: FaqAudience.tenant,
    question: _q4,
    answer: _a4,
  ),
  FaqEntry(
    audience: FaqAudience.tenant,
    question: _q5,
    answer: _a5,
  ),
  FaqEntry(
    audience: FaqAudience.tenant,
    question: _q6,
    answer: _a6,
  ),
  FaqEntry(
    audience: FaqAudience.tenant,
    question: _q7,
    answer: _a7,
  ),
  FaqEntry(
    audience: FaqAudience.owner,
    question: _q8,
    answer: _a8,
  ),
  FaqEntry(
    audience: FaqAudience.owner,
    question: _q9,
    answer: _a9,
  ),
  FaqEntry(
    audience: FaqAudience.owner,
    question: _q10,
    answer: _a10,
  ),
  FaqEntry(
    audience: FaqAudience.owner,
    question: _q11,
    answer: _a11,
  ),
  FaqEntry(
    audience: FaqAudience.owner,
    question: _q12,
    answer: _a12,
  ),
];

String _q1(AppLocalizations l10n) => l10n.faqQ1;
String _a1(AppLocalizations l10n) => l10n.faqA1;
String _q2(AppLocalizations l10n) => l10n.faqQ2;
String _a2(AppLocalizations l10n) => l10n.faqA2;
String _q3(AppLocalizations l10n) => l10n.faqQ3;
String _a3(AppLocalizations l10n) => l10n.faqA3;
String _q4(AppLocalizations l10n) => l10n.faqQ4;
String _a4(AppLocalizations l10n) => l10n.faqA4;
String _q5(AppLocalizations l10n) => l10n.faqQ5;
String _a5(AppLocalizations l10n) => l10n.faqA5;
String _q6(AppLocalizations l10n) => l10n.faqQ6;
String _a6(AppLocalizations l10n) => l10n.faqA6;
String _q7(AppLocalizations l10n) => l10n.faqQ7;
String _a7(AppLocalizations l10n) => l10n.faqA7;
String _q8(AppLocalizations l10n) => l10n.faqQ8;
String _a8(AppLocalizations l10n) => l10n.faqA8;
String _q9(AppLocalizations l10n) => l10n.faqQ9;
String _a9(AppLocalizations l10n) => l10n.faqA9;
String _q10(AppLocalizations l10n) => l10n.faqQ10;
String _a10(AppLocalizations l10n) => l10n.faqA10;
String _q11(AppLocalizations l10n) => l10n.faqQ11;
String _a11(AppLocalizations l10n) => l10n.faqA11;
String _q12(AppLocalizations l10n) => l10n.faqQ12;
String _a12(AppLocalizations l10n) => l10n.faqA12;
