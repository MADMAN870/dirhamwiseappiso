import 'package:dirhamwise/core/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Money', () {
    test('parses common Moroccan and English formats', () {
      expect(Money.parseToCents('1,234.56'), 123456);
      expect(Money.parseToCents('1.234,56'), 123456);
      expect(Money.parseToCents('1 234'), 123400);
      expect(Money.parseToCents('١٢٣٤,٥٦ DH'), 123456);
      expect(Money.parseToCents('-12.50 MAD'), -1250);
    });

    test('formats signed amounts with two decimals', () {
      expect(Money.format(0), '0.00 DH');
      expect(Money.format(1250), '12.50 DH');
      expect(Money.format(-1250), '-12.50 DH');
      expect(Money.formatMachine(123456), '1234.56');
      expect(Money.formatMachine(-5), '-0.05');
    });

    test('rejects invalid or imprecise positive amounts', () {
      expect(() => Money.parseToCents(''), throwsFormatException);
      expect(() => Money.parseToCents('12.345'), throwsFormatException);
      expect(() => Money.parsePositiveToCents('0'), throwsFormatException);
      expect(() => Money.parseToCents('1000000000.01'), throwsFormatException);
    });
  });
}
