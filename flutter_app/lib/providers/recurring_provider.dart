import 'package:flutter/foundation.dart';

import '../data/sakuchat_repository.dart';
import '../domain/models.dart';

class RecurringProvider extends ChangeNotifier {
  final SakuChatRepository _repository;
  List<RecurringRule> _rules = const [];
  List<RecurringRule> _dueRules = const [];

  RecurringProvider(this._repository);

  List<RecurringRule> get rules => _rules;
  List<RecurringRule> get dueRules => _dueRules;

  Future<void> refreshDueOnly({DateTime? now}) async {
    final ref = now ?? DateTime.now();
    _dueRules = await _repository.getDueRecurringRules(ref);
    notifyListeners();
  }

  Future<void> refresh({DateTime? now}) async {
    final ref = now ?? DateTime.now();
    _rules = await _repository.getAllRecurringRules();
    _dueRules = await _repository.getDueRecurringRules(ref);
    notifyListeners();
  }

  Future<RecurringRule> createRule({
    required String title,
    required String type,
    required String category,
    required int amount,
    int? savingsGoalId,
    required String frequency,
    required int dayOfPeriod,
    required DateTime nextDueDate,
  }) async {
    final now = DateTime.now();
    final inserted = await _repository.insertRecurringRule(
      RecurringRule(
        title: title.trim(),
        type: type,
        category: category,
        amount: amount,
        savingsGoalId: savingsGoalId,
        frequency: frequency,
        dayOfPeriod: dayOfPeriod,
        nextDueDate: DateTime(
          nextDueDate.year,
          nextDueDate.month,
          nextDueDate.day,
        ),
        isActive: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await refresh();
    return inserted;
  }

  Future<void> updateRule(RecurringRule rule) async {
    await _repository.updateRecurringRule(
      rule.copyWith(updatedAt: DateTime.now()),
    );
    await refresh();
  }

  Future<void> deleteRule(int id) async {
    await _repository.deleteRecurringRule(id);
    await refresh();
  }

  Future<void> skipDueRule(RecurringRule rule, {DateTime? now}) async {
    final ref = now ?? DateTime.now();
    var nextDue = rule.computeNextDueDate(rule.nextDueDate);
    // Ensure we skip past today if rule was overdue multiple periods
    final todayMidnight = DateTime(ref.year, ref.month, ref.day);
    while (!nextDue.isAfter(todayMidnight)) {
      nextDue = rule.computeNextDueDate(nextDue);
    }
    await _repository.updateRecurringRule(
      rule.copyWith(nextDueDate: nextDue, updatedAt: ref),
    );
    await refresh(now: ref);
  }
}
