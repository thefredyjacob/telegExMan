import 'package:uuid/uuid.dart';

/// Creates a stable UUID v4 for a ledger entity.
String newLedgerId() => const Uuid().v4();

/// Exact monetary value. [minorUnits] is never represented with a double.
final class Money implements Comparable<Money> {
  const Money._({
    required this.minorUnits,
    required this.currencyCode,
    required this.scale,
  });

  final int minorUnits;
  final String currencyCode;
  final int scale;

  factory Money.fromMinorUnits({
    required int minorUnits,
    required String currencyCode,
    required int scale,
  }) {
    _validateCurrency(currencyCode, scale);
    return Money._(
      minorUnits: minorUnits,
      currencyCode: currencyCode,
      scale: scale,
    );
  }

  /// Parses a decimal string without passing through floating-point math.
  factory Money.parse({
    required String decimal,
    required String currencyCode,
    required int scale,
  }) {
    _validateCurrency(currencyCode, scale);
    final match = RegExp(r'^([+-]?)(\d+)(?:\.(\d+))?$')
        .firstMatch(decimal.trim());
    if (match == null) {
      throw FormatException('Invalid decimal amount: $decimal');
    }

    final fraction = match.group(3) ?? '';
    if (fraction.length > scale) {
      throw FormatException('Amount has more than $scale decimal places.');
    }
    final factor = BigInt.from(10).pow(scale);
    final whole = BigInt.parse(match.group(2)!);
    final fractional = fraction.isEmpty
        ? BigInt.zero
        : BigInt.parse(fraction.padRight(scale, '0'));
    var value = whole * factor + fractional;
    if (match.group(1) == '-') value = -value;

    final min = BigInt.from(-0x7fffffffffffffff) - BigInt.one;
    final max = BigInt.from(0x7fffffffffffffff);
    if (value < min || value > max) {
      throw const FormatException(
        'Amount is outside the supported integer range.',
      );
    }
    return Money._(
      minorUnits: value.toInt(),
      currencyCode: currencyCode,
      scale: scale,
    );
  }

  Money operator +(Money other) {
    _requireSameUnit(other);
    return _fromBigInt(BigInt.from(minorUnits) + BigInt.from(other.minorUnits));
  }

  Money operator -(Money other) {
    _requireSameUnit(other);
    return _fromBigInt(BigInt.from(minorUnits) - BigInt.from(other.minorUnits));
  }

  Money operator -() => _fromBigInt(-BigInt.from(minorUnits));

  Money _fromBigInt(BigInt value) {
    final min = BigInt.from(-0x7fffffffffffffff) - BigInt.one;
    final max = BigInt.from(0x7fffffffffffffff);
    if (value < min || value > max) {
      throw RangeError('Money arithmetic exceeds the supported integer range.');
    }
    return Money._(
      minorUnits: value.toInt(),
      currencyCode: currencyCode,
      scale: scale,
    );
  }

  @override
  int compareTo(Money other) {
    _requireSameUnit(other);
    return minorUnits.compareTo(other.minorUnits);
  }

  String toDecimalString() {
    final negative = minorUnits < 0;
    final digits = BigInt.from(minorUnits)
        .abs()
        .toString()
        .padLeft(scale + 1, '0');
    if (scale == 0) return '${negative ? '-' : ''}$digits';
    final split = digits.length - scale;
    return '${negative ? '-' : ''}${digits.substring(0, split)}.'
        '${digits.substring(split)}';
  }

  void _requireSameUnit(Money other) {
    if (currencyCode != other.currencyCode || scale != other.scale) {
      throw ArgumentError(
        'Cannot combine $currencyCode/$scale with '
        '${other.currencyCode}/${other.scale}.',
      );
    }
  }

  static void _validateCurrency(String code, int scale) {
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(code)) {
      throw ArgumentError.value(
        code,
        'currencyCode',
        'Use a 3-letter uppercase code.',
      );
    }
    if (scale < 0 || scale > 6) {
      throw ArgumentError.value(scale, 'scale', 'Must be between 0 and 6.');
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Money &&
      other.minorUnits == minorUnits &&
      other.currencyCode == currencyCode &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(minorUnits, currencyCode, scale);

  @override
  String toString() => '$currencyCode ${toDecimalString()}';
}
