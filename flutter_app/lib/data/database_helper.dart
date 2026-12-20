import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class DatabaseHelper {
  static const String dbName = 'sakuchat.db';
  static const int dbVersion = 2;

  static bool _ffiInitialized = false;

  final bool _inMemory;
  final String? _customPath;
  Database? _database;
  Future<Database>? _openingFuture;

  DatabaseHelper({bool inMemory = false, String? customPath})
      : _inMemory = inMemory,
        _customPath = customPath;

  factory DatabaseHelper.inMemory() => DatabaseHelper(inMemory: true);

  static void ensureInitializedForPlatform() {
    if (_ffiInitialized) return;
    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      _ffiInitialized = true;
    }
  }

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    final pending = _openingFuture;
    if (pending != null) {
      return pending;
    }
    final opening = _open();
    _openingFuture = opening;
    try {
      final db = await opening;
      _database = db;
      return db;
    } finally {
      _openingFuture = null;
    }
  }

  Future<Database> _open() async {
    ensureInitializedForPlatform();
    if (_inMemory) {
      if (!_ffiInitialized) {
        sqfliteFfiInit();
        databaseFactory = databaseFactoryFfi;
        _ffiInitialized = true;
      }
      return databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: dbVersion,
          onConfigure: _onConfigure,
          onCreate: _onCreate,
          onUpgrade: _onUpgrade,
          onOpen: _onOpen,
        ),
      );
    }

    final dbPath = _customPath ?? p.join(await getDatabasesPath(), dbName);
    return openDatabase(
      dbPath,
      version: dbVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onOpen: _onOpen,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onOpen(Database db) async {
    if (!_inMemory) {
      // PRAGMA journal_mode returns a result row on Android sqflite; always use rawQuery safely.
      try {
        await db.rawQuery('PRAGMA journal_mode = WAL');
        await db.rawQuery('PRAGMA synchronous = NORMAL');
      } catch (e) {
        debugPrint('SQLite WAL setup skipped: $e');
      }
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await createV1Schema(db);
    await createV2Tables(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await createV2Tables(db);
    }
  }

  /// Creates original v1 schema (also exposed for migration unit tests).
  static Future<void> createV1Schema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS chat_messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sender TEXT NOT NULL,
        message_type TEXT NOT NULL,
        text_content TEXT NOT NULL,
        metadata_json TEXT,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS savings_goals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        normalized_name TEXT NOT NULL,
        target_amount INTEGER NOT NULL,
        icon TEXT NOT NULL,
        color_hex TEXT NOT NULL,
        deadline INTEGER,
        is_archived INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_message_id INTEGER,
        bot_message_id INTEGER,
        raw_text TEXT NOT NULL,
        normalized_text TEXT NOT NULL,
        note TEXT NOT NULL,
        type TEXT NOT NULL,
        category TEXT NOT NULL,
        amount INTEGER NOT NULL,
        savings_goal_id INTEGER,
        transaction_date INTEGER NOT NULL,
        prediction_source TEXT NOT NULL,
        type_confidence REAL NOT NULL,
        category_confidence REAL NOT NULL,
        needs_review INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (user_message_id) REFERENCES chat_messages(id) ON DELETE SET NULL,
        FOREIGN KEY (bot_message_id) REFERENCES chat_messages(id) ON DELETE SET NULL,
        FOREIGN KEY (savings_goal_id) REFERENCES savings_goals(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS user_dictionary (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        phrase TEXT NOT NULL UNIQUE,
        type TEXT NOT NULL,
        category TEXT NOT NULL,
        savings_goal_id INTEGER,
        usage_count INTEGER NOT NULL DEFAULT 1,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (savings_goal_id) REFERENCES savings_goals(id) ON DELETE SET NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_date ON transactions(transaction_date DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_type_date ON transactions(type, transaction_date DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_bot_msg ON transactions(bot_message_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_goal ON transactions(savings_goal_id)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_user_dictionary_phrase ON user_dictionary(phrase)',
    );
  }

  /// Creates v2 tables non-destructively (safe for both fresh installs and v1->v2 upgrades).
  static Future<void> createV2Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS budgets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category TEXT NOT NULL UNIQUE,
        monthly_limit INTEGER NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS recurring_rules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        type TEXT NOT NULL,
        category TEXT NOT NULL,
        amount INTEGER NOT NULL,
        savings_goal_id INTEGER,
        frequency TEXT NOT NULL,
        day_of_period INTEGER NOT NULL,
        next_due_date INTEGER NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (savings_goal_id) REFERENCES savings_goals(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS custom_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        type TEXT NOT NULL,
        icon_key TEXT NOT NULL,
        color_hex TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_budgets_category ON budgets(category)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_recurring_next_due ON recurring_rules(is_active, next_due_date ASC)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_custom_categories_name ON custom_categories(name)',
    );
  }

  Future<void> clearChatHistory() async {
    final db = await database;
    await db.delete('chat_messages');
  }

  Future<void> resetAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('recurring_rules');
      await txn.delete('budgets');
      await txn.delete('custom_categories');
      await txn.delete('user_dictionary');
      await txn.delete('savings_goals');
      await txn.delete('chat_messages');
    });
  }

  Future<void> close() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
      _database = null;
    }
  }
}
