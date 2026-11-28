import 'package:intl/intl.dart';

import '../../l10n/gen/app_localizations.dart';

final _pesoWhole = NumberFormat('#,##0');
final _pesoCents = NumberFormat('#,##0.00');
final _date = DateFormat('MMM d, yyyy');
final _dateShort = DateFormat('MMM d');

/// U+2212, the real minus sign: negative money reads "−₱680.00".
const _minus = '\u2212';

/// API sends Prisma decimals as strings ("4500"); accept num or String.
double parseDecimal(dynamic value) =>
    value is num ? value.toDouble() : double.parse(value as String);

/// Money renders with either no decimals (whole amounts, "₱1,500") or exactly
/// two ("₱1,500.50") — never a dangling single decimal like "₱1,500.5".
///
/// Negative amounts put the minus before the peso sign: "−₱680".
String formatPeso(num amount) {
  final isWhole = amount % 1 == 0;
  final digits = (isWhole ? _pesoWhole : _pesoCents).format(amount.abs());
  return '${amount < 0 ? _minus : ''}₱$digits';
}

/// Always two decimals, for ledgers: "₱8,000.00", "−₱680.00".
String formatPesoCents(num amount) =>
    '${amount < 0 ? _minus : ''}₱${_pesoCents.format(amount.abs())}';

/// "Nov 29, 2026" — the one date format shown to users.
String formatDate(DateTime date) => _date.format(date);

/// "Nov 29", where the year is obvious from context.
String formatDateShort(DateTime date) => _dateShort.format(date);

/// Activity-feed style timestamp: "Just now" → "5m ago" → "3h ago" →
/// "2d ago", falling back to the full date after a week. Copy comes from the
/// ARB; call as `formatRelativeDate(context.l10n, date)`.
String formatRelativeDate(AppLocalizations l10n, DateTime date) {
  final diff = DateTime.now().difference(date);
  if (diff.inMinutes < 1) return l10n.relativeJustNow;
  if (diff.inHours < 1) return l10n.relativeMinutesAgo(diff.inMinutes);
  if (diff.inDays < 1) return l10n.relativeHoursAgo(diff.inHours);
  if (diff.inDays < 7) return l10n.relativeDaysAgo(diff.inDays);
  return formatDate(date);
}

/// "5" -> "5th" with the right English ordinal suffix. The sentence around it
/// lives in the ARB ([AppLocalizations.dueDayOfEachMonth]); a locale whose
/// ordinals work differently (e.g. Filipino "ika-5") should format the whole
/// phrase in its own ARB entry rather than reusing this suffix logic.
String _ordinalDay(int day) {
  final suffix = switch (day % 10) {
    1 when day != 11 => 'st',
    2 when day != 12 => 'nd',
    3 when day != 13 => 'rd',
    _ => 'th',
  };
  return '$day$suffix';
}

/// "5" -> "5th of each month". `formatDueDay(context.l10n, day)`.
String formatDueDay(AppLocalizations l10n, int day) =>
    l10n.dueDayOfEachMonth(_ordinalDay(day));
