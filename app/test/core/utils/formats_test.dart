import 'package:boarding_house/core/utils/formats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
      expect(formatDueDay(1), '1st of each month');
      expect(formatDueDay(2), '2nd of each month');
      expect(formatDueDay(3), '3rd of each month');
      expect(formatDueDay(5), '5th of each month');
      expect(formatDueDay(11), '11th of each month');
      expect(formatDueDay(12), '12th of each month');
      expect(formatDueDay(13), '13th of each month');
      expect(formatDueDay(21), '21st of each month');
      expect(formatDueDay(22), '22nd of each month');
      expect(formatDueDay(23), '23rd of each month');
      expect(formatDueDay(31), '31st of each month');
    });
  });
}
