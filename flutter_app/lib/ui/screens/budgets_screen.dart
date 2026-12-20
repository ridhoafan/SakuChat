import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../domain/models.dart';
import '../../providers/budget_provider.dart';
import '../../providers/category_provider.dart';

class BudgetsScreen extends StatefulWidget {
  const BudgetsScreen({super.key});

  @override
  State<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends State<BudgetsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<BudgetProvider>().refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final budgetProvider = context.watch<BudgetProvider>();
    final catProvider = context.watch<CategoryProvider>();
    final budgets = budgetProvider.budgets;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Anggaran Bulanan'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Atur Anggaran'),
        onPressed: () => _showBudgetDialog(context),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
        children: [
          Text(
            'Bulan ${DateFormatter.formatMonthYear(budgetProvider.activeMonth)}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.inkSecondaryOf(context),
            ),
          ),
          const SizedBox(height: 10),
          if (budgets.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.pie_chart_outline_rounded,
                      size: 42,
                      color: AppTheme.inkMutedOf(context),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Belum ada anggaran bulanan',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tetapkan batas pengeluaran per kategori. SakuChat otomatis memberi peringatan di chat saat pemakaian mencapai 80% atau 100%.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.inkSecondaryOf(context),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final b in budgets)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            catProvider.iconFor(b.category),
                            color: catProvider.colorFor(b.category),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              b.category,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          _StatusBadge(rule: b),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () =>
                                _showBudgetDialog(context, existing: b),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: Color(0xFFE11D48),
                            ),
                            onPressed: () {
                              if (b.id != null) {
                                context
                                    .read<BudgetProvider>()
                                    .deleteBudget(b.id!);
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: b.clampedProgress,
                          minHeight: 8,
                          backgroundColor: AppTheme.surfaceOf(context),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            b.isExceeded
                                ? const Color(0xFFE11D48)
                                : b.isWarning
                                    ? const Color(0xFFD97706)
                                    : const Color(0xFF059669),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${RupiahFormatter.format(b.spentAmount)} / ${RupiahFormatter.format(b.monthlyLimit)}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            b.remainingAmount >= 0
                                ? 'Sisa ${RupiahFormatter.format(b.remainingAmount)}'
                                : 'Lebih ${RupiahFormatter.format(b.remainingAmount.abs())}',
                            style: TextStyle(
                              fontSize: 12,
                              color: b.remainingAmount >= 0
                                  ? AppTheme.inkSecondaryOf(context)
                                  : const Color(0xFFE11D48),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _showBudgetDialog(
    BuildContext context, {
    BudgetRule? existing,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => _BudgetFormDialog(existing: existing),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final BudgetRule rule;

  const _StatusBadge({required this.rule});

  @override
  Widget build(BuildContext context) {
    final pct = '${(rule.ratio * 100).round()}%';
    final Color color;
    final String text;
    if (rule.isExceeded) {
      color = const Color(0xFFE11D48);
      text = 'Lebih · $pct';
    } else if (rule.isWarning) {
      color = const Color(0xFFD97706);
      text = 'Waspada · $pct';
    } else {
      color = const Color(0xFF059669);
      text = 'Aman · $pct';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _BudgetFormDialog extends StatefulWidget {
  final BudgetRule? existing;

  const _BudgetFormDialog({this.existing});

  @override
  State<_BudgetFormDialog> createState() => _BudgetFormDialogState();
}

class _BudgetFormDialogState extends State<_BudgetFormDialog> {
  late String _category;
  late TextEditingController _limitCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    final cats = context.read<CategoryProvider>().allExpenseCategories();
    _category = widget.existing?.category ?? cats.first;
    _limitCtrl = TextEditingController(
      text: widget.existing != null
          ? widget.existing!.monthlyLimit.toString()
          : '',
    );
  }

  @override
  void dispose() {
    _limitCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final limit = int.tryParse(
      _limitCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );
    if (limit == null || limit <= 0) {
      setState(() => _error = 'Batas nominal harus lebih dari 0.');
      return;
    }
    await context.read<BudgetProvider>().upsertBudget(
          category: _category,
          monthlyLimit: limit,
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final cats = context.watch<CategoryProvider>().allExpenseCategories();
    if (!cats.contains(_category)) _category = cats.first;

    return AlertDialog(
      title: Text(
        widget.existing == null ? 'Atur Anggaran Bulanan' : 'Edit Anggaran',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            value: _category,
            decoration: const InputDecoration(labelText: 'Kategori'),
            items: cats
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: widget.existing != null
                ? null
                : (v) {
                    if (v != null) setState(() => _category = v);
                  },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _limitCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Batas per Bulan (Rp)',
              prefixText: 'Rp ',
              hintText: '1000000',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _save, child: const Text('Simpan')),
      ],
    );
  }
}
