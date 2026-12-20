import 'package:flutter/foundation.dart';

import '../data/sakuchat_repository.dart';
import '../domain/models.dart';

class BudgetProvider extends ChangeNotifier {
  final SakuChatRepository _repository;
  List<BudgetRule> _budgets = const [];
  DateTime _activeMonth = DateTime(DateTime.now().year, DateTime.now().month);

  BudgetProvider(this._repository);

  List<BudgetRule> get budgets => _budgets;
  DateTime get activeMonth => _activeMonth;

  Future<void> refresh({DateTime? month}) async {
    if (month != null) {
      _activeMonth = DateTime(month.year, month.month);
    }
    _budgets = await _repository.getBudgetsWithSpent(_activeMonth);
    notifyListeners();
  }

  Future<void> upsertBudget({
    required String category,
    required int monthlyLimit,
  }) async {
    await _repository.upsertBudget(
      category: category,
      monthlyLimit: monthlyLimit,
    );
    await refresh();
  }

  Future<void> deleteBudget(int id) async {
    await _repository.deleteBudget(id);
    await refresh();
  }
}
