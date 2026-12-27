import 'package:flutter_test/flutter_test.dart';
import 'package:money_savers/services/money_format.dart';

void main() {
  tearDown(MoneyFormat.reset);

  test('formats with the symbol before the amount by default', () {
    expect(MoneyFormat.format(12.5), '\$12.50');
    expect(MoneyFormat.format(0), '\$0.00');
    expect(MoneyFormat.format(1234.567), '\$1234.57');
  });

  test('formats with the symbol after the amount when configured', () {
    MoneyFormat.configure(symbol: 'LE', position: CurrencyPosition.after);

    expect(MoneyFormat.format(12.5), '12.50 LE');
    expect(MoneyFormat.format(0), '0.00 LE');
  });

  test('falls back to the default symbol when given an empty one', () {
    MoneyFormat.configure(symbol: '  ', position: CurrencyPosition.before);

    expect(MoneyFormat.symbol, MoneyFormat.defaultSymbol);
    expect(MoneyFormat.format(3), '\$3.00');
  });

  test('parses typed amounts, commas, and a pasted symbol', () {
    MoneyFormat.configure(symbol: '\$', position: CurrencyPosition.before);

    expect(MoneyFormat.parse('12.50'), 12.5);
    expect(MoneyFormat.parse(' 1,250.75 '), 1250.75);
    expect(MoneyFormat.parse('\$42'), 42);
    expect(MoneyFormat.parse(''), isNull);
    expect(MoneyFormat.parse(null), isNull);
    expect(MoneyFormat.parse('abc'), isNull);
  });

  test('round-trips the position name used in storage', () {
    expect(
      MoneyFormat.positionFromName(
        MoneyFormat.positionName(CurrencyPosition.after),
      ),
      CurrencyPosition.after,
    );
    expect(MoneyFormat.positionFromName('nonsense'), CurrencyPosition.before);
  });
}
