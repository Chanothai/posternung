import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/features/payment/presentation/payment_number_format.dart';

void main() {
  test('a 10-digit account is grouped xxx-x-xxxxx-x, for the eye only', () {
    expect(formatAccountNumberForDisplay('1111111111'), '111-1-11111-1');
    expect(formatAccountNumberForDisplay('0123456789'), '012-3-45678-9');
  });

  test('any other length is returned exactly as given — never guessed at', () {
    for (final raw in ['', '123456789', '12345678901', '111111111111']) {
      expect(formatAccountNumberForDisplay(raw), raw);
    }
  });

  test('a non-digit string is returned untouched', () {
    expect(formatAccountNumberForDisplay('1111-111111'), '1111-111111');
  });

  test('PromptPay: 10 digits grouped xxx-xxx-xxxx, 15 digits left alone', () {
    expect(formatPromptPayForDisplay('0000000000'), '000-000-0000');
    expect(formatPromptPayForDisplay('123456789012345'), '123456789012345');
  });
}
