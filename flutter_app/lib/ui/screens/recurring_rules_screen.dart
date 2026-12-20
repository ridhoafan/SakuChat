import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../domain/models.dart';
import '../../providers/category_provider.dart';
import '../../providers/recurring_provider.dart';

class RecurringRulesScreen extends StatefulWidget {
  const RecurringRulesScreen({super.key});

  @override
  State<RecurringRulesScreen> createState() => _RecurringRulesScreenState();
}

class _RecurringRulesScreenState extends State<RecurringRulesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<RecurringProvider>().refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final recurring = context.watch<RecurringProvider>();
    final rules = recurring.rules;

    return Scaffold(
      appBar: AppBar(title: const Text('Transaksi Rutin')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Jadwal Baru'),
        onPressed: () => _showRuleDialog(context),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
        children: [
          if (rules.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.event_repeat_rounded,
                      size: 42,
                      color: AppTheme.inkMutedOf(context),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Belum ada jadwal transaksi rutin',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tambahkan tagihan bulanan (kos, WiFi, BPJS) atau gajian. Saat jatuh tempo, kartu konfirmasi 1-tap akan muncul di atas layar chat.',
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
            for (final rule in rules)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: TransactionTypes.softBgFor(
                        rule.type,
                        brightness: Theme.of(context).brightness,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.event_repeat_rounded,
                      color: TransactionTypes.colorFor(rule.type),
                      size: 20,
                    ),
                  ),
                  title: Text(
                    rule.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${rule.type} · ${rule.category}\n'
                    '${rule.frequencyLabel} · Berikutnya: ${DateFormatter.formatShortDate(rule.nextDueDate)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.inkSecondaryOf(context),
                    ),
                  ),
                  isThreeLine: true,
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        RupiahFormatter.format(rule.amount),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: TransactionTypes.colorFor(rule.type),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: () =>
                                _showRuleDialog(context, existing: rule),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(Icons.edit_outlined, size: 17),
                            ),
                          ),
                          InkWell(
                            onTap: () {
                              if (rule.id != null) {
                                context
                                    .read<RecurringProvider>()
                                    .deleteRule(rule.id!);
                              }
                            },
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.delete_outline_rounded,
                                size: 17,
                                color: Color(0xFFE11D48),
                              ),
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

  Future<void> _showRuleDialog(
    BuildContext context, {
    RecurringRule? existing,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => _RecurringFormDialog(existing: existing),
    );
  }
}

class _RecurringFormDialog extends StatefulWidget {
  final RecurringRule? existing;

  const _RecurringFormDialog({this.existing});

  @override
  State<_RecurringFormDialog> createState() => _RecurringFormDialogState();
}

class _RecurringFormDialogState extends State<_RecurringFormDialog> {
  late TextEditingController _titleCtrl;
  late TextEditingController _amountCtrl;
  late String _type;
  late String _category;
  late String _frequency;
  late int _dayOfPeriod;
  late DateTime _nextDueDate;
  String? _error;

  @override
  void initState() {
    super.initState();
    final r = widget.existing;
    _titleCtrl = TextEditingController(text: r?.title ?? '');
    _amountCtrl =
        TextEditingController(text: r != null ? r.amount.toString() : '');
    _type = r != null && TransactionTypes.all.contains(r.type)
        ? r.type
        : TransactionTypes.expense;
    _category = r?.category ?? AppCategories.bills;
    _frequency = r?.frequency ?? 'monthly';
    _dayOfPeriod = r?.dayOfPeriod ?? DateTime.now().day.clamp(1, 28);
    _nextDueDate = r?.nextDueDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    final amount = int.tryParse(
      _amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );
    if (title.isEmpty) {
      setState(() => _error = 'Nama jadwal tidak boleh kosong.');
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Nominal harus lebih dari 0.');
      return;
    }

    final provider = context.read<RecurringProvider>();
    if (widget.existing != null) {
      await provider.updateRule(
        widget.existing!.copyWith(
          title: title,
          type: _type,
          category: _category,
          amount: amount,
          clearSavingsGoal: true,
          frequency: _frequency,
          dayOfPeriod: _dayOfPeriod,
          nextDueDate: _nextDueDate,
        ),
      );
    } else {
      await provider.createRule(
        title: title,
        type: _type,
        category: _category,
        amount: amount,
        frequency: _frequency,
        dayOfPeriod: _dayOfPeriod,
        nextDueDate: _nextDueDate,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final catProvider = context.watch<CategoryProvider>();
    final cats = catProvider.categoriesForType(_type);
    if (!cats.contains(_category)) _category = cats.first;

    return AlertDialog(
      title: Text(
        widget.existing == null ? 'Jadwal Rutin Baru' : 'Edit Jadwal Rutin',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama Jadwal',
                hintText: 'mis. Bayar Kos, Gajian, WiFi',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Nominal (Rp)',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _type,
              decoration: const InputDecoration(labelText: 'Jenis'),
              items: TransactionTypes.all
                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  _type = v;
                  _category = AppCategories.defaultCategoryForType(v);
                });
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _category,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: cats
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _frequency,
              decoration: const InputDecoration(labelText: 'Frekuensi'),
              items: const [
                DropdownMenuItem(value: 'daily', child: Text('Harian')),
                DropdownMenuItem(value: 'weekly', child: Text('Mingguan')),
                DropdownMenuItem(value: 'monthly', child: Text('Bulanan')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _frequency = v);
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Jatuh tempo: ${DateFormatter.formatShortDate(_nextDueDate)}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.inkSecondaryOf(context),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _nextDueDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) {
                      setState(() {
                        _nextDueDate = picked;
                        if (_frequency == 'monthly') {
                          _dayOfPeriod = picked.day.clamp(1, 28);
                        }
                      });
                    }
                  },
                  child: const Text('Pilih'),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(color: Color(0xFFE11D48), fontSize: 12),
              ),
            ],
          ],
        ),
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
