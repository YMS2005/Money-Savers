import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_savers/l10n/strings.dart';
import 'package:money_savers/main.dart';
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

  Future<void> seed({double salary = 1000, double spent = 0}) async {
    await LocalStore.saveProfile(username: 'Yara', salary: salary);
    if (spent > 0) {
      await LocalStore.saveExpenses([
        Expense(
          id: 'e1',
          reason: 'Groceries',
          amount: spent,
          date: DateTime.now(),
        ),
      ]);
    }
    await LocalStore.saveSavings(
      Savings(amount: 100, lastUpdated: DateTime.now()),
    );
    await LocalStore.loadPreferences();
  }

  /// `Pulse` repeats forever, so `pumpAndSettle` would time out. Pump a fixed
  /// number of frames instead.
  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  testWidgets('opens on the home screen without a login step', (tester) async {
    await seed();
    await pumpApp(tester);

    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Yara'), findsOneWidget);
    expect(find.text('AVAILABLE BALANCE'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
    // 1000 salary - 0 spent - 100 saved.
    expect(find.text('\$900.00'), findsWidgets);
  });

  testWidgets('renders amounts with the currency picked in settings', (
    tester,
  ) async {
    await seed(spent: 200);
    await LocalStore.saveCurrency(
      symbol: 'LE',
      position: CurrencyPosition.after,
    );

    await pumpApp(tester);

    // 1000 - 200 - 100, shown as `700.00 LE`.
    expect(find.text('700.00 LE'), findsWidgets);
    expect(find.text('\$700.00'), findsNothing);
  });

  testWidgets('switches the whole UI to Arabic', (tester) async {
    await seed();
    await LocalStore.saveLanguage(AppLang.ar);

    await pumpApp(tester);

    expect(find.text('نظرة عامة'), findsOneWidget);
    expect(find.text('الرصيد المتاح'), findsOneWidget);
    expect(find.text('Overview'), findsNothing);
  });

  testWidgets('asks for the PIN before showing any data', (tester) async {
    await seed();
    await LocalStore.setPin('1234');

    await pumpApp(tester);

    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(find.text('AVAILABLE BALANCE'), findsNothing);
    expect(find.text('Yara'), findsNothing);

    await tester.enterText(find.byType(TextField), '9999');
    await tester.tap(find.text('Unlock'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    expect(find.text('Wrong PIN'), findsOneWidget);
    expect(find.text('AVAILABLE BALANCE'), findsNothing);
  });

  testWidgets('unlocks home with the correct PIN', (tester) async {
    await seed();
    await LocalStore.setPin('1234');

    await pumpApp(tester);

    await tester.enterText(find.byType(TextField), '1234');
    await tester.tap(find.text('Unlock'));

    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }

    expect(find.text('AVAILABLE BALANCE'), findsOneWidget);
    expect(find.text('Yara'), findsOneWidget);
  });

  group('quick add', () {
    Future<void> openSheet(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.add_rounded));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('opens the sheet without errors', (tester) async {
      await seed();
      await pumpApp(tester);

      await openSheet(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('Add expense'), findsOneWidget);
      expect(find.text('Monthly expense'), findsOneWidget);
      expect(find.text('Manage savings'), findsOneWidget);
    });

    testWidgets('one-time expense dialog saves an expense', (tester) async {
      await seed();
      await pumpApp(tester);
      await openSheet(tester);

      await tester.tap(find.text('Add expense'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      expect(tester.takeException(), isNull);
      expect(find.text('Reason'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Coffee');
      await tester.enterText(fields.at(1), '4.50');
      await tester.tap(find.text('Add'));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      expect(tester.takeException(), isNull);
      expect(find.text('Coffee'), findsOneWidget);
    });

    testWidgets('monthly expense dialog previews the total', (tester) async {
      await seed();
      await pumpApp(tester);
      await openSheet(tester);

      await tester.tap(find.text('Monthly expense'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      expect(tester.takeException(), isNull);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Bus');
      await tester.enterText(fields.at(1), '2');
      await tester.enterText(fields.at(2), '30');
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }

      expect(tester.takeException(), isNull);
      expect(find.text('\$60.00'), findsWidgets);
    });

    testWidgets('savings dialog opens and deposits', (tester) async {
      await seed();
      await pumpApp(tester);
      await openSheet(tester);

      await tester.tap(find.text('Manage savings'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      expect(tester.takeException(), isNull);
      expect(find.text('Current savings'), findsOneWidget);
      expect(find.text('\$100.00'), findsWidgets);

      await tester.enterText(find.byType(TextFormField), '50');
      await tester.tap(find.text('Deposit'));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      expect(tester.takeException(), isNull);
      expect(find.text('\$150.00'), findsWidgets);
    });
  });
}
