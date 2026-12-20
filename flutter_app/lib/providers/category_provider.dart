import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../data/sakuchat_repository.dart';
import '../domain/models.dart';

class CategoryProvider extends ChangeNotifier {
  final SakuChatRepository _repository;
  List<CustomCategory> _customCategories = const [];

  CategoryProvider(this._repository);

  List<CustomCategory> get customCategories => _customCategories;

  Future<void> refresh() async {
    _customCategories = await _repository.getAllCustomCategories();
    notifyListeners();
  }

  List<String> categoriesForType(String type) {
    final extras = _customCategories
        .where((c) => c.type == type)
        .map((c) => c.name)
        .toList();
    return AppCategories.forType(type, extraCustom: extras);
  }

  List<String> allExpenseCategories() =>
      categoriesForType(TransactionTypes.expense);

  CustomCategory? findByName(String name) {
    for (final c in _customCategories) {
      if (c.name == name) return c;
    }
    return null;
  }

  IconData iconFor(String categoryName) {
    final custom = findByName(categoryName);
    return AppCategories.iconFor(
      categoryName,
      customIconKey: custom?.iconKey,
    );
  }

  Color colorFor(String categoryName) {
    final custom = findByName(categoryName);
    return AppCategories.colorFor(
      categoryName,
      customColorHex: custom?.colorHex,
    );
  }

  Future<void> createCategory({
    required String name,
    required String type,
    required String iconKey,
    required String colorHex,
  }) async {
    await _repository.insertCustomCategory(
      CustomCategory(
        name: name.trim(),
        type: type,
        iconKey: iconKey,
        colorHex: colorHex,
        createdAt: DateTime.now(),
      ),
    );
    await refresh();
  }

  Future<void> updateCategory(CustomCategory category) async {
    await _repository.updateCustomCategory(category);
    await refresh();
  }

  Future<void> deleteCategory(int id) async {
    await _repository.deleteCustomCategory(id);
    await refresh();
  }
}
