import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/features/auth/domain/validators.dart';

void main() {
  group('normalizePhone', () {
    test('accepts common Indian formats', () {
      for (final input in [
        '9876543210',
        '98765 43210',
        '98765-43210',
        '09876543210',
        '+91 98765 43210',
        '+919876543210',
        '0091 9876543210',
        '(+91) 98765-43210',
      ]) {
        expect(AuthValidators.normalizePhone(input), '+919876543210', reason: input);
      }
    });

    test('accepts international numbers with a + prefix', () {
      expect(AuthValidators.normalizePhone('+44 7700 900123'), '+447700900123');
      expect(AuthValidators.normalizePhone('+1 (415) 555-0100'), '+14155550100');
    });

    test('rejects invalid numbers', () {
      for (final input in [
        '',
        '12345',
        '98765432',
        'abcdefghij',
        '+0123456789',
        '+1234567890123456',
      ]) {
        expect(AuthValidators.normalizePhone(input), isNull, reason: input);
      }
    });
  });

  test('identifier is an email or a phone number', () {
    expect(AuthValidators.normalizeIdentifier('  Asha@Example.COM '), 'asha@example.com');
    expect(AuthValidators.normalizeIdentifier('98765 43210'), '+919876543210');
    expect(AuthValidators.normalizeIdentifier('asha@'), isNull);
    expect(AuthValidators.identifier(''), isNotNull);
    expect(AuthValidators.identifier('asha@example.com'), isNull);
  });

  test('new passwords follow the API length rules', () {
    expect(AuthValidators.newPassword(''), isNotNull);
    expect(AuthValidators.newPassword('short'), contains('10'));
    expect(AuthValidators.newPassword(' ' * 12), isNotNull);
    expect(AuthValidators.newPassword('a' * 129), contains('128'));
    expect(AuthValidators.newPassword('correct horse battery'), isNull);
    expect(AuthValidators.confirmPassword('abc', 'abd'), isNotNull);
    expect(AuthValidators.confirmPassword('abc', 'abc'), isNull);
  });

  test('email is required only when asked', () {
    expect(AuthValidators.email('', required: false), isNull);
    expect(AuthValidators.email('', required: true), isNotNull);
    expect(AuthValidators.email('not-an-email', required: false), isNotNull);
    expect(AuthValidators.email('asha@example.com', required: true), isNull);
  });

  test('names need two characters', () {
    expect(AuthValidators.fullName(' A '), isNotNull);
    expect(AuthValidators.fullName('Al'), isNull);
    expect(AuthValidators.fullName('x' * 201), isNotNull);
  });

  test('codes are six digits', () {
    expect(AuthValidators.isCompleteCode('123456'), isTrue);
    expect(AuthValidators.isCompleteCode('12345'), isFalse);
    expect(AuthValidators.isCompleteCode('12a456'), isFalse);
  });

  test('phone numbers are masked for display', () {
    expect(AuthValidators.maskPhone('+919876543210'), '+91 98•••••210');
    expect(AuthValidators.maskPhone('+447700900123'), '+44•••••••123');
  });
}
