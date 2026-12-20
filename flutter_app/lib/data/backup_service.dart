import 'dart:convert';

import '../core/constants.dart';
import '../core/formatters.dart';
import 'sakuchat_repository.dart';

class BackupPreview {
  final int schemaVersion;
  final String exportedAt;
  final int transactionCount;
  final int goalCount;
  final int dictionaryCount;
  final int budgetCount;
  final int recurringCount;
  final int customCategoryCount;
  final Map<String, List<Map<String, Object?>>> tables;

  const BackupPreview({
    required this.schemaVersion,
    required this.exportedAt,
    required this.transactionCount,
    required this.goalCount,
    required this.dictionaryCount,
    required this.budgetCount,
    required this.recurringCount,
    required this.customCategoryCount,
    required this.tables,
  });
}

class BackupService {
  static const int currentSchemaVersion = 2;

  static Future<String> exportJsonString(SakuChatRepository repo) async {
    final tables = await repo.exportAllTablesAsMap();
    final payload = {
      'app': 'SakuChat',
      'schema_version': currentSchemaVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'tables': tables,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static BackupPreview parseAndValidateBackup(String jsonStr) {
    final decoded = jsonDecode(jsonStr);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Format file backup tidak valid.');
    }
    final schemaVersion = (decoded['schema_version'] as num?)?.toInt() ?? 0;
    if (schemaVersion < 1 || schemaVersion > currentSchemaVersion) {
      throw FormatException(
        'Versi skema backup ($schemaVersion) tidak didukung.',
      );
    }
    final rawTables = decoded['tables'];
    if (rawTables is! Map<String, dynamic>) {
      throw const FormatException('Data tabel backup tidak ditemukan.');
    }

    List<Map<String, Object?>> readTable(String name) {
      final list = rawTables[name];
      if (list is! List) return const [];
      return list
          .whereType<Map>()
          .map((e) => Map<String, Object?>.from(e))
          .toList();
    }

    final tables = <String, List<Map<String, Object?>>>{
      'chat_messages': readTable('chat_messages'),
      'savings_goals': readTable('savings_goals'),
      'transactions': readTable('transactions'),
      'user_dictionary': readTable('user_dictionary'),
      'budgets': readTable('budgets'),
      'recurring_rules': readTable('recurring_rules'),
      'custom_categories': readTable('custom_categories'),
      'app_settings': readTable('app_settings'),
    };

    return BackupPreview(
      schemaVersion: schemaVersion,
      exportedAt: decoded['exported_at'] as String? ?? '-',
      transactionCount: tables['transactions']!.length,
      goalCount: tables['savings_goals']!.length,
      dictionaryCount: tables['user_dictionary']!.length,
      budgetCount: tables['budgets']!.length,
      recurringCount: tables['recurring_rules']!.length,
      customCategoryCount: tables['custom_categories']!.length,
      tables: tables,
    );
  }

  static Future<BackupPreview> restoreFromJson(
    SakuChatRepository repo,
    String jsonStr, {
    required bool replaceAll,
  }) async {
    final preview = parseAndValidateBackup(jsonStr);
    await repo.restoreFromBackupMap(preview.tables, replaceAll: replaceAll);
    return preview;
  }

  static Future<String> exportCsvString(SakuChatRepository repo) async {
    final txs = await repo.getTransactions();

    final buf = StringBuffer('\uFEFF'); // UTF-8 BOM for Microsoft Excel
    buf.writeln(
      'Tanggal,Jenis,Kategori,Catatan,Nominal,Sumber Prediksi,Teks Asli',
    );
    for (final tx in txs) {
      buf.writeln([
        _csvEscape(DateFormatter.formatCsvDate(tx.transactionDate)),
        _csvEscape(tx.type),
        _csvEscape(tx.category),
        _csvEscape(tx.note),
        tx.amount.toString(),
        _csvEscape(PredictionSources.labelFor(tx.predictionSource)),
        _csvEscape(tx.rawText),
      ].join(','));
    }
    return buf.toString();
  }

  static String _csvEscape(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
