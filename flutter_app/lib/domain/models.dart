class ChatMessage {
  final int? id;
  final String sender; // 'user' | 'bot'
  final String messageType; // 'text' | 'transaction_card' | 'summary' | 'help' | 'undo'
  final String textContent;
  final String? metadataJson;
  final DateTime createdAt;

  const ChatMessage({
    this.id,
    required this.sender,
    required this.messageType,
    required this.textContent,
    this.metadataJson,
    required this.createdAt,
  });

  bool get isUser => sender == 'user';
  bool get isBot => sender == 'bot';

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'sender': sender,
        'message_type': messageType,
        'text_content': textContent,
        'metadata_json': metadataJson,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory ChatMessage.fromMap(Map<String, Object?> map) => ChatMessage(
        id: map['id'] as int?,
        sender: map['sender'] as String,
        messageType: map['message_type'] as String,
        textContent: map['text_content'] as String,
        metadataJson: map['metadata_json'] as String?,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      );

  ChatMessage copyWith({
    int? id,
    String? sender,
    String? messageType,
    String? textContent,
    String? metadataJson,
    DateTime? createdAt,
  }) =>
      ChatMessage(
        id: id ?? this.id,
        sender: sender ?? this.sender,
        messageType: messageType ?? this.messageType,
        textContent: textContent ?? this.textContent,
        metadataJson: metadataJson ?? this.metadataJson,
        createdAt: createdAt ?? this.createdAt,
      );
}

class SavingsGoal {
  final int? id;
  final String name;
  final String normalizedName;
  final int targetAmount;
  final String icon;
  final String colorHex;
  final DateTime? deadline;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int currentSaved;

  const SavingsGoal({
    this.id,
    required this.name,
    required this.normalizedName,
    required this.targetAmount,
    required this.icon,
    required this.colorHex,
    this.deadline,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
    this.currentSaved = 0,
  });

  double get progress {
    if (targetAmount <= 0) return 0;
    return (currentSaved / targetAmount).clamp(0.0, 1.0);
  }

  int get remainingAmount {
    final rem = targetAmount - currentSaved;
    return rem > 0 ? rem : 0;
  }

  bool get isCompleted => targetAmount > 0 && currentSaved >= targetAmount;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'normalized_name': normalizedName,
        'target_amount': targetAmount,
        'icon': icon,
        'color_hex': colorHex,
        'deadline': deadline?.millisecondsSinceEpoch,
        'is_archived': isArchived ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory SavingsGoal.fromMap(
    Map<String, Object?> map, {
    int currentSaved = 0,
  }) =>
      SavingsGoal(
        id: map['id'] as int?,
        name: map['name'] as String,
        normalizedName: map['normalized_name'] as String,
        targetAmount: map['target_amount'] as int,
        icon: map['icon'] as String,
        colorHex: map['color_hex'] as String,
        deadline: map['deadline'] != null
            ? DateTime.fromMillisecondsSinceEpoch(map['deadline'] as int)
            : null,
        isArchived: (map['is_archived'] as int? ?? 0) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
        currentSaved: (map['current_saved'] as int?) ?? currentSaved,
      );

  SavingsGoal copyWith({
    int? id,
    String? name,
    String? normalizedName,
    int? targetAmount,
    String? icon,
    String? colorHex,
    DateTime? deadline,
    bool clearDeadline = false,
    bool? isArchived,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? currentSaved,
  }) =>
      SavingsGoal(
        id: id ?? this.id,
        name: name ?? this.name,
        normalizedName: normalizedName ?? this.normalizedName,
        targetAmount: targetAmount ?? this.targetAmount,
        icon: icon ?? this.icon,
        colorHex: colorHex ?? this.colorHex,
        deadline: clearDeadline ? null : (deadline ?? this.deadline),
        isArchived: isArchived ?? this.isArchived,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        currentSaved: currentSaved ?? this.currentSaved,
      );
}

class TransactionItem {
  final int? id;
  final int? userMessageId;
  final int? botMessageId;
  final String rawText;
  final String normalizedText;
  final String note;
  final String type; // 'Pengeluaran' | 'Pemasukan' | 'Tabungan' | 'Tarik Tabungan'
  final String category;
  final int amount;
  final int? savingsGoalId;
  final DateTime transactionDate;
  final String predictionSource;
  final double typeConfidence;
  final double categoryConfidence;
  final bool needsReview;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Optional transient top-3 suggestions for quick-chip UI (not stored in SQLite)
  final List<String> suggestedCategories;

  const TransactionItem({
    this.id,
    this.userMessageId,
    this.botMessageId,
    required this.rawText,
    required this.normalizedText,
    required this.note,
    required this.type,
    required this.category,
    required this.amount,
    this.savingsGoalId,
    required this.transactionDate,
    required this.predictionSource,
    required this.typeConfidence,
    required this.categoryConfidence,
    required this.needsReview,
    required this.createdAt,
    required this.updatedAt,
    this.suggestedCategories = const [],
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_message_id': userMessageId,
        'bot_message_id': botMessageId,
        'raw_text': rawText,
        'normalized_text': normalizedText,
        'note': note,
        'type': type,
        'category': category,
        'amount': amount,
        'savings_goal_id': savingsGoalId,
        'transaction_date': transactionDate.millisecondsSinceEpoch,
        'prediction_source': predictionSource,
        'type_confidence': typeConfidence,
        'category_confidence': categoryConfidence,
        'needs_review': needsReview ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory TransactionItem.fromMap(Map<String, Object?> map) => TransactionItem(
        id: map['id'] as int?,
        userMessageId: map['user_message_id'] as int?,
        botMessageId: map['bot_message_id'] as int?,
        rawText: map['raw_text'] as String,
        normalizedText: map['normalized_text'] as String,
        note: map['note'] as String,
        type: map['type'] as String,
        category: map['category'] as String,
        amount: map['amount'] as int,
        savingsGoalId: map['savings_goal_id'] as int?,
        transactionDate:
            DateTime.fromMillisecondsSinceEpoch(map['transaction_date'] as int),
        predictionSource: map['prediction_source'] as String,
        typeConfidence: (map['type_confidence'] as num).toDouble(),
        categoryConfidence: (map['category_confidence'] as num).toDouble(),
        needsReview: (map['needs_review'] as int? ?? 0) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
      );

  TransactionItem copyWith({
    int? id,
    int? userMessageId,
    int? botMessageId,
    String? rawText,
    String? normalizedText,
    String? note,
    String? type,
    String? category,
    int? amount,
    int? savingsGoalId,
    bool clearSavingsGoal = false,
    DateTime? transactionDate,
    String? predictionSource,
    double? typeConfidence,
    double? categoryConfidence,
    bool? needsReview,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<String>? suggestedCategories,
  }) =>
      TransactionItem(
        id: id ?? this.id,
        userMessageId: userMessageId ?? this.userMessageId,
        botMessageId: botMessageId ?? this.botMessageId,
        rawText: rawText ?? this.rawText,
        normalizedText: normalizedText ?? this.normalizedText,
        note: note ?? this.note,
        type: type ?? this.type,
        category: category ?? this.category,
        amount: amount ?? this.amount,
        savingsGoalId:
            clearSavingsGoal ? null : (savingsGoalId ?? this.savingsGoalId),
        transactionDate: transactionDate ?? this.transactionDate,
        predictionSource: predictionSource ?? this.predictionSource,
        typeConfidence: typeConfidence ?? this.typeConfidence,
        categoryConfidence: categoryConfidence ?? this.categoryConfidence,
        needsReview: needsReview ?? this.needsReview,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        suggestedCategories: suggestedCategories ?? this.suggestedCategories,
      );
}

class DictionaryEntry {
  final int? id;
  final String phrase;
  final String type;
  final String category;
  final int? savingsGoalId;
  final int usageCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  const DictionaryEntry({
    this.id,
    required this.phrase,
    required this.type,
    required this.category,
    this.savingsGoalId,
    this.usageCount = 1,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'phrase': phrase,
        'type': type,
        'category': category,
        'savings_goal_id': savingsGoalId,
        'usage_count': usageCount,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory DictionaryEntry.fromMap(Map<String, Object?> map) => DictionaryEntry(
        id: map['id'] as int?,
        phrase: map['phrase'] as String,
        type: map['type'] as String,
        category: map['category'] as String,
        savingsGoalId: map['savings_goal_id'] as int?,
        usageCount: map['usage_count'] as int? ?? 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
      );

  DictionaryEntry copyWith({
    int? id,
    String? phrase,
    String? type,
    String? category,
    int? savingsGoalId,
    bool clearSavingsGoal = false,
    int? usageCount,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      DictionaryEntry(
        id: id ?? this.id,
        phrase: phrase ?? this.phrase,
        type: type ?? this.type,
        category: category ?? this.category,
        savingsGoalId:
            clearSavingsGoal ? null : (savingsGoalId ?? this.savingsGoalId),
        usageCount: usageCount ?? this.usageCount,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

class BalanceSummary {
  final int totalIncome;
  final int totalExpense;

  const BalanceSummary({
    required this.totalIncome,
    required this.totalExpense,
  });

  static const BalanceSummary zero = BalanceSummary(
    totalIncome: 0,
    totalExpense: 0,
  );

  /// Total Duit = Pemasukan - Pengeluaran
  int get availableBalance => totalIncome - totalExpense;
}

class CategoryBreakdown {
  final String category;
  final int totalAmount;
  final int count;
  final double percentage;

  const CategoryBreakdown({
    required this.category,
    required this.totalAmount,
    required this.count,
    required this.percentage,
  });
}

class BudgetRule {
  final int? id;
  final String category;
  final int monthlyLimit;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int spentAmount;

  const BudgetRule({
    this.id,
    required this.category,
    required this.monthlyLimit,
    required this.createdAt,
    required this.updatedAt,
    this.spentAmount = 0,
  });

  double get ratio =>
      monthlyLimit > 0 ? spentAmount / monthlyLimit : 0.0;

  double get clampedProgress => ratio.clamp(0.0, 1.0);

  bool get isWarning => ratio >= 0.8 && ratio < 1.0;

  bool get isExceeded => ratio >= 1.0;

  int get remainingAmount => monthlyLimit - spentAmount;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'category': category,
        'monthly_limit': monthlyLimit,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory BudgetRule.fromMap(
    Map<String, Object?> map, {
    int spentAmount = 0,
  }) =>
      BudgetRule(
        id: map['id'] as int?,
        category: map['category'] as String,
        monthlyLimit: map['monthly_limit'] as int,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
        spentAmount: spentAmount,
      );

  BudgetRule copyWith({
    int? id,
    String? category,
    int? monthlyLimit,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? spentAmount,
  }) =>
      BudgetRule(
        id: id ?? this.id,
        category: category ?? this.category,
        monthlyLimit: monthlyLimit ?? this.monthlyLimit,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        spentAmount: spentAmount ?? this.spentAmount,
      );
}

class BudgetAlert {
  final String category;
  final int spentAmount;
  final int monthlyLimit;
  final bool isExceeded;

  const BudgetAlert({
    required this.category,
    required this.spentAmount,
    required this.monthlyLimit,
    required this.isExceeded,
  });

  int get percentage =>
      monthlyLimit > 0 ? ((spentAmount / monthlyLimit) * 100).round() : 0;
}

class RecurringRule {
  final int? id;
  final String title;
  final String type; // 'Pengeluaran' | 'Pemasukan' | 'Tabungan'
  final String category;
  final int amount;
  final int? savingsGoalId;
  final String frequency; // 'daily' | 'weekly' | 'monthly'
  final int dayOfPeriod; // 1-7 for weekly, 1-28 for monthly
  final DateTime nextDueDate;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const RecurringRule({
    this.id,
    required this.title,
    required this.type,
    required this.category,
    required this.amount,
    this.savingsGoalId,
    required this.frequency,
    required this.dayOfPeriod,
    required this.nextDueDate,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  String get frequencyLabel {
    switch (frequency) {
      case 'daily':
        return 'Harian';
      case 'weekly':
        return 'Mingguan';
      case 'monthly':
      default:
        return 'Bulanan (tgl $dayOfPeriod)';
    }
  }

  /// Calculates the next due date strictly after [fromDate] (normalized to midnight).
  DateTime computeNextDueDate(DateTime fromDate) {
    final base = DateTime(fromDate.year, fromDate.month, fromDate.day);
    switch (frequency) {
      case 'daily':
        return base.add(const Duration(days: 1));
      case 'weekly':
        return base.add(const Duration(days: 7));
      case 'monthly':
      default:
        final nextMonth = base.month == 12 ? 1 : base.month + 1;
        final nextYear = base.month == 12 ? base.year + 1 : base.year;
        final maxDay = DateTime(nextYear, nextMonth + 1, 0).day;
        final safeDay = dayOfPeriod.clamp(1, maxDay);
        return DateTime(nextYear, nextMonth, safeDay);
    }
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'title': title,
        'type': type,
        'category': category,
        'amount': amount,
        'savings_goal_id': savingsGoalId,
        'frequency': frequency,
        'day_of_period': dayOfPeriod,
        'next_due_date': nextDueDate.millisecondsSinceEpoch,
        'is_active': isActive ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory RecurringRule.fromMap(Map<String, Object?> map) => RecurringRule(
        id: map['id'] as int?,
        title: map['title'] as String,
        type: map['type'] as String,
        category: map['category'] as String,
        amount: map['amount'] as int,
        savingsGoalId: map['savings_goal_id'] as int?,
        frequency: map['frequency'] as String,
        dayOfPeriod: map['day_of_period'] as int? ?? 1,
        nextDueDate:
            DateTime.fromMillisecondsSinceEpoch(map['next_due_date'] as int),
        isActive: (map['is_active'] as int? ?? 1) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
      );

  RecurringRule copyWith({
    int? id,
    String? title,
    String? type,
    String? category,
    int? amount,
    int? savingsGoalId,
    bool clearSavingsGoal = false,
    String? frequency,
    int? dayOfPeriod,
    DateTime? nextDueDate,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      RecurringRule(
        id: id ?? this.id,
        title: title ?? this.title,
        type: type ?? this.type,
        category: category ?? this.category,
        amount: amount ?? this.amount,
        savingsGoalId:
            clearSavingsGoal ? null : (savingsGoalId ?? this.savingsGoalId),
        frequency: frequency ?? this.frequency,
        dayOfPeriod: dayOfPeriod ?? this.dayOfPeriod,
        nextDueDate: nextDueDate ?? this.nextDueDate,
        isActive: isActive ?? this.isActive,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

class CustomCategory {
  final int? id;
  final String name;
  final String type; // 'Pengeluaran' | 'Pemasukan'
  final String iconKey;
  final String colorHex;
  final DateTime createdAt;

  const CustomCategory({
    this.id,
    required this.name,
    required this.type,
    required this.iconKey,
    required this.colorHex,
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'type': type,
        'icon_key': iconKey,
        'color_hex': colorHex,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory CustomCategory.fromMap(Map<String, Object?> map) => CustomCategory(
        id: map['id'] as int?,
        name: map['name'] as String,
        type: map['type'] as String,
        iconKey: map['icon_key'] as String? ?? 'tag',
        colorHex: map['color_hex'] as String? ?? '#0D9488',
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      );

  CustomCategory copyWith({
    int? id,
    String? name,
    String? type,
    String? iconKey,
    String? colorHex,
    DateTime? createdAt,
  }) =>
      CustomCategory(
        id: id ?? this.id,
        name: name ?? this.name,
        type: type ?? this.type,
        iconKey: iconKey ?? this.iconKey,
        colorHex: colorHex ?? this.colorHex,
        createdAt: createdAt ?? this.createdAt,
      );
}

class MonthlyTrendPoint {
  final DateTime month;
  final int income;
  final int expense;

  const MonthlyTrendPoint({
    required this.month,
    required this.income,
    required this.expense,
  });
}
