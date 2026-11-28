import 'package:boarding_house/core/utils/formats.dart';
import 'package:boarding_house/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The concrete English messages class works without a widget tree, so pure
  // formatting tests stay plain unit tests.
  final l10n = AppLocalizationsEn();

  group('negative money', () {
    test('puts a real minus sign before the peso sign', () {
      expect(formatPeso(-680), '\u2212₱680');
      expect(formatPeso(-680.5), '\u2212₱680.50');
      expect(formatPesoCents(-680), '\u2212₱680.00');
    });

    test('formatPesoCents always shows centavos', () {
      expect(formatPesoCents(8000), '₱8,000.00');
      expect(formatPesoCents(0), '₱0.00');
    });
  });

  test('dates never render as ISO strings', () {
    expect(formatDate(DateTime(2026, 11, 29)), 'Nov 29, 2026');
    expect(formatDateShort(DateTime(2026, 11, 29)), 'Nov 29');
  });

  group('formatPeso', () {
    test('whole amounts render with no decimals', () {
      expect(formatPeso(1500), '₱1,500');
      expect(formatPeso(1500.0), '₱1,500');
      expect(formatPeso(0), '₱0');
    });

    test('fractional amounts always render exactly two decimals', () {
      expect(formatPeso(1500.5), '₱1,500.50');
      expect(formatPeso(1500.55), '₱1,500.55');
      expect(formatPeso(99.9), '₱99.90');
      expect(formatPeso(0.25), '₱0.25');
    });

    test('groups thousands', () {
      expect(formatPeso(1234567.89), '₱1,234,567.89');
      expect(formatPeso(1000000), '₱1,000,000');
    });
  });

  group('parseDecimal', () {
    test('accepts num or String (Prisma decimals arrive as strings)', () {
      expect(parseDecimal(4500), 4500.0);
      expect(parseDecimal('4500'), 4500.0);
      expect(parseDecimal('4500.75'), 4500.75);
    });
  });

  group('formatDueDay', () {
    test('picks the right ordinal suffix', () {
      expect(formatDueDay(l10n, 1), '1st of each month');
      expect(formatDueDay(l10n, 2), '2nd of each month');
      expect(formatDueDay(l10n, 3), '3rd of each month');
      expect(formatDueDay(l10n, 5), '5th of each month');
      expect(formatDueDay(l10n, 11), '11th of each month');
      expect(formatDueDay(l10n, 12), '12th of each month');
      expect(formatDueDay(l10n, 13), '13th of each month');
      expect(formatDueDay(l10n, 21), '21st of each month');
      expect(formatDueDay(l10n, 22), '22nd of each month');
      expect(formatDueDay(l10n, 23), '23rd of each month');
      expect(formatDueDay(l10n, 31), '31st of each month');
    });
  });
}
