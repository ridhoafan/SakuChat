import 'package:flutter/foundation.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../data/sakuchat_repository.dart';
import '../domain/models.dart';
import '../nlp/qris_receipt_parser.dart';
import '../nlp/sakuchat_engine.dart';
import '../nlp/text_normalizer.dart';
import '../nlp/tfidf_classifier.dart';

class SendMessageOutcome {
  final List<int> createdTransactionIds;
  final List<BudgetAlert> budgetAlerts;

  const SendMessageOutcome({
    this.createdTransactionIds = const [],
    this.budgetAlerts = const [],
  });
}

class ChatProvider extends ChangeNotifier {
  static const int _pageSize = 40;

  final SakuChatRepository _repository;
  final SakuChatEngine _engine;
  final Future<void> Function() _onDataMutated;

  List<ChatMessage> _messages = const [];
  Map<int, List<TransactionItem>> _transactionsByBotMessage = {};
  final Map<int, List<String>> _transientSuggestions = {};
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMoreOlder = false;
  bool _isSending = false;

  ChatProvider({
    required SakuChatRepository repository,
    required SakuChatEngine engine,
    required Future<void> Function() onDataMutated,
  })  : _repository = repository,
        _engine = engine,
        _onDataMutated = onDataMutated;

  List<ChatMessage> get messages => _messages;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMoreOlder => _hasMoreOlder;
  bool get isSending => _isSending;
  ModelMetadata? get modelMetadata => _engine.loadedMetadata;

  Future<ModelMetadata> loadModelMetadata() async {
    final clf = await _engine.getClassifier();
    return clf.metadata;
  }

  List<TransactionItem> transactionsForBotMessage(int? botMessageId) {
    if (botMessageId == null) return const [];
    final items = _transactionsByBotMessage[botMessageId] ?? const [];
    return items.map((tx) {
      final cached = tx.id != null ? _transientSuggestions[tx.id!] : null;
      if (cached != null && tx.suggestedCategories.isEmpty) {
        return tx.copyWith(suggestedCategories: cached);
      }
      return tx;
    }).toList();
  }

  Future<void> loadInitial() async {
    _isLoading = true;
    notifyListeners();
    try {
      final recent = await _repository.getRecentChatMessages(limit: _pageSize);
      _messages = recent;
      _hasMoreOlder = recent.length == _pageSize;
      final botIds = recent
          .where((m) => m.isBot && m.id != null)
          .map((m) => m.id!)
          .toList();
      _transactionsByBotMessage =
          await _repository.getTransactionsForBotMessageIds(botIds);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreOlder() async {
    if (_isLoadingMore || !_hasMoreOlder || _messages.isEmpty) return;
    final oldestId = _messages.first.id;
    if (oldestId == null) return;

    _isLoadingMore = true;
    notifyListeners();
    try {
      final older = await _repository.getRecentChatMessages(
        limit: _pageSize,
        beforeId: oldestId,
      );
      _hasMoreOlder = older.length == _pageSize;
      if (older.isNotEmpty) {
        final olderBotIds = older
            .where((m) => m.isBot && m.id != null)
            .map((m) => m.id!)
            .toList();
        final olderTxs =
            await _repository.getTransactionsForBotMessageIds(olderBotIds);
        _transactionsByBotMessage = {
          ..._transactionsByBotMessage,
          ...olderTxs,
        };
        _messages = [...older, ..._messages];
      }
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> refreshChatTransactions() async {
    final loadedBotIds = _messages
        .where((m) => m.isBot && m.id != null)
        .map((m) => m.id!)
        .toList();
    if (_messages.isEmpty) {
      await loadInitial();
      return;
    }
    _transactionsByBotMessage =
        await _repository.getTransactionsForBotMessageIds(loadedBotIds);
    notifyListeners();
  }

  Future<SendMessageOutcome> sendMessage(
    String rawInput, {
    DateTime? now,
  }) async {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty || _isSending) return const SendMessageOutcome();

    _isSending = true;
    notifyListeners();

    try {
      final currentTime = now ?? DateTime.now();

      final userMsg = await _repository.insertChatMessage(
        ChatMessage(
          sender: 'user',
          messageType: 'text',
          textContent: trimmed,
          createdAt: currentTime,
        ),
      );

      final reply = await _engine.processInput(trimmed, now: currentTime);

      if (reply.messageType == 'undo' && reply.transactions.isNotEmpty) {
        final targetId = reply.transactions.first.id;
        if (targetId != null) {
          await _repository.deleteTransaction(targetId);
          _transientSuggestions.remove(targetId);
        }
        final botMsg = await _repository.insertChatMessage(
          ChatMessage(
            sender: 'bot',
            messageType: 'summary',
            textContent: reply.botText,
            createdAt: currentTime.add(const Duration(milliseconds: 5)),
          ),
        );
        _messages = [..._messages, userMsg, botMsg];
        final loadedBotIds = _messages
            .where((m) => m.isBot && m.id != null)
            .map((m) => m.id!)
            .toList();
        _transactionsByBotMessage =
            await _repository.getTransactionsForBotMessageIds(loadedBotIds);
        await _onDataMutated();
        return const SendMessageOutcome();
      }

      final createdIds = <int>[];
      final savedTxs = <TransactionItem>[];
      final checkedCategories = <String>{};
      final budgetAlerts = <BudgetAlert>[];

      final botMsg = await _repository.insertChatMessage(
        ChatMessage(
          sender: 'bot',
          messageType: reply.messageType,
          textContent: reply.botText,
          createdAt: currentTime.add(const Duration(milliseconds: 5)),
        ),
      );

      for (final draft in reply.transactions) {
        final saved = await _repository.insertTransaction(
          draft.copyWith(
            userMessageId: userMsg.id,
            botMessageId: botMsg.id,
          ),
        );
        if (saved.id != null) {
          createdIds.add(saved.id!);
          if (draft.suggestedCategories.isNotEmpty) {
            _transientSuggestions[saved.id!] = draft.suggestedCategories;
          }
        }
        savedTxs.add(
          saved.copyWith(suggestedCategories: draft.suggestedCategories),
        );

        if (saved.type == TransactionTypes.expense &&
            !checkedCategories.contains(saved.category)) {
          checkedCategories.add(saved.category);
          final budget = await _repository.getBudgetForCategory(
            saved.category,
            saved.transactionDate,
          );
          if (budget != null && (budget.isWarning || budget.isExceeded)) {
            budgetAlerts.add(
              BudgetAlert(
                category: budget.category,
                spentAmount: budget.spentAmount,
                monthlyLimit: budget.monthlyLimit,
                isExceeded: budget.isExceeded,
              ),
            );
          }
        }
      }

      var finalBotMsg = botMsg;
      if (budgetAlerts.isNotEmpty && botMsg.id != null) {
        final alertLines = budgetAlerts.map((a) {
          final prefix = a.isExceeded
              ? 'Melebihi anggaran!'
              : 'Anggaran hampir habis:';
          return '$prefix ${a.category} ${a.percentage}% '
              '(${RupiahFormatter.format(a.spentAmount)} / '
              '${RupiahFormatter.format(a.monthlyLimit)})';
        }).join('\n');
        final enrichedText = '${reply.botText}\n\n$alertLines';
        finalBotMsg = botMsg.copyWith(textContent: enrichedText);
        await _repository.updateChatMessageText(botMsg.id!, enrichedText);
      }

      _messages = [..._messages, userMsg, finalBotMsg];
      if (botMsg.id != null && savedTxs.isNotEmpty) {
        _transactionsByBotMessage = {
          ..._transactionsByBotMessage,
          botMsg.id!: savedTxs,
        };
      }

      await _onDataMutated();
      return SendMessageOutcome(
        createdTransactionIds: createdIds,
        budgetAlerts: budgetAlerts,
      );
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  /// Seamless Android Share Sheet handler for QRIS / bank receipts (image OCR or text).
  Future<SendMessageOutcome> handleSharedReceipt(
    Map<String, dynamic> payload, {
    DateTime? now,
  }) async {
    final kind = (payload['kind'] as String?) ?? 'text';
    final text = ((payload['text'] as String?) ?? '').trim();
    final error = (payload['error'] as String?)?.trim();
    final currentTime = now ?? DateTime.now();

    if (kind == 'ocr_error' || text.isEmpty) {
      final botMsg = await _repository.insertChatMessage(
        ChatMessage(
          sender: 'bot',
          messageType: 'help',
          textContent: error ??
              'Struk tidak terbaca. Coba ketik nominalnya langsung di chat ya (mis. "kopi 15rb").',
          createdAt: currentTime,
        ),
      );
      _messages = [..._messages, botMsg];
      notifyListeners();
      return const SendMessageOutcome();
    }

    final receipt = QrisReceiptParser.parse(text);
    if (receipt == null) {
      // If user shared plain text like "kopi 15rb", process via normal chat engine
      if (kind == 'text') {
        return sendMessage(text, now: currentTime);
      }
      final botMsg = await _repository.insertChatMessage(
        ChatMessage(
          sender: 'bot',
          messageType: 'help',
          textContent:
              'Struk berhasil dipindai, tapi nominal total belum ditemukan.\n'
              'Silakan ketik transaksi singkat langsung di chat ya.',
          createdAt: currentTime,
        ),
      );
      _messages = [..._messages, botMsg];
      notifyListeners();
      return const SendMessageOutcome();
    }

    _isSending = true;
    notifyListeners();
    try {
      final userMsg = await _repository.insertChatMessage(
        ChatMessage(
          sender: 'user',
          messageType: 'text',
          textContent:
              'Struk dibagikan · ${receipt.displayNote} (${RupiahFormatter.format(receipt.amount)})',
          createdAt: currentTime,
        ),
      );

      final normalized = receipt.normalizedForNlp;
      String txType = receipt.isIncome
          ? TransactionTypes.income
          : TransactionTypes.expense;
      String category =
          receipt.isIncome ? AppCategories.income : AppCategories.other;
      double typeConf = 1.0;
      double catConf = 0.0;
      bool needsReview = false;
      String source = PredictionSources.qrisShare;
      List<String> suggestions = const [];

      final dictHit = await _repository.findBestDictionaryMatch(normalized);
      if (dictHit != null && TransactionTypes.all.contains(dictHit.type)) {
        txType = dictHit.type;
        category = dictHit.category;
        catConf = 1.0;
        source = PredictionSources.userDictionary;
        if (dictHit.id != null) {
          await _repository.incrementDictionaryUsage(dictHit.id!);
        }
      } else if (!receipt.isIncome) {
        final clf = await _engine.getClassifier();
        final mlRes = clf.classify(normalized);
        category = mlRes.category == AppCategories.income
            ? AppCategories.other
            : mlRes.category;
        catConf = mlRes.categoryConfidence;
        needsReview = mlRes.needsReview;
        suggestions = mlRes.topCategorySuggestions;
      } else {
        catConf = 1.0;
      }

      var botText = receipt.sourceApp != null
          ? 'Struk ${receipt.sourceApp} otomatis tercatat:'
          : 'Struk QRIS otomatis tercatat:';

      final botMsg = await _repository.insertChatMessage(
        ChatMessage(
          sender: 'bot',
          messageType: 'transaction_card',
          textContent: botText,
          createdAt: currentTime.add(const Duration(milliseconds: 5)),
        ),
      );

      final saved = await _repository.insertTransaction(
        TransactionItem(
          userMessageId: userMsg.id,
          botMessageId: botMsg.id,
          rawText: '${receipt.displayNote} ${receipt.amount}',
          normalizedText: normalized,
          note: receipt.displayNote,
          type: txType,
          category: category,
          amount: receipt.amount,
          transactionDate: currentTime,
          predictionSource: source,
          typeConfidence: typeConf,
          categoryConfidence: catConf,
          needsReview: needsReview,
          createdAt: currentTime,
          updatedAt: currentTime,
          suggestedCategories: suggestions,
        ),
      );

      final createdIds = <int>[];
      if (saved.id != null) {
        createdIds.add(saved.id!);
        if (suggestions.isNotEmpty) {
          _transientSuggestions[saved.id!] = suggestions;
        }
      }

      // Check monthly budget alert
      final budgetAlerts = <BudgetAlert>[];
      var finalBotMsg = botMsg;
      if (saved.type == TransactionTypes.expense) {
        final budget = await _repository.getBudgetForCategory(
          saved.category,
          saved.transactionDate,
        );
        if (budget != null && (budget.isWarning || budget.isExceeded)) {
          final alert = BudgetAlert(
            category: budget.category,
            spentAmount: budget.spentAmount,
            monthlyLimit: budget.monthlyLimit,
            isExceeded: budget.isExceeded,
          );
          budgetAlerts.add(alert);
          final prefix = alert.isExceeded
              ? 'Melebihi anggaran!'
              : 'Anggaran hampir habis:';
          final enriched =
              '$botText\n\n$prefix ${alert.category} ${alert.percentage}% '
              '(${RupiahFormatter.format(alert.spentAmount)} / '
              '${RupiahFormatter.format(alert.monthlyLimit)})';
          finalBotMsg = botMsg.copyWith(textContent: enriched);
          if (botMsg.id != null) {
            await _repository.updateChatMessageText(botMsg.id!, enriched);
          }
        }
      }

      _messages = [..._messages, userMsg, finalBotMsg];
      if (botMsg.id != null) {
        _transactionsByBotMessage = {
          ..._transactionsByBotMessage,
          botMsg.id!: [saved.copyWith(suggestedCategories: suggestions)],
        };
      }

      await _onDataMutated();
      return SendMessageOutcome(
        createdTransactionIds: createdIds,
        budgetAlerts: budgetAlerts,
      );
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  Future<void> confirmRecurringRule(
    RecurringRule rule, {
    DateTime? now,
  }) async {
    final ref = now ?? DateTime.now();
    final botMsg = await _repository.insertChatMessage(
      ChatMessage(
        sender: 'bot',
        messageType: 'transaction_card',
        textContent: 'Jadwal rutin dicatat: ${rule.title}',
        createdAt: ref,
      ),
    );

    final tx = await _repository.insertTransaction(
      TransactionItem(
        botMessageId: botMsg.id,
        rawText: '${rule.title} ${rule.amount}',
        normalizedText: TextNormalizer.normalizePhrase(rule.title),
        note: rule.title,
        type: rule.type,
        category: rule.category,
        amount: rule.amount,
        transactionDate: ref,
        predictionSource: PredictionSources.recurring,
        typeConfidence: 1.0,
        categoryConfidence: 1.0,
        needsReview: false,
        createdAt: ref,
        updatedAt: ref,
      ),
    );

    final todayMidnight = DateTime(ref.year, ref.month, ref.day);
    var nextDue = rule.computeNextDueDate(rule.nextDueDate);
    while (!nextDue.isAfter(todayMidnight)) {
      nextDue = rule.computeNextDueDate(nextDue);
    }
    await _repository.updateRecurringRule(
      rule.copyWith(nextDueDate: nextDue, updatedAt: ref),
    );

    _messages = [..._messages, botMsg];
    if (botMsg.id != null) {
      _transactionsByBotMessage = {
        ..._transactionsByBotMessage,
        botMsg.id!: [tx],
      };
    }
    await _onDataMutated();
    notifyListeners();
  }

  Future<void> undoTransactionIds(List<int> ids) async {
    for (final id in ids) {
      await _repository.deleteTransaction(id);
      _transientSuggestions.remove(id);
    }
    await refreshChatTransactions();
    await _onDataMutated();
  }

  Future<String?> quickCorrectCategory(
    TransactionItem tx,
    String newCategory,
  ) async {
    final newType = newCategory == AppCategories.income
        ? TransactionTypes.income
        : TransactionTypes.expense;

    final updated = tx.copyWith(
      type: newType,
      category: newCategory,
      clearSavingsGoal: true,
      predictionSource: PredictionSources.userCorrected,
      typeConfidence: 1.0,
      categoryConfidence: 1.0,
      needsReview: false,
      updatedAt: DateTime.now(),
    );

    await updateTransaction(updated, learnToDictionary: true);
    return tx.normalizedText.isNotEmpty
        ? 'Dipahami! "${tx.normalizedText}" kini diingat sebagai $newType · $newCategory.'
        : 'Kategori diperbarui ke $newCategory.';
  }

  Future<void> updateTransaction(
    TransactionItem updated, {
    bool learnToDictionary = false,
  }) async {
    await _repository.updateTransaction(updated);

    if (learnToDictionary && updated.normalizedText.trim().isNotEmpty) {
      await _repository.upsertDictionaryEntry(
        phrase: updated.normalizedText.trim(),
        type: updated.type,
        category: updated.category,
      );
    }

    if (updated.id != null && !updated.needsReview) {
      _transientSuggestions.remove(updated.id);
    }

    await refreshChatTransactions();
    await _onDataMutated();
  }

  Future<void> deleteTransaction(int transactionId) async {
    await _repository.deleteTransaction(transactionId);
    _transientSuggestions.remove(transactionId);
    await refreshChatTransactions();
    await _onDataMutated();
  }

  Future<void> clearChatHistory() async {
    await _repository.clearChatHistory();
    _transientSuggestions.clear();
    _messages = const [];
    _transactionsByBotMessage = {};
    _hasMoreOlder = false;
    notifyListeners();
    await _onDataMutated();
  }

  Future<void> resetAllData() async {
    await _repository.resetAllData();
    _transientSuggestions.clear();
    _messages = const [];
    _transactionsByBotMessage = {};
    _hasMoreOlder = false;
    notifyListeners();
    await _onDataMutated();
  }
}
