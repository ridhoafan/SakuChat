import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../core/constants.dart';
import '../domain/models.dart';
import 'database_helper.dart';

class SakuChatRepository {
  final DatabaseHelper _dbHelper;

  SakuChatRepository(this._dbHelper);

  Future<Database> get _db => _dbHelper.database;

  // ===================== CHAT MESSAGES =====================

  Future<ChatMessage> insertChatMessage(ChatMessage message) async {
    final db = await _db;
    final id = await db.insert('chat_messages', message.toMap());
    return message.copyWith(id: id);
  }

  Future<void> updateChatMessageText(int id, String textContent) async {
    final db = await _db;
    await db.update(
      'chat_messages',
      {'text_content': textContent},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<ChatMessage>> getAllChatMessages() async {
    final db = await _db;
    final rows = await db.query(
      'chat_messages',
      orderBy: 'created_at ASC, id ASC',
    );
    return rows.map(ChatMessage.fromMap).toList();
  }

  /// Fetches the most recent chat messages (returned in chronological ASC order).
  Future<List<ChatMessage>> getRecentChatMessages({
    int limit = 40,
    int? beforeId,
  }) async {
    final db = await _db;
    final rows = await db.query(
      'chat_messages',
      where: beforeId != null ? 'id < ?' : null,
      whereArgs: beforeId != null ? [beforeId] : null,
      orderBy: 'id DESC',
      limit: limit,
    );
    return rows.reversed.map(ChatMessage.fromMap).toList();
  }

  Future<void> clearChatHistory() => _dbHelper.clearChatHistory();

  Future<void> resetAllData() => _dbHelper.resetAllData();

  // ===================== TRANSACTIONS =====================

  Future<TransactionItem> insertTransaction(TransactionItem item) async {
    final db = await _db;
    final id = await db.insert('transactions', item.toMap());
    return item.copyWith(id: id);
  }

  Future<void> updateTransaction(TransactionItem item) async {
    if (item.id == null) return;
    final db = await _db;
    await db.update(
      'transactions',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<void> deleteTransaction(int id) async {
    final db = await _db;
    await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  Future<TransactionItem?> getLastTransaction() async {
    final db = await _db;
    final rows = await db.query(
      'transactions',
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return TransactionItem.fromMap(rows.first);
  }

  Future<List<TransactionItem>> getTransactions({
    DateTime? month,
    DateTime? day,
    String? type,
    String? category,
    String? query,
    int? goalId,
  }) async {
    final db = await _db;
    final whereClauses = <String>[];
    final args = <Object?>[];

    if (day != null) {
      final start = DateTime(day.year, day.month, day.day);
      final end = start.add(const Duration(days: 1));
      whereClauses.add('transaction_date >= ? AND transaction_date < ?');
      args.addAll([start.millisecondsSinceEpoch, end.millisecondsSinceEpoch]);
    } else if (month != null) {
      final start = DateTime(month.year, month.month, 1);
      final end = DateTime(month.year, month.month + 1, 1);
      whereClauses.add('transaction_date >= ? AND transaction_date < ?');
      args.addAll([start.millisecondsSinceEpoch, end.millisecondsSinceEpoch]);
    }

    if (type != null && type.isNotEmpty) {
      whereClauses.add('type = ?');
      args.add(type);
    }

    if (category != null && category.isNotEmpty) {
      whereClauses.add('category = ?');
      args.add(category);
    }

    if (goalId != null) {
      whereClauses.add('savings_goal_id = ?');
      args.add(goalId);
    }

    if (query != null && query.trim().isNotEmpty) {
      final like = '%${query.trim().toLowerCase()}%';
      whereClauses.add(
        '(LOWER(note) LIKE ? OR LOWER(raw_text) LIKE ? OR LOWER(category) LIKE ?)',
      );
      args.addAll([like, like, like]);
    }

    final rows = await db.query(
      'transactions',
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'transaction_date DESC, id DESC',
    );
    return rows.map(TransactionItem.fromMap).toList();
  }

  Future<Map<int, List<TransactionItem>>> getTransactionsGroupedByBotMessage() async {
    final db = await _db;
    final rows = await db.query(
      'transactions',
      where: 'bot_message_id IS NOT NULL',
      orderBy: 'id ASC',
    );
    final grouped = <int, List<TransactionItem>>{};
    for (final row in rows) {
      final tx = TransactionItem.fromMap(row);
      final botId = tx.botMessageId;
      if (botId != null) {
        grouped.putIfAbsent(botId, () => []).add(tx);
      }
    }
    return grouped;
  }

  Future<Map<int, List<TransactionItem>>> getTransactionsForBotMessageIds(
    List<int> botIds,
  ) async {
    if (botIds.isEmpty) return {};
    final db = await _db;
    final placeholders = List.filled(botIds.length, '?').join(',');
    final rows = await db.query(
      'transactions',
      where: 'bot_message_id IN ($placeholders)',
      whereArgs: botIds,
      orderBy: 'id ASC',
    );
    final grouped = <int, List<TransactionItem>>{};
    for (final row in rows) {
      final tx = TransactionItem.fromMap(row);
      final botId = tx.botMessageId;
      if (botId != null) {
        grouped.putIfAbsent(botId, () => []).add(tx);
      }
    }
    return grouped;
  }

  /// Single SQL scan returning overall, current-month, and today totals at once.
  Future<({
    BalanceSummary overall,
    BalanceSummary month,
    int todayExpense,
  })> getBalanceStripSnapshot(DateTime now) async {
    final db = await _db;
    final monthStart = DateTime(now.year, now.month, 1).millisecondsSinceEpoch;
    final monthEnd = DateTime(now.year, now.month + 1, 1).millisecondsSinceEpoch;
    final dayStart =
        DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final dayEnd = DateTime(now.year, now.month, now.day)
        .add(const Duration(days: 1))
        .millisecondsSinceEpoch;

    final rows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN type = ? THEN amount ELSE 0 END), 0) AS all_in,
        COALESCE(SUM(CASE WHEN type = ? THEN amount ELSE 0 END), 0) AS all_out,
        COALESCE(SUM(CASE WHEN type = ? AND transaction_date >= ? AND transaction_date < ? THEN amount ELSE 0 END), 0) AS m_in,
        COALESCE(SUM(CASE WHEN type = ? AND transaction_date >= ? AND transaction_date < ? THEN amount ELSE 0 END), 0) AS m_out,
        COALESCE(SUM(CASE WHEN type = ? AND transaction_date >= ? AND transaction_date < ? THEN amount ELSE 0 END), 0) AS d_out
      FROM transactions
    ''', [
      TransactionTypes.income,
      TransactionTypes.expense,
      TransactionTypes.income,
      monthStart,
      monthEnd,
      TransactionTypes.expense,
      monthStart,
      monthEnd,
      TransactionTypes.expense,
      dayStart,
      dayEnd,
    ]);

    final r = rows.first;
    return (
      overall: BalanceSummary(
        totalIncome: (r['all_in'] as num?)?.toInt() ?? 0,
        totalExpense: (r['all_out'] as num?)?.toInt() ?? 0,
      ),
      month: BalanceSummary(
        totalIncome: (r['m_in'] as num?)?.toInt() ?? 0,
        totalExpense: (r['m_out'] as num?)?.toInt() ?? 0,
      ),
      todayExpense: (r['d_out'] as num?)?.toInt() ?? 0,
    );
  }

  Future<BalanceSummary> getBalanceSummary({
    DateTime? month,
    DateTime? day,
  }) async {
    final db = await _db;
    final whereClauses = <String>[];
    final args = <Object?>[];

    if (day != null) {
      final start = DateTime(day.year, day.month, day.day);
      final end = start.add(const Duration(days: 1));
      whereClauses.add('transaction_date >= ? AND transaction_date < ?');
      args.addAll([start.millisecondsSinceEpoch, end.millisecondsSinceEpoch]);
    } else if (month != null) {
      final start = DateTime(month.year, month.month, 1);
      final end = DateTime(month.year, month.month + 1, 1);
      whereClauses.add('transaction_date >= ? AND transaction_date < ?');
      args.addAll([start.millisecondsSinceEpoch, end.millisecondsSinceEpoch]);
    }

    final whereSql =
        whereClauses.isEmpty ? '' : 'WHERE ${whereClauses.join(' AND ')}';
    final rows = await db.rawQuery('''
      SELECT type, COALESCE(SUM(amount), 0) AS total
      FROM transactions
      $whereSql
      GROUP BY type
    ''', args);

    var income = 0;
    var expense = 0;
    for (final row in rows) {
      final type = row['type'] as String;
      final total = (row['total'] as num?)?.toInt() ?? 0;
      if (type == TransactionTypes.income) {
        income += total;
      } else if (type == TransactionTypes.expense) {
        expense += total;
      }
    }

    return BalanceSummary(
      totalIncome: income,
      totalExpense: expense,
    );
  }

  Future<int> getTodayExpenseTotal(DateTime now) async {
    final summary = await getBalanceSummary(day: now);
    return summary.totalExpense;
  }

  /// Single-query range scan aggregated in Dart for instant 6-month trend rendering.
  Future<List<MonthlyTrendPoint>> getMonthlyTrend(
    DateTime endMonth, {
    int months = 6,
  }) async {
    final startMonth = DateTime(endMonth.year, endMonth.month - (months - 1), 1);
    final exclusiveEnd = DateTime(endMonth.year, endMonth.month + 1, 1);

    final db = await _db;
    final rows = await db.query(
      'transactions',
      columns: ['type', 'amount', 'transaction_date'],
      where: 'transaction_date >= ? AND transaction_date < ?',
      whereArgs: [
        startMonth.millisecondsSinceEpoch,
        exclusiveEnd.millisecondsSinceEpoch,
      ],
    );

    final incomeByKey = <int, int>{};
    final expenseByKey = <int, int>{};

    for (final row in rows) {
      final dt =
          DateTime.fromMillisecondsSinceEpoch(row['transaction_date'] as int);
      final key = dt.year * 100 + dt.month;
      final amount = (row['amount'] as num?)?.toInt() ?? 0;
      final type = row['type'] as String;
      if (type == TransactionTypes.income) {
        incomeByKey[key] = (incomeByKey[key] ?? 0) + amount;
      } else if (type == TransactionTypes.expense) {
        expenseByKey[key] = (expenseByKey[key] ?? 0) + amount;
      }
    }

    final points = <MonthlyTrendPoint>[];
    for (var i = months - 1; i >= 0; i--) {
      final target = DateTime(endMonth.year, endMonth.month - i, 1);
      final key = target.year * 100 + target.month;
      points.add(
        MonthlyTrendPoint(
          month: target,
          income: incomeByKey[key] ?? 0,
          expense: expenseByKey[key] ?? 0,
        ),
      );
    }
    return points;
  }

  Future<List<CategoryBreakdown>> getExpenseBreakdown({
    DateTime? month,
    DateTime? day,
  }) async {
    final db = await _db;
    final whereClauses = <String>['type = ?'];
    final args = <Object?>[TransactionTypes.expense];

    if (day != null) {
      final start = DateTime(day.year, day.month, day.day);
      final end = start.add(const Duration(days: 1));
      whereClauses.add('transaction_date >= ? AND transaction_date < ?');
      args.addAll([start.millisecondsSinceEpoch, end.millisecondsSinceEpoch]);
    } else if (month != null) {
      final start = DateTime(month.year, month.month, 1);
      final end = DateTime(month.year, month.month + 1, 1);
      whereClauses.add('transaction_date >= ? AND transaction_date < ?');
      args.addAll([start.millisecondsSinceEpoch, end.millisecondsSinceEpoch]);
    }

    final rows = await db.rawQuery('''
      SELECT category, COALESCE(SUM(amount), 0) AS total, COUNT(*) AS cnt
      FROM transactions
      WHERE ${whereClauses.join(' AND ')}
      GROUP BY category
      ORDER BY total DESC
    ''', args);

    final grandTotal = rows.fold<int>(
      0,
      (sum, row) => sum + ((row['total'] as num?)?.toInt() ?? 0),
    );

    return rows.map((row) {
      final total = (row['total'] as num?)?.toInt() ?? 0;
      final count = (row['cnt'] as num?)?.toInt() ?? 0;
      return CategoryBreakdown(
        category: row['category'] as String,
        totalAmount: total,
        count: count,
        percentage: grandTotal > 0 ? total / grandTotal : 0.0,
      );
    }).toList();
  }

  Future<int> getCategoryExpenseTotal(String category, DateTime month) async {
    final db = await _db;
    final start = DateTime(month.year, month.month, 1);
    final end = DateTime(month.year, month.month + 1, 1);
    final rows = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM transactions
      WHERE type = ? AND category = ?
        AND transaction_date >= ? AND transaction_date < ?
    ''', [
      TransactionTypes.expense,
      category,
      start.millisecondsSinceEpoch,
      end.millisecondsSinceEpoch,
    ]);
    return (rows.first['total'] as num?)?.toInt() ?? 0;
  }

  // ===================== SAVINGS GOALS =====================

  Future<SavingsGoal> insertSavingsGoal(SavingsGoal goal) async {
    final db = await _db;
    final id = await db.insert('savings_goals', goal.toMap());
    return goal.copyWith(id: id);
  }

  Future<void> updateSavingsGoal(SavingsGoal goal) async {
    if (goal.id == null) return;
    final db = await _db;
    await db.update(
      'savings_goals',
      goal.toMap(),
      where: 'id = ?',
      whereArgs: [goal.id],
    );
  }

  Future<void> deleteSavingsGoal(int id) async {
    final db = await _db;
    await db.delete('savings_goals', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<SavingsGoal>> getSavingsGoalsWithProgress({
    bool includeArchived = false,
  }) async {
    final db = await _db;
    final where = includeArchived ? '' : 'WHERE g.is_archived = 0';
    final rows = await db.rawQuery('''
      SELECT g.*,
             COALESCE(SUM(
               CASE
                 WHEN t.type = 'Tabungan' THEN t.amount
                 WHEN t.type = 'Tarik Tabungan' THEN -t.amount
                 ELSE 0
               END
             ), 0) AS current_saved
      FROM savings_goals g
      LEFT JOIN transactions t ON t.savings_goal_id = g.id
      $where
      GROUP BY g.id
      ORDER BY g.is_archived ASC, g.created_at DESC
    ''');
    return rows.map((row) => SavingsGoal.fromMap(row)).toList();
  }

  Future<int> getUnallocatedSavingsTotal() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT COALESCE(SUM(
        CASE
          WHEN type = 'Tabungan' THEN amount
          WHEN type = 'Tarik Tabungan' THEN -amount
          ELSE 0
        END
      ), 0) AS total
      FROM transactions
      WHERE savings_goal_id IS NULL
    ''');
    return (rows.first['total'] as num?)?.toInt() ?? 0;
  }

  // ===================== USER DICTIONARY =====================

  Future<DictionaryEntry> upsertDictionaryEntry({
    required String phrase,
    required String type,
    required String category,
    int? savingsGoalId,
  }) async {
    final db = await _db;
    final now = DateTime.now();
    final existing = await db.query(
      'user_dictionary',
      where: 'phrase = ?',
      whereArgs: [phrase],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      final current = DictionaryEntry.fromMap(existing.first);
      final updated = current.copyWith(
        type: type,
        category: category,
        savingsGoalId: savingsGoalId,
        clearSavingsGoal: savingsGoalId == null,
        usageCount: current.usageCount + 1,
        updatedAt: now,
      );
      await db.update(
        'user_dictionary',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [current.id],
      );
      return updated;
    }

    final entry = DictionaryEntry(
      phrase: phrase,
      type: type,
      category: category,
      savingsGoalId: savingsGoalId,
      usageCount: 1,
      createdAt: now,
      updatedAt: now,
    );
    final id = await db.insert('user_dictionary', entry.toMap());
    return entry.copyWith(id: id);
  }

  Future<void> updateDictionaryEntry(DictionaryEntry entry) async {
    if (entry.id == null) return;
    final db = await _db;
    await db.update(
      'user_dictionary',
      entry.toMap(),
      where: 'id = ?',
      whereArgs: [entry.id],
    );
  }

  Future<void> deleteDictionaryEntry(int id) async {
    final db = await _db;
    await db.delete('user_dictionary', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<DictionaryEntry>> getAllDictionaryEntries() async {
    final db = await _db;
    final rows = await db.query(
      'user_dictionary',
      orderBy: 'usage_count DESC, updated_at DESC',
    );
    return rows.map(DictionaryEntry.fromMap).toList();
  }

  Future<DictionaryEntry?> findBestDictionaryMatch(String normalizedPhrase) async {
    final target = normalizedPhrase.trim();
    if (target.isEmpty) return null;

    final db = await _db;
    final exact = await db.query(
      'user_dictionary',
      where: 'phrase = ?',
      whereArgs: [target],
      limit: 1,
    );
    if (exact.isNotEmpty) {
      return DictionaryEntry.fromMap(exact.first);
    }

    final allEntries = await getAllDictionaryEntries();
    DictionaryEntry? best;
    var bestLen = 0;
    final paddedTarget = ' $target ';

    for (final entry in allEntries) {
      final p = entry.phrase.trim();
      if (p.length < 3) continue;
      if (paddedTarget.contains(' $p ') && p.length > bestLen) {
        best = entry;
        bestLen = p.length;
      }
    }
    return best;
  }

  Future<void> incrementDictionaryUsage(int id) async {
    final db = await _db;
    await db.rawUpdate(
      'UPDATE user_dictionary SET usage_count = usage_count + 1, updated_at = ? WHERE id = ?',
      [DateTime.now().millisecondsSinceEpoch, id],
    );
  }

  // ===================== BUDGETS (v2) =====================

  Future<BudgetRule> upsertBudget({
    required String category,
    required int monthlyLimit,
  }) async {
    final db = await _db;
    final now = DateTime.now();
    final existing = await db.query(
      'budgets',
      where: 'category = ?',
      whereArgs: [category],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final current = BudgetRule.fromMap(existing.first);
      final updated = current.copyWith(
        monthlyLimit: monthlyLimit,
        updatedAt: now,
      );
      await db.update(
        'budgets',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [current.id],
      );
      return updated;
    }

    final rule = BudgetRule(
      category: category,
      monthlyLimit: monthlyLimit,
      createdAt: now,
      updatedAt: now,
    );
    final id = await db.insert('budgets', rule.toMap());
    return rule.copyWith(id: id);
  }

  Future<void> deleteBudget(int id) async {
    final db = await _db;
    await db.delete('budgets', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<BudgetRule>> getBudgetsWithSpent(DateTime month) async {
    final db = await _db;
    final rows = await db.query('budgets', orderBy: 'category ASC');
    final result = <BudgetRule>[];
    for (final row in rows) {
      final cat = row['category'] as String;
      final spent = await getCategoryExpenseTotal(cat, month);
      result.add(BudgetRule.fromMap(row, spentAmount: spent));
    }
    return result;
  }

  Future<BudgetRule?> getBudgetForCategory(String category, DateTime month) async {
    final db = await _db;
    final rows = await db.query(
      'budgets',
      where: 'category = ?',
      whereArgs: [category],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final spent = await getCategoryExpenseTotal(category, month);
    return BudgetRule.fromMap(rows.first, spentAmount: spent);
  }

  // ===================== RECURRING RULES (v2) =====================

  Future<RecurringRule> insertRecurringRule(RecurringRule rule) async {
    final db = await _db;
    final id = await db.insert('recurring_rules', rule.toMap());
    return rule.copyWith(id: id);
  }

  Future<void> updateRecurringRule(RecurringRule rule) async {
    if (rule.id == null) return;
    final db = await _db;
    await db.update(
      'recurring_rules',
      rule.toMap(),
      where: 'id = ?',
      whereArgs: [rule.id],
    );
  }

  Future<void> deleteRecurringRule(int id) async {
    final db = await _db;
    await db.delete('recurring_rules', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<RecurringRule>> getAllRecurringRules() async {
    final db = await _db;
    final rows = await db.query(
      'recurring_rules',
      orderBy: 'is_active DESC, next_due_date ASC',
    );
    return rows.map(RecurringRule.fromMap).toList();
  }

  Future<List<RecurringRule>> getDueRecurringRules(DateTime now) async {
    final db = await _db;
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
    final rows = await db.query(
      'recurring_rules',
      where: 'is_active = 1 AND next_due_date <= ?',
      whereArgs: [endOfToday.millisecondsSinceEpoch],
      orderBy: 'next_due_date ASC',
    );
    return rows.map(RecurringRule.fromMap).toList();
  }

  // ===================== CUSTOM CATEGORIES (v2) =====================

  Future<CustomCategory> insertCustomCategory(CustomCategory category) async {
    final db = await _db;
    final id = await db.insert('custom_categories', category.toMap());
    return category.copyWith(id: id);
  }

  Future<void> updateCustomCategory(CustomCategory category) async {
    if (category.id == null) return;
    final db = await _db;
    await db.update(
      'custom_categories',
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  Future<void> deleteCustomCategory(int id) async {
    final db = await _db;
    await db.delete('custom_categories', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<CustomCategory>> getAllCustomCategories() async {
    final db = await _db;
    final rows = await db.query(
      'custom_categories',
      orderBy: 'type ASC, name ASC',
    );
    return rows.map(CustomCategory.fromMap).toList();
  }

  // ===================== APP SETTINGS (v2) =====================

  Future<String?> getSetting(String key) async {
    final db = await _db;
    final rows = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await _db;
    await db.insert(
      'app_settings',
      {
        'key': key,
        'value': value,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ===================== BACKUP & RESTORE (v2) =====================

  Future<Map<String, List<Map<String, Object?>>>> exportAllTablesAsMap() async {
    final db = await _db;
    return {
      'chat_messages': await db.query('chat_messages', orderBy: 'id ASC'),
      'savings_goals': await db.query('savings_goals', orderBy: 'id ASC'),
      'transactions': await db.query('transactions', orderBy: 'id ASC'),
      'user_dictionary': await db.query('user_dictionary', orderBy: 'id ASC'),
      'budgets': await db.query('budgets', orderBy: 'id ASC'),
      'recurring_rules': await db.query('recurring_rules', orderBy: 'id ASC'),
      'custom_categories':
          await db.query('custom_categories', orderBy: 'id ASC'),
      'app_settings': await db.query('app_settings'),
    };
  }

  Future<void> restoreFromBackupMap(
    Map<String, List<Map<String, Object?>>> tables, {
    required bool replaceAll,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      if (replaceAll) {
        await txn.delete('transactions');
        await txn.delete('recurring_rules');
        await txn.delete('budgets');
        await txn.delete('custom_categories');
        await txn.delete('user_dictionary');
        await txn.delete('savings_goals');
        await txn.delete('chat_messages');
        await txn.delete('app_settings');

        for (final row in tables['savings_goals'] ?? const []) {
          await txn.insert('savings_goals', Map<String, Object?>.from(row));
        }
        for (final row in tables['chat_messages'] ?? const []) {
          await txn.insert('chat_messages', Map<String, Object?>.from(row));
        }
        for (final row in tables['transactions'] ?? const []) {
          await txn.insert('transactions', Map<String, Object?>.from(row));
        }
        for (final row in tables['user_dictionary'] ?? const []) {
          await txn.insert(
            'user_dictionary',
            Map<String, Object?>.from(row),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        for (final row in tables['budgets'] ?? const []) {
          await txn.insert(
            'budgets',
            Map<String, Object?>.from(row),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        for (final row in tables['recurring_rules'] ?? const []) {
          await txn.insert('recurring_rules', Map<String, Object?>.from(row));
        }
        for (final row in tables['custom_categories'] ?? const []) {
          await txn.insert(
            'custom_categories',
            Map<String, Object?>.from(row),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        for (final row in tables['app_settings'] ?? const []) {
          await txn.insert(
            'app_settings',
            Map<String, Object?>.from(row),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      } else {
        // Merge mode: remap IDs so existing records are preserved safely
        final goalIdMap = <int, int>{};
        final existingGoals = await txn.query('savings_goals');
        final existingGoalByName = <String, int>{
          for (final g in existingGoals)
            (g['normalized_name'] as String): (g['id'] as int),
        };
        for (final raw in tables['savings_goals'] ?? const []) {
          final row = Map<String, Object?>.from(raw);
          final oldId = row.remove('id') as int?;
          final normName = row['normalized_name'] as String;
          final existingId = existingGoalByName[normName];
          if (existingId != null) {
            if (oldId != null) goalIdMap[oldId] = existingId;
          } else {
            final newId = await txn.insert('savings_goals', row);
            if (oldId != null) goalIdMap[oldId] = newId;
            existingGoalByName[normName] = newId;
          }
        }

        final existingTxKeys = <String>{};
        for (final t in await txn.query('transactions')) {
          existingTxKeys.add(
            '${t['transaction_date']}|${t['type']}|${t['amount']}|${t['raw_text']}',
          );
        }
        for (final raw in tables['transactions'] ?? const []) {
          final row = Map<String, Object?>.from(raw);
          row.remove('id');
          row['user_message_id'] = null;
          row['bot_message_id'] = null;
          final oldGoalId = row['savings_goal_id'] as int?;
          row['savings_goal_id'] =
              oldGoalId != null ? goalIdMap[oldGoalId] : null;
          final key =
              '${row['transaction_date']}|${row['type']}|${row['amount']}|${row['raw_text']}';
          if (!existingTxKeys.contains(key)) {
            await txn.insert('transactions', row);
            existingTxKeys.add(key);
          }
        }

        for (final raw in tables['user_dictionary'] ?? const []) {
          final row = Map<String, Object?>.from(raw);
          row.remove('id');
          final oldGoalId = row['savings_goal_id'] as int?;
          row['savings_goal_id'] =
              oldGoalId != null ? goalIdMap[oldGoalId] : null;
          await txn.insert(
            'user_dictionary',
            row,
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }

        for (final raw in tables['budgets'] ?? const []) {
          final row = Map<String, Object?>.from(raw);
          row.remove('id');
          await txn.insert(
            'budgets',
            row,
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }

        for (final raw in tables['custom_categories'] ?? const []) {
          final row = Map<String, Object?>.from(raw);
          row.remove('id');
          await txn.insert(
            'custom_categories',
            row,
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }

        final existingRuleKeys = <String>{};
        for (final r in await txn.query('recurring_rules')) {
          existingRuleKeys.add('${r['title']}|${r['amount']}|${r['frequency']}');
        }
        for (final raw in tables['recurring_rules'] ?? const []) {
          final row = Map<String, Object?>.from(raw);
          row.remove('id');
          final oldGoalId = row['savings_goal_id'] as int?;
          row['savings_goal_id'] =
              oldGoalId != null ? goalIdMap[oldGoalId] : null;
          final key = '${row['title']}|${row['amount']}|${row['frequency']}';
          if (!existingRuleKeys.contains(key)) {
            await txn.insert('recurring_rules', row);
            existingRuleKeys.add(key);
          }
        }
      }
    });
  }
}
