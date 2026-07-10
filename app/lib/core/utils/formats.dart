import 'package:intl/intl.dart';

import '../../l10n/gen/app_localizations.dart';

final _pesoWhole = NumberFormat('#,##0');
final _pesoCents = NumberFormat('#,##0.00');
final _date = DateFormat('MMM d, yyyy');

/// API sends Prisma decimals as strings ("4500"); accept num or String.
double parseDecimal(dynamic value) =>
    value is num ? value.toDouble() : double.parse(value as String);

/// Money renders with either no decimals (whole amounts, "₱1,500") or exactly
/// two ("₱1,500.50") — never a dangling single decimal like "₱1,500.5".
String formatPeso(num amount) {
  final isWhole = amount % 1 == 0;
  return '₱${(isWhole ? _pesoWhole : _pesoCents).format(amount)}';
}

String formatDate(DateTime date) => _date.format(date);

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
