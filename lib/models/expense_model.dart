import '../l10n/strings.dart';
import '../services/money_format.dart';

class Expense {
  final String id;
  final String reason;
  final double
  amount; // المبلغ الإجمالي المخصوم (إما لمرة واحدة أو total = dailyAmount * numberOfDays)
  final DateTime date;
  final bool isRecurring;
  final double? dailyAmount; // المبلغ اليومي (إذا كان متكرر)
  final int? numberOfDays; // عدد الأيام (إذا كان متكرر)

  Expense({
    required this.id,
    required this.reason,
    required this.amount,
    required this.date,
    this.isRecurring = false,
    this.dailyAmount,
    this.numberOfDays,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'reason': reason,
    'amount': amount,
    'date': date.toIso8601String(),
    'isRecurring': isRecurring,
    'dailyAmount': dailyAmount,
    'numberOfDays': numberOfDays,
  };

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
    id: json['id'],
    reason: json['reason'],
    amount: (json['amount'] as num).toDouble(),
    date: DateTime.parse(json['date']),
    isRecurring: json['isRecurring'] ?? false,
    dailyAmount: json['dailyAmount'] != null
        ? (json['dailyAmount'] as num).toDouble()
        : null,
    numberOfDays: json['numberOfDays'],
  );

  /// نص تفصيلي للعرض في logs — uses the currency picked in settings.
  String getDetails() {
    if (isRecurring && dailyAmount != null && numberOfDays != null) {
      final perDay = MoneyFormat.format(dailyAmount!);
      return S.isArabic
          ? '$perDay في اليوم × $numberOfDays يوم'
          : '$perDay/day × $numberOfDays days';
    }
    return S.t('One-time');
  }
}
