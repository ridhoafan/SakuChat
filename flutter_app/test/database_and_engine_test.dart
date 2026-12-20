import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakuchat/core/constants.dart';
import 'package:sakuchat/data/backup_service.dart';
import 'package:sakuchat/data/database_helper.dart';
import 'package:sakuchat/data/sakuchat_repository.dart';
import 'package:sakuchat/domain/models.dart';
import 'package:sakuchat/nlp/sakuchat_engine.dart';
import 'package:sakuchat/nlp/tfidf_classifier.dart';
import 'package:sakuchat/providers/chat_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late DatabaseHelper dbHelper;
  late SakuChatRepository repository;
  late TfidfClassifier classifier;
  late SakuChatEngine engine;

  setUpAll(() {
    classifier = TfidfClassifier.fromJsonString(
      File('assets/nlp_model.json').readAsStringSync(),
    );
  });

  setUp(() {
    dbHelper = DatabaseHelper.inMemory();
    repository = SakuChatRepository(dbHelper);
    engine = SakuChatEngine(classifier: classifier, repository: repository);
  });

  tearDown(() async {
    await dbHelper.close();
  });

  test('tracks Total Duit and Total Spend accurately across income and expense', () async {
    final now = DateTime(2026, 12, 17, 9, 0);

    final r1 = await engine.processInput('gajian 500k', now: now);
    expect(r1.transactions.first.type, TransactionTypes.income);
    await repository.insertTransaction(r1.transactions.first);

    final r2 = await engine.processInput('es krim 4rb', now: now);
    expect(r2.transactions.first.type, TransactionTypes.expense);
    expect(r2.transactions.first.category, AppCategories.food);
    await repository.insertTransaction(r2.transactions.first);

    final r3 = await engine.processInput('kopi 10k lewat bca', now: now);
    expect(r3.transactions.first.type, TransactionTypes.expense);
    expect(r3.transactions.first.amount, 10000);
    await repository.insertTransaction(r3.transactions.first);

    // Total Duit = 500.000 - 4.000 - 10.000 = 486.000
    final summary = await repository.getBalanceSummary();
    expect(summary.totalIncome, 500000);
    expect(summary.totalExpense, 14000);
    expect(summary.availableBalance, 486000);

    expect(await repository.getTodayExpenseTotal(now), 14000);
  });

  test('maps legacy ML Tabungan prediction safely to Pengeluaran', () async {
    final now = DateTime(2026, 12, 17, 9, 0);
    final res = await engine.processInput('nabung beli laptop 250rb', now: now);
    expect(res.transactions.first.type, TransactionTypes.expense);
    expect(res.transactions.first.needsReview, isTrue);
  });

  test('self-learning user_dictionary overrides ML model immediately', () async {
    final now = DateTime(2026, 12, 17, 12, 0);
    final firstReply = await engine.processInput('bayar zzzklub 35rb', now: now);
    expect(firstReply.transactions.first.needsReview, isTrue);

    await repository.upsertDictionaryEntry(
      phrase: firstReply.transactions.first.normalizedText,
      type: TransactionTypes.expense,
      category: AppCategories.entertainment,
    );

    final secondReply = await engine.processInput('bayar zzzklub 50rb', now: now);
    final tx = secondReply.transactions.first;
    expect(tx.category, AppCategories.entertainment);
    expect(tx.predictionSource, PredictionSources.userDictionary);
    expect(tx.needsReview, isFalse);
  });

  test('offline commands: saldo, rekap, budget, and batal (undo)', () async {
    final now = DateTime(2026, 12, 17, 12, 0);

    await repository.upsertBudget(
      category: AppCategories.food,
      monthlyLimit: 100000,
    );
    final txReply = await engine.processInput('makan siang 85rb', now: now);
    await repository.insertTransaction(txReply.transactions.first);

    final saldoReply = await engine.processInput('saldo', now: now);
    expect(saldoReply.messageType, 'summary');
    expect(saldoReply.botText, contains('Total Duit'));
    expect(saldoReply.botText, contains('Spend Bulan Ini'));

    final budgetReply = await engine.processInput('budget', now: now);
    expect(budgetReply.messageType, 'summary');
    expect(budgetReply.botText, contains('WASPADA'));

    final undoReply = await engine.processInput('batal', now: now);
    expect(undoReply.messageType, 'undo');
    expect(undoReply.transactions.length, 1);
  });

  test('backup JSON round-trip (replace & merge) and CSV export', () async {
    final now = DateTime(2026, 12, 17, 10, 0);

    await repository.upsertBudget(
      category: AppCategories.food,
      monthlyLimit: 1000000,
    );
    await repository.insertCustomCategory(
      CustomCategory(
        name: 'Kucing',
        type: TransactionTypes.expense,
        iconKey: 'pets',
        colorHex: '#EA580C',
        createdAt: now,
      ),
    );
    await repository.insertTransaction(
      TransactionItem(
        rawText: 'pakan kucing 50rb',
        normalizedText: 'pakan kucing',
        note: 'Pakan kucing',
        type: TransactionTypes.expense,
        category: 'Kucing',
        amount: 50000,
        transactionDate: now,
        predictionSource: PredictionSources.userCorrected,
        typeConfidence: 1.0,
        categoryConfidence: 1.0,
        needsReview: false,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final jsonStr = await BackupService.exportJsonString(repository);
    final csvStr = await BackupService.exportCsvString(repository);

    expect(csvStr.startsWith('\uFEFF'), isTrue);
    expect(csvStr, contains('Pakan kucing,50000'));
    expect(csvStr, isNot(contains('Target Tabungan')));

    await repository.resetAllData();
    await BackupService.restoreFromJson(repository, jsonStr, replaceAll: true);
    expect((await repository.getTransactions()).length, 1);
    expect((await repository.getAllCustomCategories()).length, 1);

    await BackupService.restoreFromJson(repository, jsonStr, replaceAll: false);
    expect((await repository.getTransactions()).length, 1);
  });

  test('SQLite v1 -> v2 migration preserves existing data and adds v2 tables', () async {
    DatabaseHelper.ensureInitializedForPlatform();
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, v) => DatabaseHelper.createV1Schema(db),
      ),
    );

    final nowMs = DateTime(2026, 12, 10).millisecondsSinceEpoch;
    await db.insert('transactions', {
      'raw_text': 'bakso 15rb',
      'normalized_text': 'bakso',
      'note': 'Bakso',
      'type': 'Pengeluaran',
      'category': 'Makanan & Minuman',
      'amount': 15000,
      'transaction_date': nowMs,
      'prediction_source': 'ml_model',
      'type_confidence': 0.95,
      'category_confidence': 0.92,
      'needs_review': 0,
      'created_at': nowMs,
      'updated_at': nowMs,
    });

    await DatabaseHelper.createV2Tables(db);
    await db.insert('budgets', {
      'category': 'Makanan & Minuman',
      'monthly_limit': 500000,
      'created_at': nowMs,
      'updated_at': nowMs,
    });

    final txRows = await db.query('transactions');
    expect(txRows.length, 1);
    expect(txRows.first['note'], 'Bakso');

    final budgetRows = await db.query('budgets');
    expect(budgetRows.length, 1);
    await db.close();
  });

  test('disk SQLite handles concurrent startup queries (WAL safe) and chat send', () async {
    final tempDir = await Directory.systemTemp.createTemp('sakuchat_disk_test_');
    final dbPath = '${tempDir.path}${Platform.pathSeparator}sakuchat_test.db';
    final diskHelper = DatabaseHelper(customPath: dbPath);
    final diskRepo = SakuChatRepository(diskHelper);
    final diskEngine = SakuChatEngine(
      classifier: classifier,
      repository: diskRepo,
    );
    final chatProvider = ChatProvider(
      repository: diskRepo,
      engine: diskEngine,
      onDataMutated: () async {
        await diskRepo.getBalanceStripSnapshot(DateTime(2026, 12, 20));
      },
    );

    try {
      // Simulate _bootstrapCritical firing 5 queries concurrently on cold disk DB
      await Future.wait([
        diskRepo.getSetting('theme_mode'),
        chatProvider.loadInitial(),
        diskRepo.getBalanceStripSnapshot(DateTime(2026, 12, 20)),
        diskRepo.getAllCustomCategories(),
        diskRepo.getDueRecurringRules(DateTime(2026, 12, 20)),
      ]);

      await chatProvider.sendMessage(
        'kopi 10k lewat bca',
        now: DateTime(2026, 12, 20, 1, 40),
      );
      expect(chatProvider.messages.length, 2);
      final txs = await diskRepo.getTransactions();
      expect(txs.length, 1);
      expect(txs.first.amount, 10000);
    } finally {
      chatProvider.dispose();
      await diskHelper.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });
}
