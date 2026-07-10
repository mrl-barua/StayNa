import 'package:boarding_house/core/utils/validators.dart';
import 'package:boarding_house/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l10n = AppLocalizationsEn();

  group('isValidEmail', () {
    test('accepts ordinary addresses', () {
      expect(isValidEmail('you@example.com'), isTrue);
      expect(isValidEmail('a.b+tag@sub.domain.co'), isTrue);
      expect(isValidEmail('NAME@EXAMPLE.COM'), isTrue);
      expect(isValidEmail('first.last@host.io'), isTrue);
    });

    test('rejects the cases the old !contains("@") check let through', () {
      // The previous validator only checked for a literal '@'.
      expect(isValidEmail('@'), isFalse);
      expect(isValidEmail('a@'), isFalse);
      expect(isValidEmail('@example.com'), isFalse);
      expect(isValidEmail('a@b'), isFalse, reason: 'no TLD');
      expect(isValidEmail('a @b.com'), isFalse, reason: 'leading space');
      expect(isValidEmail('a@ b.com'), isFalse, reason: 'space after @');
      expect(isValidEmail('a@b .com'), isFalse, reason: 'space in domain');
      expect(isValidEmail('a b@c.com'), isFalse, reason: 'space in local');
    });

    test('rejects empty / whitespace-only input', () {
      expect(isValidEmail(''), isFalse);
      expect(isValidEmail('   '), isFalse);
    });

    test('trims surrounding whitespace before validating', () {
      expect(isValidEmail('  you@example.com  '), isTrue);
    });
  });

  group('emailValidator (FormFieldValidator<String>)', () {
    test('returns null for a valid email', () {
      expect(emailValidator(l10n, 'you@example.com'), isNull);
    });

    test('returns an error message for null / invalid input', () {
      expect(emailValidator(l10n, null), isNotNull);
      expect(emailValidator(l10n, ''), isNotNull);
      expect(emailValidator(l10n, '@'), isNotNull);
      expect(emailValidator(l10n, 'a@'), isNotNull);
      expect(emailValidator(l10n, 'not-an-email'), isNotNull);
    });
  });

  group('parseAmount', () {
    test('parses plain numbers', () {
      expect(parseAmount('4500'), 4500);
      expect(parseAmount('450.5'), 450.5);
    });

    test('tolerates human money formatting (commas, spaces)', () {
      expect(parseAmount('1,500'), 1500);
      expect(parseAmount('1,500.50'), 1500.50);
      expect(parseAmount('12,345,678.9'), 12345678.9);
      expect(parseAmount('1 500'), 1500);
      expect(parseAmount(' 4500 '), 4500);
    });

    test('returns null for empty or junk input', () {
      expect(parseAmount(null), isNull);
      expect(parseAmount(''), isNull);
      expect(parseAmount('   '), isNull);
      expect(parseAmount('abc'), isNull);
      expect(parseAmount('1..5'), isNull);
    });
  });

  group('normalizeAmountText', () {
    test('strips commas and spaces only', () {
      expect(normalizeAmountText('1,500.50'), '1500.50');
      expect(normalizeAmountText(' 1 500 '), '1500');
      expect(normalizeAmountText('450'), '450');
    });
  });
}
