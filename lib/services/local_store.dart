import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../l10n/strings.dart';
import '../models/expense_model.dart';
import '../models/savings_model.dart';
import 'key_value_store.dart';
import 'money_format.dart';

/// Single entry point for everything the app persists.
///
/// The app is fully offline: there is no API or backend.
/// * Money data (salary, expenses, savings, budget) and the PIN live in
///   encrypted storage.
/// * Profile text, the photo, and UI preferences live in plain preferences.
class LocalStore {
  /// Swappable for tests; production uses the real platform stores.
  static KeyValueStore prefsStore = PrefsStore();
  static KeyValueStore secureStore = SecureStore();

  @visibleForTesting
  static void useStores({
    KeyValueStore? prefs,
    KeyValueStore? secure,
    bool reset = false,
  }) {
    if (reset) {
      prefsStore = PrefsStore();
      secureStore = SecureStore();
      return;
    }
    if (prefs != null) prefsStore = prefs;
    if (secure != null) secureStore = secure;
  }

  // --- keys ---------------------------------------------------------------
  static const String usernameKey = 'username';
  static const String emailKey = 'email';
  static const String salaryKey = 'salary';
  static const String profileImageKey = 'profileImage';
  static const String expensesKey = 'expenses';
  static const String savingsKey = 'savings';
  static const String budgetKey = 'monthlyBudget';
  static const String pinKey = 'pinHash';
  static const String languageKey = 'language';
  static const String currencySymbolKey = 'currencySymbol';
  static const String currencyPositionKey = 'currencyPosition';

  static const String backupAppId = 'money_savers';
  static const int backupVersion = 1;

  // --- profile ------------------------------------------------------------
  static Future<Map<String, dynamic>> loadProfile() async {
    return {
      'username': await prefsStore.getString(usernameKey) ?? 'User',
      'email': await prefsStore.getString(emailKey) ?? '',
      'salary': await secureStore.getDouble(salaryKey) ?? 0.0,
      'profilePicture': await prefsStore.getString(profileImageKey),
    };
  }

  static Future<void> saveProfile({
    required String username,
    required double salary,
  }) async {
    await prefsStore.setString(usernameKey, username);
    await secureStore.setDouble(salaryKey, salary);
  }

  static Future<void> saveProfileImage(Uint8List bytes) async {
    await prefsStore.setString(profileImageKey, base64Encode(bytes));
  }

  static Uint8List? decodeImage(String? encoded) {
    if (encoded == null || encoded.isEmpty) return null;
    try {
      return base64Decode(encoded);
    } catch (_) {
      return null;
    }
  }

  // --- expenses -----------------------------------------------------------
  static Future<List<Expense>> loadExpenses() async {
    final raw = await secureStore.getString(expensesKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((e) => Expense.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveExpenses(List<Expense> expenses) async {
    await secureStore.setString(
      expensesKey,
      jsonEncode(expenses.map((e) => e.toJson()).toList()),
    );
  }

  // --- savings ------------------------------------------------------------
  static Future<Savings> loadSavings() async {
    final raw = await secureStore.getString(savingsKey);
    if (raw == null || raw.isEmpty) {
      return Savings(amount: 0, lastUpdated: DateTime.now());
    }
    try {
      return Savings.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return Savings(amount: 0, lastUpdated: DateTime.now());
    }
  }

  static Future<void> saveSavings(Savings savings) async {
    await secureStore.setString(savingsKey, jsonEncode(savings.toJson()));
  }

  // --- preferences --------------------------------------------------------
  /// Loads language + currency into [S] and [MoneyFormat].
  static Future<void> loadPreferences() async {
    final language = S.fromCode(await prefsStore.getString(languageKey));
    final symbol =
        await prefsStore.getString(currencySymbolKey) ??
        MoneyFormat.defaultSymbol;
    final position = MoneyFormat.positionFromName(
      await prefsStore.getString(currencyPositionKey),
    );

    MoneyFormat.configure(symbol: symbol, position: position);
    S.set(language);
  }

  static Future<void> saveLanguage(AppLang language) async {
    await prefsStore.setString(languageKey, S.code(language));
    S.set(language);
  }

  static Future<void> saveCurrency({
    required String symbol,
    required CurrencyPosition position,
  }) async {
    final cleaned = symbol.trim().isEmpty
        ? MoneyFormat.defaultSymbol
        : symbol.trim();
    await prefsStore.setString(currencySymbolKey, cleaned);
    await prefsStore.setString(
      currencyPositionKey,
      MoneyFormat.positionName(position),
    );
    MoneyFormat.configure(symbol: cleaned, position: position);
  }

  /// Monthly spending cap. Zero means "use the salary".
  static Future<double> loadStoredBudget() async =>
      await secureStore.getDouble(budgetKey) ?? 0.0;

  static Future<double> loadBudget() async {
    final stored = await loadStoredBudget();
    if (stored > 0) return stored;
    return await secureStore.getDouble(salaryKey) ?? 0.0;
  }

  static Future<void> saveBudget(double budget) async {
    if (budget <= 0) {
      await secureStore.remove(budgetKey);
    } else {
      await secureStore.setDouble(budgetKey, budget);
    }
  }

  // --- PIN ----------------------------------------------------------------
  static String _hashPin(String pin) =>
      sha256.convert(utf8.encode('money_savers::v1::$pin')).toString();

  static Future<bool> hasPin() async =>
      (await secureStore.getString(pinKey))?.isNotEmpty ?? false;

  static Future<void> setPin(String pin) async {
    await secureStore.setString(pinKey, _hashPin(pin));
  }

  static Future<bool> verifyPin(String pin) async {
    final stored = await secureStore.getString(pinKey);
    if (stored == null || stored.isEmpty) return true;
    return stored == _hashPin(pin);
  }

  static Future<void> removePin() async {
    await secureStore.remove(pinKey);
  }

  // --- backup -------------------------------------------------------------
  /// Everything needed to restore the app on another device.
  ///
  /// The PIN is deliberately left out: a backup file should not carry a way to
  /// unlock the app.
  static Future<Map<String, dynamic>> buildBackup() async {
    final profile = await loadProfile();
    final expenses = await loadExpenses();
    final savings = await loadSavings();
    final budget = await secureStore.getDouble(budgetKey) ?? 0.0;

    return {
      'app': backupAppId,
      'version': backupVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': profile,
      'expenses': expenses.map((e) => e.toJson()).toList(),
      'savings': savings.toJson(),
      'settings': {
        'currencySymbol': MoneyFormat.symbol,
        'currencyPosition': MoneyFormat.positionName(MoneyFormat.position),
        'language': S.code(S.lang),
        'monthlyBudget': budget,
      },
    };
  }

  /// Restores a backup produced by [buildBackup].
  ///
  /// Returns false when the file is not one of ours, so the caller can show a
  /// clear error instead of silently wiping data.
  static Future<bool> importBackup(Map<String, dynamic> data) async {
    if (data['app'] != backupAppId) return false;
    final version = data['version'];
    if (version is! int || version > backupVersion) return false;

    final profile = data['profile'];
    if (profile is Map) {
      final map = Map<String, dynamic>.from(profile);
      final username = map['username']?.toString();
      if (username != null && username.isNotEmpty) {
        await prefsStore.setString(usernameKey, username);
      }
      final email = map['email']?.toString();
      if (email != null) await prefsStore.setString(emailKey, email);
      final salary = map['salary'];
      if (salary is num) {
        await secureStore.setDouble(salaryKey, salary.toDouble());
      }
      final photo = map['profilePicture']?.toString();
      if (photo != null && photo.isNotEmpty) {
        await prefsStore.setString(profileImageKey, photo);
      }
    }

    final expenses = data['expenses'];
    if (expenses is List) {
      await saveExpenses(
        expenses
            .whereType<Map>()
            .map((e) => Expense.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
    }

    final savings = data['savings'];
    if (savings is Map) {
      await saveSavings(Savings.fromJson(Map<String, dynamic>.from(savings)));
    }

    final settings = data['settings'];
    if (settings is Map) {
      final map = Map<String, dynamic>.from(settings);
      final symbol = map['currencySymbol']?.toString();
      if (symbol != null && symbol.trim().isNotEmpty) {
        await saveCurrency(
          symbol: symbol,
          position: MoneyFormat.positionFromName(
            map['currencyPosition']?.toString(),
          ),
        );
      }
      final language = map['language']?.toString();
      if (language != null) {
        await saveLanguage(S.fromCode(language));
      }
      final budget = map['monthlyBudget'];
      if (budget is num) await saveBudget(budget.toDouble());
    }

    return true;
  }

  // --- migration ----------------------------------------------------------
  /// Moves data saved by older builds out of plain preferences and into
  /// encrypted storage. No-op once migrated.
  static Future<void> migrateLegacyData() async {
    final alreadyMigrated = await secureStore.getDouble(salaryKey) != null;
    if (alreadyMigrated) return;

    final legacySalary = await prefsStore.getDouble(salaryKey);
    final legacyExpenses = await prefsStore.getString(expensesKey);
    final legacySavings = await prefsStore.getString(savingsKey);

    if (legacySalary == null &&
        legacyExpenses == null &&
        legacySavings == null) {
      return;
    }

    if (legacySalary != null) {
      await secureStore.setDouble(salaryKey, legacySalary);
    }
    if (legacyExpenses != null) {
      await secureStore.setString(expensesKey, legacyExpenses);
    }
    if (legacySavings != null) {
      await secureStore.setString(savingsKey, legacySavings);
    }

    await prefsStore.remove(salaryKey);
    await prefsStore.remove(expensesKey);
    await prefsStore.remove(savingsKey);
  }

  /// Wipes the user's financial data. The PIN and language are kept: they are
  /// security/appearance settings, not data.
  static Future<void> clearAll() async {
    await prefsStore.remove(usernameKey);
    await prefsStore.remove(emailKey);
    await prefsStore.remove(profileImageKey);

    await secureStore.remove(salaryKey);
    await secureStore.remove(expensesKey);
    await secureStore.remove(savingsKey);
    await secureStore.remove(budgetKey);
  }
}
