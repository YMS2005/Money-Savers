import 'package:flutter_test/flutter_test.dart';
import 'package:money_savers/l10n/strings.dart';
import 'package:money_savers/models/expense_model.dart';
import 'package:money_savers/services/money_format.dart';

void main() {
  Expense recurring({double daily = 15}) => Expense(
    id: '1',
    reason: 'Rent',
    amount: daily * 30,
    date: DateTime(2026, 1, 5, 9, 30),
    isRecurring: true,
    dailyAmount: daily,
    numberOfDays: 30,
  );

  tearDown(() {
    MoneyFormat.reset();
    S.set(AppLang.en);
  });

  test('round-trips through JSON', () {
    final original = recurring();
    final copy = Expense.fromJson(original.toJson());

    expect(copy.id, original.id);
    expect(copy.reason, original.reason);
    expect(copy.amount, original.amount);
    expect(copy.date, original.date);
    expect(copy.isRecurring, isTrue);
    expect(copy.dailyAmount, original.dailyAmount);
    expect(copy.numberOfDays, original.numberOfDays);
  });

  test('treats a missing isRecurring flag as one-time', () {
    final copy = Expense.fromJson({
      'id': '2',
      'reason': 'Coffee',
      'amount': 4,
      'date': DateTime(2026, 1, 1).toIso8601String(),
    });

    expect(copy.isRecurring, isFalse);
    expect(copy.dailyAmount, isNull);
    expect(copy.numberOfDays, isNull);
  });

  test('details use the currency from settings, not a hard-coded symbol', () {
    MoneyFormat.configure(symbol: 'LE', position: CurrencyPosition.after);

    expect(recurring().getDetails(), '15.00 LE/day × 30 days');
  });

  test('details are translated for Arabic', () {
    S.set(AppLang.ar);
    MoneyFormat.configure(symbol: 'ج.م', position: CurrencyPosition.after);

    final details = recurring().getDetails();

    expect(details, contains('في اليوم'));
    expect(details, contains('30'));
    expect(details, contains('ج.م'));
  });

  test('one-time expenses report as one-time', () {
    final expense = Expense(
      id: '3',
      reason: 'Book',
      amount: 20,
      date: DateTime(2026, 1, 1),
    );

    expect(expense.getDetails(), 'One-time');

    S.set(AppLang.ar);
    expect(expense.getDetails(), 'لمرة واحدة');
  });
}
