import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../domain/models.dart';
import '../../providers/category_provider.dart';
import '../../providers/finance_provider.dart';
import '../widgets/edit_transaction_sheet.dart';
import 'budgets_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final fp = context.read<FinanceProvider>();
    _searchCtrl.text = fp.searchQuery;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) fp.ensureDashboardLoaded();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final catProvider = context.watch<CategoryProvider>();
    final overall = finance.overallBalance;
    final monthBal = finance.selectedMonthBalance;
    final delta = finance.expenseDeltaPercent;
    final breakdown = finance.monthlyBreakdown;
    final trend = finance.monthlyTrend;
    final txs = finance.historyTransactions;

    final availableCats = finance.filterType != null
        ? catProvider.categoriesForType(finance.filterType!)
        : [
            ...catProvider.categoriesForType(TransactionTypes.expense),
            ...catProvider.categoriesForType(TransactionTypes.income),
          ];

    // Group transactions by calendar day preserving newest-first order
    final grouped = <DateTime, List<TransactionItem>>{};
    for (final tx in txs) {
      final key = DateTime(
        tx.transactionDate.year,
        tx.transactionDate.month,
        tx.transactionDate.day,
      );
      grouped.putIfAbsent(key, () => []).add(tx);
    }
    final sortedDays = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Anggaran Bulanan',
            icon: const Icon(Icons.pie_chart_outline_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const BudgetsScreen()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // Hero Card: Total Duit & Monthly Cashflow Summary
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F766E), Color(0xFF0F172A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F766E).withValues(alpha: 0.22),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Total Duit',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    if (delta != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              delta <= 0
                                  ? Icons.trending_down_rounded
                                  : Icons.trending_up_rounded,
                              size: 14,
                              color: delta <= 0
                                  ? const Color(0xFF6EE7B7)
                                  : const Color(0xFFFDA4AF),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Spend ${delta <= 0 ? '' : '+'}${delta.toStringAsFixed(0)}%',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: delta <= 0
                                    ? const Color(0xFF6EE7B7)
                                    : const Color(0xFFFDA4AF),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  RupiahFormatter.format(overall.availableBalance),
                  style: AppTheme.moneyStyle(
                    fontSize: 32,
                    color: Colors.white,
                    letterSpacing: -0.9,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _HeroMetric(
                              icon: Icons.south_west_rounded,
                              iconColor: const Color(0xFF6EE7B7),
                              label:
                                  'Masuk (${DateFormatter.formatShortMonth(finance.selectedMonth.month)})',
                              value:
                                  RupiahFormatter.format(monthBal.totalIncome),
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 30,
                            color: Colors.white24,
                            margin: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          Expanded(
                            child: _HeroMetric(
                              icon: Icons.north_east_rounded,
                              iconColor: const Color(0xFFFDA4AF),
                              label:
                                  'Spend (${DateFormatter.formatShortMonth(finance.selectedMonth.month)})',
                              value:
                                  RupiahFormatter.format(monthBal.totalExpense),
                            ),
                          ),
                        ],
                      ),
                      if (monthBal.totalIncome > 0 || monthBal.totalExpense > 0) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (monthBal.totalIncome + monthBal.totalExpense) > 0
                                ? monthBal.totalIncome /
                                    (monthBal.totalIncome + monthBal.totalExpense)
                                : 0.5,
                            minHeight: 5,
                            backgroundColor:
                                const Color(0xFFFDA4AF).withValues(alpha: 0.65),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFF6EE7B7),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Month Switcher
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: 'Bulan sebelumnya',
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: finance.previousMonth,
                  ),
                  Text(
                    DateFormatter.formatMonthYear(finance.selectedMonth),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.inkPrimaryOf(context),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Bulan berikutnya',
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: finance.nextMonth,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // 3 KPI Mini Cards
          Row(
            children: [
              Expanded(
                child: _KpiMiniCard(
                  label: 'Spend Hari Ini',
                  value: RupiahFormatter.formatCompact(finance.todayExpense),
                  color: TransactionTypes.colorFor(TransactionTypes.expense),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _KpiMiniCard(
                  label: 'Rata-rata / Hari',
                  value: RupiahFormatter.formatCompact(
                    finance.dailyAverageExpense,
                  ),
                  color: const Color(0xFF0284C7),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _KpiMiniCard(
                  label: 'Transaksi',
                  value: '${txs.length}',
                  color: AppTheme.primaryTextOf(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 6-Month Trend Bar Chart (Income vs Expense)
          if (trend.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Tren 6 Bulan',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.inkPrimaryOf(context),
                            ),
                          ),
                        ),
                        _LegendDot(
                          label: 'Masuk',
                          color: TransactionTypes.colorFor(
                            TransactionTypes.income,
                          ),
                        ),
                        const SizedBox(width: 12),
                        _LegendDot(
                          label: 'Spend',
                          color: TransactionTypes.colorFor(
                            TransactionTypes.expense,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 135,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          size: const Size(double.infinity, 135),
                          painter: _TrendBarPainter(
                            points: trend,
                            labelColor: AppTheme.inkSecondaryOf(context),
                            gridColor: AppTheme.borderOf(context),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Interactive Category Breakdown (Donut + clickable rows to filter history)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Spend per Kategori',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.inkPrimaryOf(context),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const BudgetsScreen(),
                          ),
                        ),
                        child: const Text('Anggaran'),
                      ),
                    ],
                  ),
                  if (breakdown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: Text(
                          'Belum ada pengeluaran di bulan ini.',
                          style: TextStyle(
                            color: AppTheme.inkSecondaryOf(context),
                          ),
                        ),
                      ),
                    )
                  else ...[
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 154,
                      child: Center(
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 140,
                              height: 140,
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: _DonutChartPainter(
                                    breakdown,
                                    catProvider,
                                  ),
                                ),
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Total Spend',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: AppTheme.inkSecondaryOf(context),
                                  ),
                                ),
                                Text(
                                  RupiahFormatter.formatCompact(
                                    monthBal.totalExpense,
                                  ),
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.inkPrimaryOf(context),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final item in breakdown)
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          final alreadySelected =
                              finance.filterCategory == item.category;
                          finance.setFilters(
                            type: alreadySelected
                                ? null
                                : TransactionTypes.expense,
                            category: alreadySelected ? null : item.category,
                            clearCategory: alreadySelected,
                          );
                        },
                        child: _BreakdownRow(
                          item: item,
                          isSelected: finance.filterCategory == item.category,
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // History Section Header + Search + Filters
          Row(
            children: [
              Expanded(
                child: Text(
                  'Riwayat Transaksi',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.inkPrimaryOf(context),
                  ),
                ),
              ),
              if (finance.filterType != null ||
                  finance.filterCategory != null ||
                  finance.searchQuery.isNotEmpty)
                TextButton(
                  onPressed: () {
                    _searchCtrl.clear();
                    finance.setFilters(
                      clearType: true,
                      clearCategory: true,
                      query: '',
                    );
                  },
                  child: const Text('Reset Filter'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'Cari catatan, bank (mis. bca), atau kategori...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: finance.searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _searchCtrl.clear();
                        finance.setFilters(query: '');
                      },
                    )
                  : null,
            ),
            onChanged: (q) => finance.setFilters(query: q),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _FilterChip(
                  label: 'Semua',
                  selected: finance.filterType == null,
                  onTap: () => finance.setFilters(
                    clearType: true,
                    clearCategory: true,
                  ),
                ),
                for (final type in TransactionTypes.all)
                  _FilterChip(
                    label: type,
                    selected: finance.filterType == type,
                    onTap: () => finance.setFilters(
                      type: type,
                      clearCategory: true,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _FilterChip(
                  label: 'Semua Kategori',
                  selected: finance.filterCategory == null,
                  dense: true,
                  onTap: () => finance.setFilters(clearCategory: true),
                ),
                for (final cat in availableCats)
                  _FilterChip(
                    label: cat,
                    selected: finance.filterCategory == cat,
                    dense: true,
                    onTap: () => finance.setFilters(category: cat),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Grouped-by-Day Transaction List
          if (txs.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'Tidak ada transaksi yang cocok dengan filter ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.inkSecondaryOf(context)),
                  ),
                ),
              ),
            )
          else
            for (final day in sortedDays) ...[
              _DayGroupHeader(
                date: day,
                items: grouped[day]!,
              ),
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: grouped[day]!.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, idx) {
                    final tx = grouped[day]![idx];
                    final typeColor = TransactionTypes.colorFor(tx.type);
                    final catColor = catProvider.colorFor(tx.category);
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      onTap: () => showEditTransactionSheet(context, tx),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: catColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          catProvider.iconFor(tx.category),
                          color: catColor,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        tx.note,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        '${tx.category} · ${DateFormatter.formatTime(tx.transactionDate)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.inkSecondaryOf(context),
                        ),
                      ),
                      trailing: Text(
                        RupiahFormatter.formatSigned(tx.amount, tx.type),
                        style: AppTheme.moneyStyle(
                          fontSize: 14,
                          color: typeColor,
                          letterSpacing: -0.2,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  const _HeroMetric({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: iconColor),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
              Text(
                value,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.moneyStyle(
                  fontSize: 14,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _KpiMiniCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _KpiMiniCard({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.inkSecondaryOf(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.moneyStyle(
                fontSize: 14.5,
                color: color,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayGroupHeader extends StatelessWidget {
  final DateTime date;
  final List<TransactionItem> items;

  const _DayGroupHeader({required this.date, required this.items});

  @override
  Widget build(BuildContext context) {
    var net = 0;
    for (final tx in items) {
      net += tx.type == TransactionTypes.income ? tx.amount : -tx.amount;
    }
    final netColor = net >= 0
        ? TransactionTypes.colorFor(TransactionTypes.income)
        : TransactionTypes.colorFor(TransactionTypes.expense);

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            DateFormatter.formatRelativeDate(date),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.inkSecondaryOf(context),
            ),
          ),
          Text(
            '${net >= 0 ? '+' : '-'}${RupiahFormatter.format(net.abs())}',
            style: AppTheme.moneyStyle(
              fontSize: 12.5,
              color: netColor,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final String label;
  final Color color;

  const _LegendDot({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            color: AppTheme.inkSecondaryOf(context),
          ),
        ),
      ],
    );
  }
}

class _TrendBarPainter extends CustomPainter {
  final List<MonthlyTrendPoint> points;
  final Color labelColor;
  final Color gridColor;

  _TrendBarPainter({
    required this.points,
    required this.labelColor,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const bottomLabelSpace = 22.0;
    final chartHeight = size.height - bottomLabelSpace;

    var maxVal = 0;
    for (final p in points) {
      maxVal = math.max(maxVal, p.income);
      maxVal = math.max(maxVal, p.expense);
    }
    if (maxVal == 0) maxVal = 100000;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, chartHeight),
      Offset(size.width, chartHeight),
      gridPaint,
    );
    canvas.drawLine(
      Offset(0, chartHeight * 0.5),
      Offset(size.width, chartHeight * 0.5),
      gridPaint,
    );

    final groupWidth = size.width / points.length;
    final barWidth = (groupWidth * 0.28).clamp(8.0, 18.0);
    const barGap = 4.0;

    final incomeColor = TransactionTypes.colorFor(TransactionTypes.income);
    final expenseColor = TransactionTypes.colorFor(TransactionTypes.expense);

    for (var i = 0; i < points.length; i++) {
      final pt = points[i];
      final groupCenter = groupWidth * i + groupWidth / 2;
      final totalBarsWidth = barWidth * 2 + barGap;
      final startX = groupCenter - totalBarsWidth / 2;

      void drawBar(int idx, int val, Color color) {
        final h = math.max(
          (val.clamp(0, maxVal) / maxVal) * (chartHeight - 6),
          val > 0 ? 3.0 : 0.0,
        );
        if (h <= 0) return;
        final left = startX + idx * (barWidth + barGap);
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(left, chartHeight - h, barWidth, h),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        );
        canvas.drawRRect(rect, Paint()..color = color);
      }

      drawBar(0, pt.income, incomeColor);
      drawBar(1, pt.expense, expenseColor);

      final tp = TextPainter(
        text: TextSpan(
          text: DateFormatter.formatShortMonth(pt.month.month),
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 10.5,
            color: labelColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(groupCenter - tp.width / 2, chartHeight + 5));
    }
  }

  @override
  bool shouldRepaint(covariant _TrendBarPainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.labelColor != labelColor;
}

class _BreakdownRow extends StatelessWidget {
  final CategoryBreakdown item;
  final bool isSelected;

  const _BreakdownRow({
    required this.item,
    required this.isSelected,
  });

  @override
  Widget build(BuildContext context) {
    final catProvider = context.watch<CategoryProvider>();
    final color = catProvider.colorFor(item.category);
    final pctText = '${(item.percentage * 100).toStringAsFixed(1)}%';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: isSelected
            ? color.withValues(alpha: 0.12)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  catProvider.iconFor(item.category),
                  size: 15,
                  color: color,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.category,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.inkPrimaryOf(context),
                      ),
                    ),
                    Text(
                      '${item.count} transaksi · $pctText',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.inkSecondaryOf(context),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                RupiahFormatter.format(item.totalAmount),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.inkPrimaryOf(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: item.percentage.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: AppTheme.surfaceOf(context),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  final List<CategoryBreakdown> items;
  final CategoryProvider catProvider;

  _DonutChartPainter(this.items, this.catProvider);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 12;
    const strokeWidth = 20.0;
    final rect = Rect.fromCircle(center: center, radius: radius);

    var startAngle = -math.pi / 2;
    for (final item in items) {
      final sweep = item.percentage * 2 * math.pi;
      if (sweep <= 0) continue;
      final paint = Paint()
        ..color = catProvider.colorFor(item.category)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        rect,
        startAngle,
        math.max(sweep - 0.02, 0.02),
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) =>
      oldDelegate.items != items;
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool dense;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    this.dense = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        visualDensity: dense ? VisualDensity.compact : VisualDensity.standard,
        label: Text(label),
        selected: selected,
        selectedColor: AppTheme.primarySoftOf(context),
        labelStyle: TextStyle(
          fontSize: dense ? 11.5 : 12.5,
          fontWeight: FontWeight.w600,
          color: selected
              ? AppTheme.primaryTextOf(context)
              : AppTheme.inkSecondaryOf(context),
        ),
        side: BorderSide(
          color: selected ? AppTheme.primary : AppTheme.borderOf(context),
        ),
        onSelected: (_) => onTap(),
      ),
    );
  }
}
