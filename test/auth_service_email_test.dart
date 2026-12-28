import 'package:flutter_test/flutter_test.dart';
import 'package:smart_wedding_hall/services/auth_service.dart';

void main() {
  test('accepts a valid Gmail address and trims surrounding whitespace', () {
    expect(
      AuthService.validateRegistrationEmail('  khan@gmail.com  '),
      isNull,
    );
  });

  test('accepts other properly formatted email domains', () {
    expect(
      AuthService.validateRegistrationEmail('khan@example.org'),
      isNull,
    );
  });

  test('rejects missing and malformed email addresses', () {
    expect(
      AuthService.validateRegistrationEmail(null),
      'Please enter your email address.',
    );
    expect(
      AuthService.validateRegistrationEmail(''),
      'Please enter your email address.',
    );
    expect(
      AuthService.validateRegistrationEmail('khan@'),
      'Please enter a valid email address.',
    );
    expect(
      AuthService.validateRegistrationEmail('khan@gmail'),
      'Please enter a valid email address.',
    );
  });

  test('rejects spaces within the email address', () {
    expect(
      AuthService.validateRegistrationEmail('sarif mail@gmail.com'),
      'Email addresses cannot contain spaces.',
    );
    expect(
      AuthService.validateRegistrationEmail('sarif [mail@gmail.com]'),
      'Email addresses cannot contain spaces.',
    );
  });
}
