import 'package:flutter_test/flutter_test.dart';
import 'package:nirvika_mobile/features/authentication/screens/login_screen.dart';

/// Validators are pure functions shared by the login/register forms; they are the
/// first line of defence against malformed credentials reaching the API.
void main() {
  group('AuthValidators.phone', () {
    test('rejects an empty value', () {
      expect(AuthValidators.phone(''), isNotNull);
    });

    test('rejects a value without a country code / too short', () {
      expect(AuthValidators.phone('12345'), isNotNull);
      expect(AuthValidators.phone('0123456789'), isNotNull);
    });

    test('rejects non-numeric input', () {
      expect(AuthValidators.phone('abcdefgh'), isNotNull);
    });

    test('accepts an E.164 number with country code', () {
      expect(AuthValidators.phone('+919876543210'), isNull);
    });
  });

  group('AuthValidators.password', () {
    test('rejects empty and short passwords', () {
      expect(AuthValidators.password(''), isNotNull);
      expect(AuthValidators.password('short'), isNotNull);
    });

    test('accepts 8 characters or more', () {
      expect(AuthValidators.password('longenough'), isNull);
    });
  });
}
