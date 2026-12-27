import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_savers/l10n/strings.dart';
import 'package:money_savers/main.dart';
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

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> openExpenseDialog(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.add_rounded));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(find.text('Add expense'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  setUp(() async {
    await LocalStore.saveProfile(username: 'Yara', salary: 1000);
    await LocalStore.saveSavings(
      Savings(amount: 100, lastUpdated: DateTime.now()),
    );
    await LocalStore.loadPreferences();
  });

  testWidgets('adds an expense while the phone keyboard is open', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await pumpApp(tester);
    await openExpenseDialog(tester);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Coffee');
    await tester.enterText(fields.at(1), '5');

    // The software keyboard slides in while the dialog is open.
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Add'));
    // The keyboard slides out as the dialog pops.
    tester.view.viewInsets = FakeViewPadding.zero;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(tester.takeException(), isNull);
    expect(find.text('Coffee'), findsOneWidget);
    expect(await LocalStore.loadExpenses(), hasLength(1));
  });

  testWidgets('a double tap on Add adds one expense and closes once', (
    tester,
  ) async {
    await pumpApp(tester);
    await openExpenseDialog(tester);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Tea');
    await tester.enterText(fields.at(1), '2');

    final addButton = find.text('Add');
    await tester.tap(addButton);
    await tester.tap(addButton, warnIfMissed: false);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(tester.takeException(), isNull);
    expect(find.text('Overview'), findsOneWidget);
    expect(await LocalStore.loadExpenses(), hasLength(1));
  });
}
