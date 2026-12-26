import 'package:flutter/material.dart';

class TransactionTypes {
  static const String expense = 'Pengeluaran';
  static const String income = 'Pemasukan';

  static const List<String> all = [
    expense,
    income,
  ];

  static Color colorFor(String type) {
    switch (type) {
      case income:
        return const Color(0xFF059669);
      case expense:
      default:
        return const Color(0xFFE11D48);
    }
  }

  static Color softBgFor(
    String type, {
    Brightness brightness = Brightness.light,
  }) {
    final isDark = brightness == Brightness.dark;
    switch (type) {
      case income:
        return isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5);
      case expense:
      default:
        return isDark ? const Color(0xFF881337) : const Color(0xFFFFF1F2);
    }
  }

  static IconData iconFor(String type) {
    switch (type) {
      case income:
        return Icons.south_west_rounded;
      case expense:
      default:
        return Icons.north_east_rounded;
    }
  }
}

class CustomCategoryIcons {
  static const Map<String, IconData> options = {
    'tag': Icons.label_rounded,
    'coffee': Icons.coffee_rounded,
    'pets': Icons.pets_rounded,
    'fitness': Icons.fitness_center_rounded,
    'flight': Icons.flight_rounded,
    'child': Icons.child_care_rounded,
    'work': Icons.work_rounded,
    'gift': Icons.card_giftcard_rounded,
    'music': Icons.music_note_rounded,
    'car': Icons.directions_car_rounded,
    'home': Icons.home_rounded,
    'game': Icons.sports_esports_rounded,
    'book': Icons.menu_book_rounded,
    'star': Icons.star_rounded,
  };

  static IconData fromKey(String key) => options[key] ?? Icons.label_rounded;
}

class AppCategories {
  static const String food = 'Makanan & Minuman';
  static const String transport = 'Transportasi';
  static const String shopping = 'Belanja';
  static const String bills = 'Tagihan';
  static const String entertainment = 'Hiburan';
  static const String health = 'Kesehatan';
  static const String education = 'Pendidikan';
  static const String other = 'Lainnya';
  static const String income = 'Pemasukan';

  static const List<String> expenseCategories = [
    food,
    transport,
    shopping,
    bills,
    entertainment,
    health,
    education,
    other,
  ];

  static const List<String> incomeCategories = [income];

  static const List<String> all = [
    food,
    transport,
    shopping,
    bills,
    entertainment,
    health,
    education,
    other,
    income,
  ];

  static List<String> forType(
    String type, {
    List<String> extraCustom = const [],
  }) {
    switch (type) {
      case TransactionTypes.income:
        return [...incomeCategories, ...extraCustom];
      case TransactionTypes.expense:
      default:
        return [...expenseCategories, ...extraCustom];
    }
  }

  static String defaultCategoryForType(String type) {
    switch (type) {
      case TransactionTypes.income:
        return income;
      case TransactionTypes.expense:
      default:
        return other;
    }
  }

  static IconData iconFor(String category, {String? customIconKey}) {
    if (customIconKey != null && customIconKey.isNotEmpty) {
      return CustomCategoryIcons.fromKey(customIconKey);
    }
    switch (category) {
      case food:
        return Icons.restaurant_rounded;
      case transport:
        return Icons.directions_car_rounded;
      case shopping:
        return Icons.shopping_bag_rounded;
      case bills:
        return Icons.receipt_long_rounded;
      case entertainment:
        return Icons.movie_rounded;
      case health:
        return Icons.medical_services_rounded;
      case education:
        return Icons.school_rounded;
      case income:
        return Icons.account_balance_wallet_rounded;
      case other:
        return Icons.category_rounded;
      default:
        return Icons.label_rounded;
    }
  }

  static Color colorFor(String category, {String? customColorHex}) {
    if (customColorHex != null && customColorHex.isNotEmpty) {
      return GoalColors.fromHex(customColorHex);
    }
    switch (category) {
      case food:
        return const Color(0xFFF97316);
      case transport:
        return const Color(0xFF3B82F6);
      case shopping:
        return const Color(0xFFEC4899);
      case bills:
        return const Color(0xFF8B5CF6);
      case entertainment:
        return const Color(0xFFEAB308);
      case health:
        return const Color(0xFFEF4444);
      case education:
        return const Color(0xFF6366F1);
      case income:
        return const Color(0xFF059669);
      case other:
      default:
        return const Color(0xFF64748B);
    }
  }
}

class PredictionSources {
  static const String userDictionary = 'user_dictionary';
  static const String mlModel = 'ml_model';
  static const String ruleOverride = 'rule_override';
  static const String userCorrected = 'user_corrected';
  static const String recurring = 'recurring';
  static const String qrisShare = 'qris_share';

  static String labelFor(String source) {
    switch (source) {
      case userDictionary:
        return 'Kamus Anda';
      case userCorrected:
        return 'Dikoreksi';
      case ruleOverride:
        return 'Aturan Cerdas';
      case recurring:
        return 'Rutin';
      case qrisShare:
        return 'Struk QRIS';
      case mlModel:
      default:
        return 'AI Offline';
    }
  }
}

class GoalColors {
  static const List<String> hexOptions = [
    '#0284C7',
    '#0D9488',
    '#059669',
    '#4F46E5',
    '#7C3AED',
    '#EA580C',
    '#E11D48',
  ];

  static Color fromHex(String hex) {
    final cleaned = hex.replaceAll('#', '').trim();
    if (cleaned.length == 6) {
      return Color(int.parse('FF$cleaned', radix: 16));
    }
    if (cleaned.length == 8) {
      return Color(int.parse(cleaned, radix: 16));
    }
    return const Color(0xFF0284C7);
  }
}
