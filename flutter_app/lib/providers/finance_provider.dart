import 'package:flutter/foundation.dart';

import '../data/sakuchat_repository.dart';
import '../domain/models.dart';

class FinanceProvider extends ChangeNotifier {
  final SakuChatRepository _repository;

  BalanceSummary _overallBalance = BalanceSummary.zero;
  BalanceSummary _currentMonthBalance = BalanceSummary.zero;
  BalanceSummary _selectedMonthBalance = BalanceSummary.zero;
  BalanceSummary _previousMonthBalance = BalanceSummary.zero;
  int _todayExpense = 0;
  List<CategoryBreakdown> _monthlyBreakdown = const [];
  List<MonthlyTrendPoint> _monthlyTrend = const [];
  List<TransactionItem> _historyTransactions = const [];

  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  String? _filterType;
  String? _filterCategory;
  String _searchQuery = '';
  bool _isLoading = false;
  bool _dashboardLoaded = false;
  bool _dashboardDirty = true;

  FinanceProvider(this._repository);

  BalanceSummary get overallBalance => _overallBalance;
  BalanceSummary get currentMonthBalance => _currentMonthBalance;
  BalanceSummary get selectedMonthBalance => _selectedMonthBalance;
  BalanceSummary get previousMonthBalance => _previousMonthBalance;
  int get todayExpense => _todayExpense;
  List<CategoryBreakdown> get monthlyBreakdown => _monthlyBreakdown;
  List<MonthlyTrendPoint> get monthlyTrend => _monthlyTrend;
  List<TransactionItem> get historyTransactions => _historyTransactions;
  DateTime get selectedMonth => _selectedMonth;
  String? get filterType => _filterType;
  String? get filterCategory => _filterCategory;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;

  int get dailyAverageExpense {
    final now = DateTime.now();
    int days;
    if (_selectedMonth.year == now.year && _selectedMonth.month == now.month) {
      days = now.day;
    } else {
      days = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0).day;
    }
    if (days <= 0) return 0;
    return (_selectedMonthBalance.totalExpense / days).round();
  }

  double? get expenseDeltaPercent {
    final prev = _previousMonthBalance.totalExpense;
    final curr = _selectedMonthBalance.totalExpense;
    if (prev <= 0) return null;
    return ((curr - prev) / prev) * 100.0;
  }

  /// Ultra-fast single SQL query for the ChatScreen Balance Strip.
  /// Marks Dashboard dirty so heavy charts/history only load lazily when opened.
  Future<void> refreshStripOnly({bool markDashboardDirty = true}) async {
    final snap = await _repository.getBalanceStripSnapshot(DateTime.now());
    _overallBalance = snap.overall;
    _currentMonthBalance = snap.month;
    _todayExpense = snap.todayExpense;
    if (markDashboardDirty) _dashboardDirty = true;
    notifyListeners();
  }

  /// Called lazily by DashboardScreen on mount so startup never pays chart/history cost.
  Future<void> ensureDashboardLoaded() async {
    if (_dashboardLoaded && !_dashboardDirty) return;
    await refreshAll();
  }

  Future<void> refreshAll() async {
    _isLoading = true;
    notifyListeners();
    try {
      final now = DateTime.now();
      final prevMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
      final snap = await _repository.getBalanceStripSnapshot(now);
      _overallBalance = snap.overall;
      _currentMonthBalance = snap.month;
      _todayExpense = snap.todayExpense;

      final isCurrentMonthSelected =
          _selectedMonth.year == now.year && _selectedMonth.month == now.month;
      _selectedMonthBalance = isCurrentMonthSelected
          ? snap.month
          : await _repository.getBalanceSummary(month: _selectedMonth);
      _previousMonthBalance =
          await _repository.getBalanceSummary(month: prevMonth);
      _monthlyBreakdown =
          await _repository.getExpenseBreakdown(month: _selectedMonth);
      _monthlyTrend =
          await _repository.getMonthlyTrend(_selectedMonth, months: 6);
      _historyTransactions = await _repository.getTransactions(
        month: _selectedMonth,
        type: _filterType,
        category: _filterCategory,
        query: _searchQuery,
      );
      _dashboardLoaded = true;
      _dashboardDirty = false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setSelectedMonth(DateTime month) async {
    _selectedMonth = DateTime(month.year, month.month);
    await refreshAll();
  }

  Future<void> previousMonth() async {
    await setSelectedMonth(
      DateTime(_selectedMonth.year, _selectedMonth.month - 1),
    );
  }

  Future<void> nextMonth() async {
    await setSelectedMonth(
      DateTime(_selectedMonth.year, _selectedMonth.month + 1),
    );
  }

  Future<void> setFilters({
    String? type,
    bool clearType = false,
    String? category,
    bool clearCategory = false,
    String? query,
  }) async {
    if (clearType) {
      _filterType = null;
    } else if (type != null) {
      _filterType = type;
    }

    if (clearCategory) {
      _filterCategory = null;
    } else if (category != null) {
      _filterCategory = category;
    }

    if (query != null) {
      _searchQuery = query;
    }

    _historyTransactions = await _repository.getTransactions(
      month: _selectedMonth,
      type: _filterType,
      category: _filterCategory,
      query: _searchQuery,
    );
    notifyListeners();
  }
}
