import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../models/expense_model.dart';
import '../services/money_format.dart';
import '../theme.dart';
import '../widgets/flux.dart';

class StatisticsScreen extends StatelessWidget {
  final List<Expense> expenses;

  const StatisticsScreen({super.key, required this.expenses});

  static const List<Color> _palette = [
    AppColors.primary,
    AppColors.primarySoft,
    AppColors.primaryFaint,
    AppColors.primaryDeep,
    AppColors.neon,
  ];

  @override
  Widget build(BuildContext context) {
    final categoryTotal = <String, double>{};
    final categoryCount = <String, int>{};

    for (final expense in expenses) {
      categoryTotal[expense.reason] =
          (categoryTotal[expense.reason] ?? 0) + expense.amount;
      categoryCount[expense.reason] = (categoryCount[expense.reason] ?? 0) + 1;
    }

    final sortedByAmount = categoryTotal.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final sortedByCount = categoryCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final topByAmount = sortedByAmount.take(5).toList();
    final topByCount = sortedByCount.take(5).toList();
    final total = expenses.fold(0.0, (sum, e) => sum + e.amount);
    final average = expenses.isEmpty ? 0.0 : total / expenses.length;

    return Scaffold(
      appBar: AppBar(title: Text(S.t('Insights'))),
      body: FluxBackground(
        child: SafeArea(
          top: false,
          bottom: false,
          child: expenses.isEmpty
              ? _buildEmpty()
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 760;

                    final categorySection = _buildSection(
                      title: S.t('By category'),
                      trailing: '${S.t('TOP')} ${topByAmount.length}',
                      revealIndex: 1,
                      child: Column(
                        children: [
                          for (var i = 0; i < topByAmount.length; i++)
                            _buildCategoryRow(
                              topByAmount[i],
                              total,
                              i,
                              isLast: i == topByAmount.length - 1,
                            ),
                        ],
                      ),
                    );

                    final frequencySection = _buildSection(
                      title: S.t('Most frequent'),
                      revealIndex: wide ? 1 : 3,
                      child: Column(
                        children: [
                          for (var i = 0; i < topByCount.length; i++)
                            _buildFrequencyRow(
                              topByCount[i],
                              i,
                              isLast: i == topByCount.length - 1,
                            ),
                        ],
                      ),
                    );

                    return FluxCanvas(
                      maxWidth: 960,
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          0,
                          6,
                          0,
                          MediaQuery.paddingOf(context).bottom + 32,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FluxReveal(
                              index: 0,
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: wide ? 20 : 0,
                                ),
                                child: _buildSummaryPanel(
                                  total: total,
                                  average: average,
                                  count: expenses.length,
                                  categoryCount: categoryTotal.length,
                                  largestCategory: topByAmount.first.key,
                                  rounded: wide,
                                ),
                              ),
                            ),
                            const SizedBox(height: 22),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              child: wide
                                  ? Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(child: categorySection),
                                        const SizedBox(width: 24),
                                        Expanded(child: frequencySection),
                                      ],
                                    )
                                  : Column(
                                      children: [
                                        categorySection,
                                        const SizedBox(height: 24),
                                        frequencySection,
                                      ],
                                    ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildSummaryPanel({
    required double total,
    required double average,
    required int count,
    required int categoryCount,
    required String largestCategory,
    required bool rounded,
  }) {
    final radius = BorderRadius.circular(rounded ? 20 : 0);

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: AppGradients.panel,
        borderRadius: radius,
        border: rounded
            ? Border.all(color: AppColors.borderStrong)
            : const Border(
                top: BorderSide(color: AppColors.border),
                bottom: BorderSide(color: AppColors.border),
              ),
        boxShadow: rounded
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.16),
                  blurRadius: 34,
                  spreadRadius: -8,
                  offset: const Offset(0, 12),
                ),
              ]
            : null,
      ),
      child: Stack(
        children: [
          Positioned(
            right: -50,
            top: -70,
            child: Pulse(
              duration: const Duration(seconds: 5),
              minOpacity: 0.5,
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.primary.withValues(alpha: 0.22),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      S.t('TOTAL SPENT'),
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: S.tracking(1.2),
                        fontWeight: FontWeight.w600,
                        color: AppColors.textFaint,
                      ),
                    ),
                    const Spacer(),
                    Pulse(
                      duration: const Duration(seconds: 2, milliseconds: 600),
                      child: FluxTag(
                        label: S.entries(count),
                        icon: Icons.insights_outlined,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: AnimatedMoney(
                      value: total,
                      style: const TextStyle(
                        fontSize: 38,
                        height: 1.02,
                        letterSpacing: -1.2,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${S.transactions(count)} · ${S.categories(categoryCount)}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textFaint,
                  ),
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _buildTextMetric(S.t('Top category'), largestCategory),
                    Container(
                      width: 1,
                      height: 26,
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      color: AppColors.border,
                    ),
                    _buildMoneyMetric(S.t('Average'), average),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextMetric(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9,
              letterSpacing: S.tracking(0.8),
              fontWeight: FontWeight.w600,
              color: AppColors.textFaint,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMoneyMetric(String label, double value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 9,
              letterSpacing: S.tracking(0.8),
              fontWeight: FontWeight.w600,
              color: AppColors.textFaint,
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: AnimatedMoney(
                value: value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primarySoft,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required int revealIndex,
    required Widget child,
    String? trailing,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FluxReveal(
          index: revealIndex,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text,
                  letterSpacing: -0.1,
                ),
              ),
              if (trailing != null)
                Text(
                  trailing,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textFaint,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        FluxReveal(index: revealIndex + 1, child: _card(child)),
      ],
    );
  }

  Widget _card(Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.07),
            blurRadius: 24,
            spreadRadius: -10,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildCategoryRow(
    MapEntry<String, double> entry,
    double total,
    int index, {
    required bool isLast,
  }) {
    final percentage = total > 0 ? (entry.value / total) * 100 : 0.0;
    final color = _palette[index % _palette.length];

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.8),
                      blurRadius: 7,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Text(
                  entry.key,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.text,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                MoneyFormat.format(entry.value),
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${percentage.toStringAsFixed(0)}%',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primarySoft,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: percentage / 100),
              duration: Duration(milliseconds: 700 + index * 120),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 5,
                backgroundColor: AppColors.border,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFrequencyRow(
    MapEntry<String, int> entry,
    int index, {
    required bool isLast,
  }) {
    final count = entry.value;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  gradient: AppGradients.iconTile,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Center(
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primarySoft,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  entry.key,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.text,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                S.times(count),
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        if (!isLast) const Divider(height: 1),
      ],
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.insights_outlined,
            size: 42,
            color: AppColors.textFaint,
          ),
          const SizedBox(height: 12),
          Text(
            S.t('No expenses recorded yet'),
            style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
          const SizedBox(height: 4),
          Text(
            S.t('Insights appear once you add an expense'),
            style: const TextStyle(fontSize: 11, color: AppColors.textFaint),
          ),
        ],
      ),
    );
  }
}
