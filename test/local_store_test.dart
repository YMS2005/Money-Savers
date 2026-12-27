import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_savers/l10n/strings.dart';
import 'package:money_savers/models/expense_model.dart';
import 'package:money_savers/models/savings_model.dart';
import 'package:money_savers/services/key_value_store.dart';
import 'package:money_savers/services/local_store.dart';
import 'package:money_savers/services/money_format.dart';

void main() {
  late MemoryStore prefs;
  late MemoryStore secure;

  setUp(() {
    prefs = MemoryStore();
    secure = MemoryStore();
    LocalStore.useStores(prefs: prefs, secure: secure);
    MoneyFormat.reset();
    S.set(AppLang.en);
  });

  tearDown(() {
    LocalStore.useStores(reset: true);
    MoneyFormat.reset();
    S.set(AppLang.en);
  });

  group('profile', () {
    test('returns sane defaults on a fresh install', () async {
      final profile = await LocalStore.loadProfile();

      expect(profile['username'], 'User');
      expect(profile['email'], '');
      expect(profile['salary'], 0.0);
      expect(profile['profilePicture'], isNull);
    });

    test('keeps the name in prefs and the salary in secure storage', () async {
      await LocalStore.saveProfile(username: 'Yara', salary: 1500);

      expect(await prefs.getString(LocalStore.usernameKey), 'Yara');
      expect(await prefs.getDouble(LocalStore.salaryKey), isNull);
      expect(await secure.getDouble(LocalStore.salaryKey), 1500);

      final profile = await LocalStore.loadProfile();
      expect(profile['username'], 'Yara');
      expect(profile['salary'], 1500.0);
    });
  });

  group('expenses and savings', () {
    test('round-trip a list of expenses', () async {
      final expenses = [
        Expense(
          id: 'a',
          reason: 'Groceries',
          amount: 42.5,
          date: DateTime(2026, 1, 2),
        ),
        Expense(
          id: 'b',
          reason: 'Bus',
          amount: 60,
          date: DateTime(2026, 1, 3),
          isRecurring: true,
          dailyAmount: 2,
          numberOfDays: 30,
        ),
      ];

      await LocalStore.saveExpenses(expenses);
      final loaded = await LocalStore.loadExpenses();

      expect(loaded, hasLength(2));
      expect(loaded.first.reason, 'Groceries');
      expect(loaded.last.isRecurring, isTrue);
      expect(loaded.last.numberOfDays, 30);
    });

    test('ignores a corrupted expenses blob instead of throwing', () async {
      await secure.setString(LocalStore.expensesKey, '{not json');

      expect(await LocalStore.loadExpenses(), isEmpty);
    });

    test('savings default to zero and round-trip', () async {
      final fresh = await LocalStore.loadSavings();
      expect(fresh.amount, 0.0);

      final saved = Savings(amount: 250, lastUpdated: DateTime(2026, 1, 4));
      await LocalStore.saveSavings(saved);

      final loaded = await LocalStore.loadSavings();
      expect(loaded.amount, 250.0);
      expect(loaded.lastUpdated, DateTime(2026, 1, 4));
    });
  });

  group('preferences', () {
    test('language changes the string table and survives a reload', () async {
      await LocalStore.saveLanguage(AppLang.ar);

      expect(S.isArabic, isTrue);
      expect(S.t('Settings'), 'الإعدادات');

      S.set(AppLang.en);

      await LocalStore.loadPreferences();
      expect(S.isArabic, isTrue);
    });

    test('currency symbol and position are restored on launch', () async {
      await LocalStore.saveCurrency(
        symbol: 'LE',
        position: CurrencyPosition.after,
      );

      MoneyFormat.reset();
      expect(MoneyFormat.format(10), '\$10.00');

      await LocalStore.loadPreferences();

      expect(MoneyFormat.format(10), '10.00 LE');
    });

    test('an empty currency symbol falls back to the default', () async {
      await LocalStore.saveCurrency(
        symbol: '   ',
        position: CurrencyPosition.before,
      );

      expect(MoneyFormat.symbol, MoneyFormat.defaultSymbol);
    });

    test('budget falls back to the salary until one is set', () async {
      await LocalStore.saveProfile(username: 'Yara', salary: 900);

      expect(await LocalStore.loadBudget(), 900);

      await LocalStore.saveBudget(600);
      expect(await LocalStore.loadStoredBudget(), 600);
      expect(await LocalStore.loadBudget(), 600);

      await LocalStore.saveBudget(0);
      expect(await LocalStore.loadStoredBudget(), 0);
      expect(await LocalStore.loadBudget(), 900);
    });
  });

  group('PIN', () {
    test('stores only a hash, never the digits', () async {
      await LocalStore.setPin('1234');

      expect(await LocalStore.hasPin(), isTrue);
      final stored = await secure.getString(LocalStore.pinKey);
      expect(stored, isNotNull);
      expect(stored, isNot(contains('1234')));
    });

    test('verifies the right PIN and rejects the wrong one', () async {
      await LocalStore.setPin('4821');

      expect(await LocalStore.verifyPin('4821'), isTrue);
      expect(await LocalStore.verifyPin('4822'), isFalse);
    });

    test('with no PIN configured, verification is permissive', () async {
      expect(await LocalStore.hasPin(), isFalse);
      expect(await LocalStore.verifyPin('anything'), isTrue);
    });

    test('removing the PIN unlocks the app', () async {
      await LocalStore.setPin('1234');
      await LocalStore.removePin();

      expect(await LocalStore.hasPin(), isFalse);
    });
  });

  group('backup', () {
    test('restores everything that was exported', () async {
      await LocalStore.saveProfile(username: 'Yara', salary: 1500);
      await LocalStore.saveProfileImage(Uint8List.fromList([1, 2, 3, 4]));
      await LocalStore.saveExpenses([
        Expense(
          id: 'a',
          reason: 'Groceries',
          amount: 42.5,
          date: DateTime(2026, 1, 2),
        ),
      ]);
      await LocalStore.saveSavings(
        Savings(amount: 300, lastUpdated: DateTime(2026, 1, 5)),
      );
      await LocalStore.saveCurrency(
        symbol: '£',
        position: CurrencyPosition.after,
      );
      await LocalStore.saveLanguage(AppLang.ar);
      await LocalStore.saveBudget(800);

      final backup = await LocalStore.buildBackup();

      // A fresh device, plus a PIN that must not travel with the file.
      await LocalStore.clearAll();
      await LocalStore.saveProfile(username: 'Other', salary: 1);
      await LocalStore.setPin('9999');
      LocalStore.useStores(secure: MemoryStore());

      expect(await LocalStore.importBackup(backup), isTrue);

      final profile = await LocalStore.loadProfile();
      expect(profile['username'], 'Yara');
      expect(profile['salary'], 1500.0);
      expect(LocalStore.decodeImage(profile['profilePicture']), isNotNull);

      final expenses = await LocalStore.loadExpenses();
      expect(expenses, hasLength(1));
      expect(expenses.first.amount, 42.5);

      expect((await LocalStore.loadSavings()).amount, 300);
      expect(await LocalStore.loadStoredBudget(), 800);
      expect(MoneyFormat.format(1), '1.00 £');
      expect(S.isArabic, isTrue);
      expect(await LocalStore.hasPin(), isFalse);
    });

    test('the exported file never contains the PIN hash', () async {
      await LocalStore.setPin('1234');

      final backup = await LocalStore.buildBackup();
      final json = jsonEncode(backup);

      expect(json, isNot(contains('pin')));
      expect(json, isNot(contains(LocalStore.pinKey)));
    });

    test('rejects files that are not ours', () async {
      expect(await LocalStore.importBackup({'hello': 'world'}), isFalse);
      expect(
        await LocalStore.importBackup({
          'app': LocalStore.backupAppId,
          'version': LocalStore.backupVersion + 1,
        }),
        isFalse,
      );
    });

    test('accepts an older backup version', () async {
      final backup = await LocalStore.buildBackup();
      backup['version'] = LocalStore.backupVersion;

      expect(await LocalStore.importBackup(backup), isTrue);
    });
  });

  group('migration', () {
    test('moves legacy plain-prefs data into secure storage once', () async {
      final legacyExpenses = jsonEncode([
        Expense(
          id: 'old',
          reason: 'Legacy',
          amount: 12,
          date: DateTime(2025, 12, 1),
        ).toJson(),
      ]);
      await prefs.setDouble(LocalStore.salaryKey, 700);
      await prefs.setString(LocalStore.expensesKey, legacyExpenses);
      await prefs.setString(
        LocalStore.savingsKey,
        jsonEncode(
          Savings(amount: 90, lastUpdated: DateTime(2025, 12, 2)).toJson(),
        ),
      );

      await LocalStore.migrateLegacyData();

      expect(await secure.getDouble(LocalStore.salaryKey), 700);
      expect(await secure.getString(LocalStore.expensesKey), legacyExpenses);
      expect(await prefs.getDouble(LocalStore.salaryKey), isNull);
      expect(await prefs.getString(LocalStore.expensesKey), isNull);
      expect(await prefs.getString(LocalStore.savingsKey), isNull);

      // Running again must not overwrite newer secure data.
      await secure.setDouble(LocalStore.salaryKey, 950);
      await prefs.setDouble(LocalStore.salaryKey, 123);
      await LocalStore.migrateLegacyData();

      expect(await secure.getDouble(LocalStore.salaryKey), 950);
    });

    test('does nothing on a clean install', () async {
      await LocalStore.migrateLegacyData();

      expect(await secure.getDouble(LocalStore.salaryKey), isNull);
    });
  });

  group('clearAll', () {
    test('removes financial data but keeps the PIN and language', () async {
      await LocalStore.saveProfile(username: 'Yara', salary: 1500);
      await LocalStore.saveExpenses([
        Expense(
          id: 'a',
          reason: 'Book',
          amount: 20,
          date: DateTime(2026, 1, 1),
        ),
      ]);
      await LocalStore.saveSavings(
        Savings(amount: 100, lastUpdated: DateTime(2026, 1, 1)),
      );
      await LocalStore.saveBudget(400);
      await LocalStore.setPin('1234');
      await LocalStore.saveLanguage(AppLang.ar);

      await LocalStore.clearAll();

      final profile = await LocalStore.loadProfile();
      expect(profile['username'], 'User');
      expect(profile['salary'], 0.0);
      expect(await LocalStore.loadExpenses(), isEmpty);
      expect((await LocalStore.loadSavings()).amount, 0.0);
      expect(await LocalStore.loadStoredBudget(), 0);
      expect(await LocalStore.hasPin(), isTrue);
      expect(S.isArabic, isTrue);
    });
  });
}
