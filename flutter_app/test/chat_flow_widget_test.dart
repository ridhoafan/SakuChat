import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuchat/data/database_helper.dart';
import 'package:sakuchat/data/sakuchat_repository.dart';
import 'package:sakuchat/main.dart';
import 'package:sakuchat/nlp/tfidf_classifier.dart';

void main() {
  late TfidfClassifier classifier;

  setUpAll(() {
    classifier = TfidfClassifier.fromJsonString(
      File('assets/nlp_model.json').readAsStringSync(),
    );
  });

  testWidgets('reverse chat, quick commands, self-learning, and lazy Dashboard',
      (WidgetTester tester) async {
    final dbHelper = DatabaseHelper.inMemory();
    await tester.runAsync(() => dbHelper.database);
    final repository = SakuChatRepository(dbHelper);

    Future<void> settleDb() async {
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty &&
            find.byIcon(Icons.arrow_upward_rounded).evaluate().isNotEmpty) {
          break;
        }
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    await tester.pumpWidget(
      SakuChatApp(repository: repository, classifier: classifier),
    );
    await settleDb();

    expect(find.text('Pantau Total Duit & Spend'), findsOneWidget);
    expect(find.text('Total Duit'), findsOneWidget);
    expect(find.text('Spend Bulan Ini'), findsOneWidget);

    Future<void> sendChat(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await settleDb();
    }

    // 1. Toggle collapsible quick-command strip (lightning bolt button)
    await tester.tap(find.byIcon(Icons.bolt_rounded));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Saldo'), findsOneWidget);
    expect(find.text('Budget'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump(const Duration(milliseconds: 220));

    // 2. Income & Expense entries (reverse ListView keeps latest visible immediately!)
    await sendChat('gajian 100k');
    expect(find.text('+Rp100.000'), findsOneWidget);
    expect(find.text('Rp100.000'), findsWidgets);

    await sendChat('es krim 4rb');
    expect(find.text('-Rp4.000'), findsOneWidget);
    expect(find.text('Rp96.000'), findsWidgets);

    // 3. Multi-transaction entry
    await sendChat('kopi 15rb, parkir 2rb');
    expect(find.text('-Rp15.000'), findsOneWidget);
    expect(find.text('-Rp2.000'), findsOneWidget);
    expect(find.text('Rp79.000'), findsWidgets);

    // 4. Unknown phrase triggers Perlu cek? + 1-tap quick correction -> self-learning
    await sendChat('zzqwert 10rb');
    expect(find.text('Perlu cek?'), findsOneWidget);

    final firstQuickChip = find.byType(ActionChip).first;
    await tester.ensureVisible(firstQuickChip);
    await tester.pump();
    await tester.tap(firstQuickChip);
    await settleDb();

    await sendChat('zzqwert 20rb');
    expect(find.text('Kamus Anda'), findsOneWidget);

    // 5. Open unified Dashboard (lazy loads charts & grouped history)
    await tester.tap(find.byIcon(Icons.dashboard_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (find.text('Tren 6 Bulan').evaluate().isNotEmpty) break;
    }

    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Tren 6 Bulan'), findsOneWidget);
    expect(find.text('Spend Hari Ini'), findsOneWidget);

    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Spend per Kategori'), findsOneWidget);

    await tester.runAsync(() => dbHelper.close());
  });
}
