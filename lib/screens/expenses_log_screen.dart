import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../models/expense_model.dart';
import '../theme.dart';
import '../widgets/flux.dart';

class ExpensesLogScreen extends StatefulWidget {
  final List<Expense> expenses;
  final Function(Expense) onDeleteExpense;

  const ExpensesLogScreen({
    super.key,
    required this.expenses,
    required this.onDeleteExpense,
  });

  @override
  State<ExpensesLogScreen> createState() => _ExpensesLogScreenState();
}

class _ExpensesLogScreenState extends State<ExpensesLogScreen> {
  late List<Expense> _expenses;

  @override
  void initState() {
    super.initState();
    _expenses = List<Expense>.from(widget.expenses);
  }

  List<Expense> get _sorted {
    return List<Expense>.from(_expenses)
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  double get _total => _expenses.fold(0.0, (sum, e) => sum + e.amount);

  double get _oneTimeTotal => _expenses
      .where((e) => !e.isRecurring)
      .fold(0.0, (sum, e) => sum + e.amount);

  double get _recurringTotal => _expenses
      .where((e) => e.isRecurring)
      .fold(0.0, (sum, e) => sum + e.amount);

  void _delete(Expense expense, {bool notify = true}) {
    setState(() => _expenses.removeWhere((e) => e.id == expense.id));
    widget.onDeleteExpense(expense);
    if (notify && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(S.deleted(expense.reason))));
    }
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => FluxDialog(
        title: S.t('Clear all transactions'),
        content: Text(
          S.t(
            'This deletes every expense record stored on this device. It cannot be undone.',
          ),
          style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(S.t('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              S.t('Clear'),
              style: const TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final snapshot = List<Expense>.from(_expenses);
    for (final expense in snapshot) {
      await Future.sync(() => widget.onDeleteExpense(expense));
    }
    if (!mounted) return;
    setState(() => _expenses.clear());
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(S.t('All transactions cleared'))));
  }

  @override
  Widget build(BuildContext context) {
    final sorted = _sorted;

    return Scaffold(
      appBar: AppBar(
        title: Text(S.t('Transactions')),
        actions: [
          if (_expenses.isNotEmpty)
            IconButton(
              tooltip: S.t('Clear all'),
              icon: const Icon(
                Icons.delete_sweep_outlined,
                size: 20,
                color: AppColors.danger,
              ),
              onPressed: _confirmClearAll,
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: FluxBackground(
        child: SafeArea(
          top: false,
          bottom: false,
          child: FluxCanvas(
            maxWidth: 760,
            child: Column(
              children: [
                FluxReveal(index: 0, child: _buildSummaryPanel()),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        S.t('History'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.text,
                          letterSpacing: -0.1,
                        ),
                      ),
                      if (sorted.isNotEmpty)
                        Text(
                          S.t('Swipe left to delete'),
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppColors.textFaint,
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: sorted.isEmpty ? _buildEmpty() : _buildList(sorted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryPanel() {
    final count = _expenses.length;

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        gradient: AppGradients.panel,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -50,
            top: -70,
            child: Pulse(
              duration: const Duration(seconds: 5),
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.primary.withValues(alpha: 0.2),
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
                    FluxTag(
                      label: S.records(count),
                      icon: Icons.receipt_long_outlined,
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
                      value: _total,
                      style: const TextStyle(
                        fontSize: 36,
                        height: 1.02,
                        letterSpacing: -1.1,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _buildMetric(S.t('One-time'), _oneTimeTotal),
                    Container(
                      width: 1,
                      height: 26,
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      color: AppColors.border,
                    ),
                    _buildMetric(
                      S.t('Recurring'),
                      _recurringTotal,
                      color: AppColors.primarySoft,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetric(String label, double value, {Color? color}) {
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
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: color ?? AppColors.text,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      key: const ValueKey('empty'),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.receipt_long_outlined,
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
            S.t('Add one from the overview screen'),
            style: const TextStyle(fontSize: 11, color: AppColors.textFaint),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<Expense> sorted) {
    return ListView.builder(
      key: const ValueKey('list'),
      padding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + 24,
      ),
      itemCount: sorted.length,
      itemBuilder: (context, index) {
        final expense = sorted[index];
        return Dismissible(
          key: ValueKey(expense.id),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: AlignmentDirectional.centerEnd,
            padding: const EdgeInsets.only(right: 24, left: 24),
            color: AppColors.danger.withValues(alpha: 0.12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.delete_outline,
                  size: 20,
                  color: AppColors.danger,
                ),
                const SizedBox(width: 6),
                Text(
                  S.t('Delete'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.danger,
                  ),
                ),
              ],
            ),
          ),
          onDismissed: (_) => _delete(expense),
          child: _buildTile(expense),
        );
      },
    );
  }

  Widget _buildTile(Expense expense) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: AppGradients.iconTile,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.22),
              ),
            ),
            child: Icon(
              expense.isRecurring
                  ? Icons.repeat_rounded
                  : Icons.receipt_rounded,
              size: 17,
              color: AppColors.primarySoft,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  expense.reason,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${S.dateLabel(expense.date)} · '
                  '${S.timeLabel(expense.date)}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textFaint,
                  ),
                ),
                if (expense.isRecurring) ...[
                  const SizedBox(height: 2),
                  Text(
                    expense.getDetails(),
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.primaryFaint,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AnimatedMoney(
                value: expense.amount,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text,
                ),
              ),
              if (expense.isRecurring) ...[
                const SizedBox(height: 2),
                Text(
                  S.t('recurring'),
                  style: const TextStyle(
                    fontSize: 9.5,
                    color: AppColors.textFaint,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
