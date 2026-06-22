import 'package:boarding_house/core/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
      expect(emailValidator('you@example.com'), isNull);
    });

    test('returns an error message for null / invalid input', () {
      expect(emailValidator(null), isNotNull);
      expect(emailValidator(''), isNotNull);
      expect(emailValidator('@'), isNotNull);
      expect(emailValidator('a@'), isNotNull);
      expect(emailValidator('not-an-email'), isNotNull);
    });
  });
}
