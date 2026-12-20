import '../core/constants.dart';
import '../core/formatters.dart';
import '../data/sakuchat_repository.dart';
import '../domain/models.dart';
import 'tfidf_classifier.dart';
import 'transaction_segmenter.dart';

class EngineReply {
  final String messageType; // 'transaction_card' | 'summary' | 'help' | 'undo'
  final String botText;
  final List<TransactionItem> transactions;

  const EngineReply({
    required this.messageType,
    required this.botText,
    this.transactions = const [],
  });
}

class SakuChatEngine {
  final Future<TfidfClassifier> Function() _classifierLoader;
  final SakuChatRepository repository;
  TfidfClassifier? _cachedClassifier;

  SakuChatEngine({
    TfidfClassifier? classifier,
    Future<TfidfClassifier> Function()? classifierLoader,
    required this.repository,
  })  : _cachedClassifier = classifier,
        _classifierLoader = classifierLoader ??
            (() async => classifier!),
        assert(classifier != null || classifierLoader != null);

  ModelMetadata? get loadedMetadata => _cachedClassifier?.metadata;

  Future<TfidfClassifier> getClassifier() async {
    if (_cachedClassifier != null) return _cachedClassifier!;
    _cachedClassifier = await _classifierLoader();
    return _cachedClassifier!;
  }

  Future<EngineReply> processInput(
    String rawInput, {
    DateTime? now,
  }) async {
    final currentTime = now ?? DateTime.now();
    final segments = TransactionSegmenter.extractSegments(
      rawInput,
      referenceDate: currentTime,
    );

    if (segments.isEmpty) {
      return _handleOfflineCommand(rawInput, currentTime);
    }

    final drafts = <TransactionItem>[];

    for (final seg in segments) {
      String txType;
      String category;
      double typeConf;
      double catConf;
      bool needsReview;
      String source;
      List<String> suggestions = const [];

      // Tier 1: Self-learning user_dictionary lookup (zero ML wait)
      final dictHit =
          await repository.findBestDictionaryMatch(seg.normalizedText);

      if (dictHit != null && TransactionTypes.all.contains(dictHit.type)) {
        txType = dictHit.type;
        category = dictHit.category;
        typeConf = 1.0;
        catConf = 1.0;
        needsReview = false;
        source = PredictionSources.userDictionary;
        if (dictHit.id != null) {
          await repository.incrementDictionaryUsage(dictHit.id!);
        }
      } else {
        // Tier 2 + 3: Lazy-awaited background-isolate TF-IDF classifier
        final clf = await getClassifier();
        final result = clf.classify(seg.normalizedText);
        txType = result.type;
        category = result.category;
        typeConf = result.typeConfidence;
        catConf = result.categoryConfidence;
        needsReview = result.needsReview;
        source = result.predictionSource;
        suggestions = result.topCategorySuggestions;
      }

      drafts.add(
        TransactionItem(
          rawText: seg.rawSegment,
          normalizedText: seg.normalizedText,
          note: seg.note,
          type: txType,
          category: category,
          amount: seg.amount,
          transactionDate: seg.transactionDate,
          predictionSource: source,
          typeConfidence: typeConf,
          categoryConfidence: catConf,
          needsReview: needsReview,
          createdAt: currentTime,
          updatedAt: currentTime,
          suggestedCategories: suggestions,
        ),
      );
    }

    final botText = drafts.length == 1
        ? 'Tercatat! Berikut ringkasan transaksimu:'
        : 'Tercatat ${drafts.length} transaksi sekaligus:';

    return EngineReply(
      messageType: 'transaction_card',
      botText: botText,
      transactions: drafts,
    );
  }

  Future<EngineReply> _handleOfflineCommand(
    String rawInput,
    DateTime now,
  ) async {
    final lower = rawInput.toLowerCase().trim();

    if (lower == 'batal' ||
        lower == 'undo' ||
        lower == 'hapus terakhir' ||
        lower == 'cancel terakhir') {
      final last = await repository.getLastTransaction();
      if (last == null || last.id == null) {
        return const EngineReply(
          messageType: 'summary',
          botText: 'Tidak ada transaksi yang bisa dibatalkan.',
        );
      }
      return EngineReply(
        messageType: 'undo',
        botText:
            'Transaksi terakhir dibatalkan: ${last.note} (${last.type} · ${RupiahFormatter.format(last.amount)}).',
        transactions: [last],
      );
    }

    if (lower.contains('budget') || lower.contains('anggaran')) {
      final budgets = await repository.getBudgetsWithSpent(now);
      if (budgets.isEmpty) {
        return const EngineReply(
          messageType: 'summary',
          botText:
              'Belum ada anggaran bulanan yang diatur. Buka Dashboard atau Pengaturan → Anggaran Bulanan untuk menetapkan batas pengeluaran.',
        );
      }
      final buf = StringBuffer()
        ..writeln('Progres Anggaran ${DateFormatter.formatMonthYear(now)}');
      for (final b in budgets) {
        final pct = (b.ratio * 100).round();
        final status = b.isExceeded
            ? '[LEBIH]'
            : b.isWarning
                ? '[WASPADA]'
                : '[AMAN]';
        buf.writeln(
          '• ${b.category}: ${RupiahFormatter.format(b.spentAmount)} / '
          '${RupiahFormatter.format(b.monthlyLimit)} ($pct%) $status',
        );
      }
      return EngineReply(
        messageType: 'summary',
        botText: buf.toString().trim(),
      );
    }

    if (lower.contains('saldo') ||
        lower.contains('duit') ||
        lower.contains('aset')) {
      final snap = await repository.getBalanceStripSnapshot(now);
      final text = StringBuffer()
        ..writeln('Ringkasan Total Duit')
        ..writeln(
          '• Total Duit: ${RupiahFormatter.format(snap.overall.availableBalance)}',
        )
        ..writeln(
          '• Total Masuk: ${RupiahFormatter.format(snap.overall.totalIncome)}',
        )
        ..writeln(
          '• Total Spend: ${RupiahFormatter.format(snap.overall.totalExpense)}',
        )
        ..writeln(
          '• Spend Bulan Ini: ${RupiahFormatter.format(snap.month.totalExpense)}',
        )
        ..write('• Spend Hari Ini: ${RupiahFormatter.format(snap.todayExpense)}');
      return EngineReply(messageType: 'summary', botText: text.toString());
    }

    if (lower.contains('rekap') ||
        lower.contains('laporan') ||
        lower.contains('ringkasan') ||
        lower.contains('spend')) {
      final isToday = lower.contains('hari ini') || lower.contains('harian');
      final summary = isToday
          ? await repository.getBalanceSummary(day: now)
          : await repository.getBalanceSummary(month: now);
      final breakdown = isToday
          ? await repository.getExpenseBreakdown(day: now)
          : await repository.getExpenseBreakdown(month: now);

      final title = isToday
          ? 'Rekap Hari Ini (${DateFormatter.formatShortDate(now)})'
          : 'Rekap ${DateFormatter.formatMonthYear(now)}';

      final text = StringBuffer()
        ..writeln(title)
        ..writeln('• Pemasukan: ${RupiahFormatter.format(summary.totalIncome)}')
        ..writeln(
          '• Total Spend: ${RupiahFormatter.format(summary.totalExpense)}',
        )
        ..writeln(
          '• Sisa Kas: ${RupiahFormatter.format(summary.availableBalance)}',
        );

      if (breakdown.isNotEmpty) {
        text.writeln('\nTop 3 Spend:');
        for (final b in breakdown.take(3)) {
          final pct = (b.percentage * 100).toStringAsFixed(0);
          text.writeln(
            '• ${b.category}: ${RupiahFormatter.format(b.totalAmount)} ($pct%)',
          );
        }
      } else {
        text.write('\nBelum ada pengeluaran tercatat di periode ini.');
      }

      return EngineReply(
        messageType: 'summary',
        botText: text.toString().trim(),
      );
    }

    return const EngineReply(
      messageType: 'help',
      botText: 'Aku belum menemukan nominal di pesanmu.\n\n'
          'Coba ketik transaksi dengan format santai seperti:\n'
          '• es krim 4rb\n'
          '• kopi 10k lewat bca\n'
          '• gajian setengah juta\n'
          '• tgl 5 kopi 15rb, parkir 2rb\n\n'
          'Perintah cepat: "saldo", "rekap", "budget", atau "batal".',
    );
  }
}
