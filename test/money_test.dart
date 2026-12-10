import 'package:flutter_test/flutter_test.dart';
import 'package:teleg_ex_man/features/ledger/domain/money.dart';

void main() {
  group('Money', () {
    test('parses and formats exact decimal values', () {
      final money = Money.parse(
        decimal: '1234.50',
        currencyCode: 'AED',
        scale: 2,
      );
      expect(money.minorUnits, 123450);
      expect(money.toDecimalString(), '1234.50');
    });

    test('handles negative values and zero-scale currencies', () {
      expect(
        Money.parse(
          decimal: '-12.3',
          currencyCode: 'USD',
          scale: 2,
        ).toDecimalString(),
        '-12.30',
      );
      expect(
        Money.parse(
          decimal: '125',
          currencyCode: 'JPY',
          scale: 0,
        ).toDecimalString(),
        '125',
      );
    });

    test('adds and subtracts only matching currency and scale', () {
      final a = Money.fromMinorUnits(
        minorUnits: 100,
        currencyCode: 'AED',
        scale: 2,
      );
      final b = Money.fromMinorUnits(
        minorUnits: 25,
        currencyCode: 'AED',
        scale: 2,
      );
      expect((a + b).minorUnits, 125);
      expect((a - b).minorUnits, 75);
      expect(
        () =>
            a +
            Money.fromMinorUnits(minorUnits: 1, currencyCode: 'USD', scale: 2),
        throwsArgumentError,
      );
    });

    test('rejects excessive decimal places and malformed currency', () {
      expect(
        () => Money.parse(decimal: '1.001', currencyCode: 'AED', scale: 2),
        throwsFormatException,
      );
      expect(
        () =>
            Money.fromMinorUnits(minorUnits: 1, currencyCode: 'aed', scale: 2),
        throwsArgumentError,
      );
    });
  });
}
