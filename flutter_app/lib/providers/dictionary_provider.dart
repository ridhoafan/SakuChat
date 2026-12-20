import 'package:flutter/foundation.dart';

import '../data/sakuchat_repository.dart';
import '../domain/models.dart';
import '../nlp/text_normalizer.dart';

class DictionaryProvider extends ChangeNotifier {
  final SakuChatRepository _repository;

  List<DictionaryEntry> _entries = const [];
  bool _isLoading = false;

  DictionaryProvider(this._repository);

  List<DictionaryEntry> get entries => _entries;
  bool get isLoading => _isLoading;

  Future<void> refresh() async {
    _isLoading = true;
    notifyListeners();
    try {
      _entries = await _repository.getAllDictionaryEntries();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<DictionaryEntry> upsertRule({
    required String phrase,
    required String type,
    required String category,
    int? savingsGoalId,
  }) async {
    final normalized = TextNormalizer.normalizePhrase(phrase);
    final entry = await _repository.upsertDictionaryEntry(
      phrase: normalized,
      type: type,
      category: category,
      savingsGoalId: savingsGoalId,
    );
    await refresh();
    return entry;
  }

  Future<void> updateRule(DictionaryEntry entry) async {
    final updated = entry.copyWith(
      phrase: TextNormalizer.normalizePhrase(entry.phrase),
      updatedAt: DateTime.now(),
    );
    await _repository.updateDictionaryEntry(updated);
    await refresh();
  }

  Future<void> deleteRule(int id) async {
    await _repository.deleteDictionaryEntry(id);
    await refresh();
  }
}
