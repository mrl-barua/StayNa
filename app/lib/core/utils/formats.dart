import 'package:intl/intl.dart';

final _peso = NumberFormat('#,##0.##');
final _date = DateFormat('MMM d, yyyy');

/// API sends Prisma decimals as strings ("4500"); accept num or String.
double parseDecimal(dynamic value) =>
    value is num ? value.toDouble() : double.parse(value as String);

String formatPeso(num amount) => '₱${_peso.format(amount)}';

String formatDate(DateTime date) => _date.format(date);

/// Activity-feed style timestamp: "Just now" → "5m ago" → "3h ago" →
/// "2d ago", falling back to the full date after a week.
String formatRelativeDate(DateTime date) {
  final diff = DateTime.now().difference(date);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inHours < 1) return '${diff.inMinutes}m ago';
  if (diff.inDays < 1) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return formatDate(date);
}

/// "5" -> "5th of each month" with the right ordinal suffix.
String formatDueDay(int day) {
  final suffix = switch (day % 10) {
    1 when day != 11 => 'st',
    2 when day != 12 => 'nd',
    3 when day != 13 => 'rd',
    _ => 'th',
  };
  return '$day$suffix of each month';
}
