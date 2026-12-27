// lib/screens/home_screen.dart
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../models/expense_model.dart';
import '../models/savings_model.dart';
import '../services/local_store.dart';
import '../services/money_format.dart';
import '../theme.dart';
import '../widgets/flux.dart';
import 'expenses_log_screen.dart';
import 'settings_screen.dart';
import 'statistics_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _userData;
  Uint8List? _profileImageBytes;
  bool _isLoading = true;
  bool _sheetOpen = false;
  List<Expense> _expenses = [];
  double _totalExpenses = 0.0;
  double _budget = 0.0;
  Savings _savings = Savings(lastUpdated: DateTime.now());

  @override
  void initState() {
    super.initState();
    _reloadAll();
  }

  // ---------------------------------------------------------------- storage

  Future<void> _reloadAll() async {
    if (mounted && _userData == null) {
      setState(() => _isLoading = true);
    }

    final profile = await LocalStore.loadProfile();
    final expenses = await LocalStore.loadExpenses();
    final savings = await LocalStore.loadSavings();
    final budget = await LocalStore.loadBudget();

    if (!mounted) return;

    setState(() {
      _userData = profile;
      _profileImageBytes = LocalStore.decodeImage(
        profile['profilePicture'] as String?,
      );
      _expenses = expenses;
      _totalExpenses = expenses.fold(0.0, (sum, e) => sum + e.amount);
      _savings = savings;
      _budget = budget;
      _isLoading = false;
    });
  }

  Future<void> _saveExpenses() async {
    await LocalStore.saveExpenses(_expenses);
    if (!mounted) return;
    setState(() {
      _totalExpenses = _expenses.fold(0.0, (sum, e) => sum + e.amount);
    });
  }

  Future<void> _saveSavings() async {
    _savings.lastUpdated = DateTime.now();
    await LocalStore.saveSavings(_savings);
  }

  // --------------------------------------------------------------- expenses

  Future<void> _addExpense({
    required String reason,
    required double totalAmount,
    bool isRecurring = false,
    double? dailyAmount,
    int? numberOfDays,
  }) async {
    final newExpense = Expense(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      reason: reason,
      amount: totalAmount,
      date: DateTime.now(),
      isRecurring: isRecurring,
      dailyAmount: dailyAmount,
      numberOfDays: numberOfDays,
    );
    setState(() => _expenses.add(newExpense));
    await _saveExpenses();
  }

  Future<void> _deleteExpense(Expense expense) async {
    setState(() => _expenses.removeWhere((e) => e.id == expense.id));
    await _saveExpenses();
  }

  // ------------------------------------------------------------------ money

  bool _canAfford(double amount) => amount <= _availableSalary;

  double get _salary =>
      double.tryParse(_userData?['salary']?.toString() ?? '0') ?? 0;

  double get _availableSalary => _salary - _totalExpenses - _savings.amount;

  /// Expenses dated in the current calendar month.
  double get _monthSpent {
    final now = DateTime.now();
    return _expenses
        .where((e) => e.date.year == now.year && e.date.month == now.month)
        .fold(0.0, (sum, e) => sum + e.amount);
  }

  /// Monthly cap: the explicit budget if set, otherwise the salary.
  double get _budgetLimit => _budget > 0 ? _budget : _salary;

  double get _budgetUsed {
    if (_budgetLimit <= 0) return 0;
    return (_monthSpent / _budgetLimit).clamp(0.0, 1.0).toDouble();
  }

  double get _budgetLeft =>
      (_budgetLimit - _monthSpent).clamp(0.0, double.infinity).toDouble();

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.circle, size: 8, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------- navigation

  void _openStatistics() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StatisticsScreen(expenses: _expenses)),
    );
  }

  void _openTransactions() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ExpensesLogScreen(
          expenses: _expenses,
          onDeleteExpense: _deleteExpense,
        ),
      ),
    );
  }

  void _openSettings() {
    final data = _userData;
    if (data == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            SettingsScreen(userData: data, onProfileUpdated: _reloadAll),
      ),
    );
  }

  // --------------------------------------------------------------- actions

  Future<void> _showActions() async {
    if (_sheetOpen) return;
    setState(() => _sheetOpen = true);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.62),
      builder: (sheetContext) => _buildActionSheet(sheetContext),
    );

    if (mounted) setState(() => _sheetOpen = false);
  }

  Widget _buildActionSheet(BuildContext sheetContext) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: const Border(top: BorderSide(color: AppColors.borderStrong)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.18),
            blurRadius: 40,
            spreadRadius: -10,
            offset: const Offset(0, -12),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    S.t('QUICK ADD'),
                    style: TextStyle(
                      fontSize: 9.5,
                      letterSpacing: S.tracking(1.2),
                      fontWeight: FontWeight.w600,
                      color: AppColors.textFaint,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              _actionTile(
                sheetContext,
                index: 0,
                icon: Icons.add_rounded,
                label: S.t('Add expense'),
                hint: S.t('One-time purchase'),
                action: _showAddNormalExpenseDialog,
              ),
              _actionTile(
                sheetContext,
                index: 1,
                icon: Icons.repeat_rounded,
                label: S.t('Monthly expense'),
                hint: S.t('Daily amount × days'),
                action: _showAddMonthlyExpenseDialog,
              ),
              _actionTile(
                sheetContext,
                index: 2,
                icon: Icons.savings_outlined,
                label: S.t('Manage savings'),
                hint: S.t('Deposit or withdraw'),
                action: _showSavingsManagementDialog,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionTile(
    BuildContext sheetContext, {
    required int index,
    required IconData icon,
    required String label,
    required String hint,
    required VoidCallback action,
  }) {
    void run() {
      Navigator.pop(sheetContext);
      action();
    }

    return FluxReveal(
      index: index,
      offset: 10,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Semantics(
          button: true,
          label: '$label. $hint',
          onTap: run,
          child: ExcludeSemantics(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: run,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: AppGradients.iconTile,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Icon(
                          icon,
                          size: 19,
                          color: AppColors.primarySoft,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.text,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              hint,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textFaint,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppColors.textFaint,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------------- dialogs

  /// Closes a dialog safely.
  ///
  /// The keyboard is dismissed first so the text-input connection is torn down
  /// while the dialog is still mounted, and a tap that arrives after the dialog
  /// already started closing is ignored instead of popping the screen below it.
  void _closeDialog(BuildContext dialogContext) {
    if (!dialogContext.mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(dialogContext).pop();
  }

  /// A dialog field that carries its own state.
  ///
  /// Dialogs own no [TextEditingController]s: `showDialog` completes as soon as
  /// the route starts popping, so disposing a controller there would leave the
  /// still-animating fields pointing at a disposed notifier.
  Widget _field(
    String label,
    IconData icon, {
    bool isNumber = false,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      keyboardType: isNumber
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      onChanged: onChanged,
      style: const TextStyle(color: AppColors.text, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 18),
      ),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return S.t('Required');
        if (isNumber) {
          final n = MoneyFormat.parse(v);
          if (n == null) return S.t('Invalid number');
          if (n <= 0) return S.t('Must be greater than 0');
        }
        return null;
      },
    );
  }

  Future<void> _showAddNormalExpenseDialog() async {
    var reasonText = '';
    var amountText = '';
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (dialogContext) => FluxDialog(
        title: S.t('Add expense'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(
                S.t('Reason'),
                Icons.edit_outlined,
                onChanged: (value) => reasonText = value,
              ),
              const SizedBox(height: 12),
              _field(
                S.t('Amount'),
                Icons.payments_outlined,
                isNumber: true,
                onChanged: (value) => amountText = value,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => _closeDialog(dialogContext),
            child: Text(S.t('Cancel')),
          ),
          NeonButton(
            label: S.t('Add'),
            compact: true,
            onPressed: () {
              if (formKey.currentState?.validate() != true) return;
              final amount = MoneyFormat.parse(amountText)!;
              if (!_canAfford(amount)) {
                _showSnackBar(
                  S.t('Amount exceeds available balance'),
                  AppColors.danger,
                );
                return;
              }
              _addExpense(reason: reasonText.trim(), totalAmount: amount);
              _closeDialog(dialogContext);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showAddMonthlyExpenseDialog() async {
    var reasonText = '';
    var dailyText = '';
    var daysText = '';
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final daily = MoneyFormat.parse(dailyText) ?? 0;
          final days = int.tryParse(daysText) ?? 0;
          final total = daily * days;

          return FluxDialog(
            title: S.t('Monthly expense'),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _field(
                    S.t('Reason'),
                    Icons.edit_outlined,
                    onChanged: (value) => reasonText = value,
                  ),
                  const SizedBox(height: 12),
                  _field(
                    S.t('Daily amount'),
                    Icons.calendar_today_outlined,
                    isNumber: true,
                    onChanged: (value) {
                      dailyText = value;
                      setDialogState(() {});
                    },
                  ),
                  const SizedBox(height: 12),
                  _field(
                    S.t('Number of days'),
                    Icons.timelapse_outlined,
                    isNumber: true,
                    onChanged: (value) {
                      daysText = value;
                      setDialogState(() {});
                    },
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Text(
                          S.t('Total'),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: AnimatedMoney(
                                value: total,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryFaint,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => _closeDialog(dialogContext),
                child: Text(S.t('Cancel')),
              ),
              NeonButton(
                label: S.t('Add'),
                compact: true,
                onPressed: () {
                  if (formKey.currentState?.validate() != true) return;
                  final dailyAmount = MoneyFormat.parse(dailyText)!;
                  final numberOfDays = int.parse(daysText.trim());
                  final totalAmount = dailyAmount * numberOfDays;
                  if (!_canAfford(totalAmount)) {
                    _showSnackBar(
                      S.t('Total exceeds available balance'),
                      AppColors.danger,
                    );
                    return;
                  }
                  _addExpense(
                    reason: reasonText.trim(),
                    totalAmount: totalAmount,
                    isRecurring: true,
                    dailyAmount: dailyAmount,
                    numberOfDays: numberOfDays,
                  );
                  _closeDialog(dialogContext);
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showSavingsManagementDialog() async {
    var amountText = '';
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return FluxDialog(
            title: S.t('Savings'),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      gradient: AppGradients.panel,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Text(
                          S.t('Current savings'),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: AnimatedMoney(
                                value: _savings.amount,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primarySoft,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _field(
                    S.t('Amount'),
                    Icons.payments_outlined,
                    isNumber: true,
                    onChanged: (value) => amountText = value,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: NeonButton(
                          label: S.t('Deposit'),
                          compact: true,
                          onPressed: () {
                            if (formKey.currentState?.validate() != true) {
                              return;
                            }
                            final amount = MoneyFormat.parse(amountText)!;
                            if (amount > _availableSalary) {
                              _showSnackBar(
                                S.onlyAvailable(
                                  MoneyFormat.format(_availableSalary),
                                ),
                                AppColors.danger,
                              );
                              return;
                            }
                            setState(() => _savings.amount += amount);
                            _saveSavings();
                            _closeDialog(dialogContext);
                            _showSnackBar(
                              S.deposited(MoneyFormat.format(amount)),
                              AppColors.primarySoft,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(42),
                          ),
                          onPressed: () {
                            if (formKey.currentState?.validate() != true) {
                              return;
                            }
                            final amount = MoneyFormat.parse(amountText)!;
                            if (amount > _savings.amount) {
                              _showSnackBar(
                                S.t('Insufficient savings'),
                                AppColors.danger,
                              );
                              return;
                            }
                            setState(() => _savings.amount -= amount);
                            _saveSavings();
                            _closeDialog(dialogContext);
                            _showSnackBar(
                              S.withdrew(MoneyFormat.format(amount)),
                              AppColors.primarySoft,
                            );
                          },
                          child: Text(S.t('Withdraw')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => _closeDialog(dialogContext),
                child: Text(S.t('Close')),
              ),
            ],
          );
        },
      ),
    );
  }

  // ------------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(S.t('Overview')),
        actions: [
          IconButton(
            icon: const Icon(Icons.insights_outlined),
            tooltip: S.t('Insights'),
            onPressed: _openStatistics,
          ),
          IconButton(
            icon: const Icon(Icons.receipt_long_outlined),
            tooltip: S.t('Transactions'),
            onPressed: _openTransactions,
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: S.t('Settings'),
            onPressed: _userData == null ? null : _openSettings,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: FluxBackground(
        child: SafeArea(
          top: false,
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _reloadAll,
            color: AppColors.primary,
            backgroundColor: AppColors.surfaceElevated,
            child: _buildBody(),
          ),
        ),
      ),
      floatingActionButton: FluxFab(open: _sheetOpen, onPressed: _showActions),
    );
  }

  Widget _buildBody() {
    Widget child;
    if (_isLoading) {
      child = const Center(
        key: ValueKey('loading'),
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    } else if (_userData == null) {
      child = ListView(
        key: const ValueKey('empty-profile'),
        children: [
          const SizedBox(height: 140),
          const Icon(
            Icons.person_outline,
            size: 40,
            color: AppColors.textFaint,
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              S.t('No profile data'),
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ),
        ],
      );
    } else {
      child = KeyedSubtree(
        key: const ValueKey('content'),
        child: _buildContent(),
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: child,
    );
  }

  Widget _buildContent() {
    final username = _userData!['username']?.toString() ?? 'User';

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;

        return FluxCanvas(
          maxWidth: 920,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              0,
              2,
              0,
              MediaQuery.paddingOf(context).bottom + 104,
            ),
            children: [
              FluxReveal(
                index: 0,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    wide ? 24 : 20,
                    10,
                    wide ? 24 : 20,
                    18,
                  ),
                  child: _buildHeader(username),
                ),
              ),
              if (wide)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 6,
                        child: Column(
                          children: [
                            FluxReveal(
                              index: 1,
                              child: _buildBalancePanel(rounded: true),
                            ),
                            if (_showBudgetAlert) ...[
                              const SizedBox(height: 12),
                              FluxReveal(index: 2, child: _buildBudgetAlert()),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FluxReveal(
                              index: 2,
                              child: _buildSectionHeader(
                                S.t('Recent'),
                                trailing: _buildViewAll(),
                              ),
                            ),
                            const SizedBox(height: 8),
                            ..._buildRecentList(horizontalPadding: 0),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                FluxReveal(index: 1, child: _buildBalancePanel()),
                if (_showBudgetAlert) ...[
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: FluxReveal(index: 2, child: _buildBudgetAlert()),
                  ),
                ],
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: FluxReveal(
                    index: 2,
                    child: _buildSectionHeader(
                      S.t('Recent'),
                      trailing: _buildViewAll(),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                ..._buildRecentList(),
              ],
            ],
          ),
        );
      },
    );
  }

  bool get _showBudgetAlert => _budgetUsed >= 0.8 && _budgetLimit > 0;

  Widget _buildBudgetAlert() {
    final percent = (_budgetUsed * 100).round();
    final overBudget = _budgetUsed >= 1;

    if (overBudget) {
      return FluxBanner(
        title: S.t("This month's budget is fully used"),
        message:
            '${S.t('SPENT')} ${MoneyFormat.format(_monthSpent)} / '
            '${MoneyFormat.format(_budgetLimit)}',
        icon: Icons.warning_amber_rounded,
        color: AppColors.danger,
      );
    }

    return FluxBanner(
      title: S.t('You are close to your monthly budget'),
      message:
          '${S.budgetPercent(percent)} · '
          '${S.t('Left this month')}: ${MoneyFormat.format(_budgetLeft)}',
      icon: Icons.bolt_rounded,
      color: AppColors.primarySoft,
    );
  }

  Widget _buildViewAll() {
    if (_expenses.isEmpty) return const SizedBox.shrink();
    return TextButton(
      onPressed: _openTransactions,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
      child: Text(S.t('View all')),
    );
  }

  Widget _buildHeader(String username) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppGradients.neon,
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.35),
                blurRadius: 16,
                spreadRadius: -2,
              ),
            ],
          ),
          child: CircleAvatar(
            radius: 19,
            backgroundColor: AppColors.surface,
            backgroundImage: _profileImageBytes != null
                ? MemoryImage(_profileImageBytes!)
                : null,
            child: _profileImageBytes == null
                ? const Icon(
                    Icons.person_outline,
                    size: 18,
                    color: AppColors.primarySoft,
                  )
                : null,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                username,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${S.entries(_expenses.length)} · ${S.t('stored on device')}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textFaint,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Pulse(
          child: FluxTag(
            label: S.t('LOCAL'),
            icon: Icons.bolt_rounded,
            color: AppColors.primarySoft,
          ),
        ),
      ],
    );
  }

  Widget _buildBalancePanel({bool rounded = false}) {
    final radius = BorderRadius.circular(rounded ? 20 : 0);

    return Container(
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
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      S.t('AVAILABLE BALANCE'),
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
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primarySoft,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.8),
                              blurRadius: 8,
                            ),
                          ],
                        ),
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
                      value: _availableSalary,
                      style: const TextStyle(
                        fontSize: 42,
                        height: 1.02,
                        letterSpacing: -1.4,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Text(
                      S.t('BUDGET USED'),
                      style: TextStyle(
                        fontSize: 9,
                        letterSpacing: S.tracking(0.8),
                        fontWeight: FontWeight.w600,
                        color: AppColors.textFaint,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${(_budgetUsed * 100).round()}%',
                      style: const TextStyle(
                        fontSize: 10,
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
                    tween: Tween(begin: 0, end: _budgetUsed),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => LinearProgressIndicator(
                      value: value,
                      minHeight: 4,
                      backgroundColor: AppColors.border,
                      color: _budgetUsed >= 1
                          ? AppColors.danger
                          : AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    _buildMetric(S.t('SALARY'), _salary),
                    _buildMetricDivider(),
                    _buildMetric(
                      S.t('SPENT'),
                      _totalExpenses,
                      color: AppColors.primaryFaint,
                    ),
                    _buildMetricDivider(),
                    _buildMetric(
                      S.t('SAVED'),
                      _savings.amount,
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
            label,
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

  Widget _buildMetricDivider() {
    return Container(
      width: 1,
      height: 26,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: AppColors.border,
    );
  }

  Widget _buildSectionHeader(String title, {Widget? trailing}) {
    return Row(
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
        ?trailing,
      ],
    );
  }

  List<Widget> _buildRecentList({double horizontalPadding = 20}) {
    final recent = _expenses.reversed.take(4).toList();
    if (recent.isEmpty) {
      return [_buildEmptyRow()];
    }

    return [
      for (var i = 0; i < recent.length; i++)
        FluxReveal(
          index: 3 + i,
          child: _buildExpenseTile(
            recent[i],
            isLast: i == recent.length - 1,
            horizontalPadding: horizontalPadding,
          ),
        ),
    ];
  }

  Widget _buildEmptyRow() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.border),
          bottom: BorderSide(color: AppColors.border),
        ),
      ),
      child: Center(
        child: Text(
          S.t('No expenses yet'),
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
      ),
    );
  }

  Widget _buildExpenseTile(
    Expense expense, {
    bool isLast = false,
    double horizontalPadding = 20,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(bottom: BorderSide(color: AppColors.border)),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: 12,
      ),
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
