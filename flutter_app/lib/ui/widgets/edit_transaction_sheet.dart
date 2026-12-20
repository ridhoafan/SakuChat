import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../domain/models.dart';
import '../../providers/category_provider.dart';
import '../../providers/chat_provider.dart';

Future<void> showEditTransactionSheet(
  BuildContext context,
  TransactionItem transaction,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.cardOf(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _EditTransactionSheet(transaction: transaction),
  );
}

class _EditTransactionSheet extends StatefulWidget {
  final TransactionItem transaction;

  const _EditTransactionSheet({required this.transaction});

  @override
  State<_EditTransactionSheet> createState() => _EditTransactionSheetState();
}

class _EditTransactionSheetState extends State<_EditTransactionSheet> {
  late String _selectedType;
  late String _selectedCategory;
  late DateTime _selectedDate;
  late bool _learnToDictionary;
  late TextEditingController _amountCtrl;
  late TextEditingController _noteCtrl;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final tx = widget.transaction;
    _selectedType = TransactionTypes.all.contains(tx.type)
        ? tx.type
        : TransactionTypes.expense;
    _selectedCategory = tx.category;
    _selectedDate = tx.transactionDate;
    _learnToDictionary = tx.needsReview;
    _amountCtrl = TextEditingController(text: tx.amount.toString());
    _noteCtrl = TextEditingController(text: tx.note);
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _onTypeChanged(String newType, CategoryProvider catProvider) {
    setState(() {
      _selectedType = newType;
      final validCats = catProvider.categoriesForType(newType);
      if (!validCats.contains(_selectedCategory)) {
        _selectedCategory = AppCategories.defaultCategoryForType(newType);
      }
      if (_hasClassificationChanged) {
        _learnToDictionary = true;
      }
    });
  }

  bool get _hasClassificationChanged =>
      _selectedType != widget.transaction.type ||
      _selectedCategory != widget.transaction.category;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _selectedDate.hour,
          _selectedDate.minute,
        );
      });
    }
  }

  Future<void> _save() async {
    final cleanedDigits = _amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final parsedAmount = int.tryParse(cleanedDigits);
    if (parsedAmount == null || parsedAmount <= 0) {
      setState(() => _errorText = 'Nominal harus berupa angka lebih dari 0.');
      return;
    }

    final noteText = _noteCtrl.text.trim().isEmpty
        ? widget.transaction.note
        : _noteCtrl.text.trim();

    final updated = widget.transaction.copyWith(
      type: _selectedType,
      category: _selectedCategory,
      amount: parsedAmount,
      note: noteText,
      transactionDate: _selectedDate,
      clearSavingsGoal: true,
      predictionSource: _hasClassificationChanged
          ? PredictionSources.userCorrected
          : widget.transaction.predictionSource,
      typeConfidence: _hasClassificationChanged
          ? 1.0
          : widget.transaction.typeConfidence,
      categoryConfidence: _hasClassificationChanged
          ? 1.0
          : widget.transaction.categoryConfidence,
      needsReview: false,
      updatedAt: DateTime.now(),
    );

    final chatProvider = context.read<ChatProvider>();
    final shouldLearn =
        _learnToDictionary && widget.transaction.normalizedText.isNotEmpty;
    await chatProvider.updateTransaction(
      updated,
      learnToDictionary: shouldLearn,
    );

    if (!mounted) return;
    Navigator.of(context).pop();

    if (shouldLearn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tersimpan! "${widget.transaction.normalizedText}" dipelajari sebagai $_selectedType · $_selectedCategory.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Transaksi?'),
        content: Text(
          'Transaksi "${widget.transaction.note}" (${RupiahFormatter.format(widget.transaction.amount)}) akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && widget.transaction.id != null && mounted) {
      await context.read<ChatProvider>().deleteTransaction(
            widget.transaction.id!,
          );
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final catProvider = context.watch<CategoryProvider>();
    final categories = catProvider.categoriesForType(_selectedType);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final border = AppTheme.borderOf(context);
    final surface = AppTheme.surfaceOf(context);
    final inkPrimary = AppTheme.inkPrimaryOf(context);
    final inkSecondary = AppTheme.inkSecondaryOf(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Ubah / Koreksi Transaksi',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: inkPrimary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus transaksi',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Color(0xFFE11D48),
                  ),
                  onPressed: _confirmDelete,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Clean 2-column Type Picker: Pengeluaran | Pemasukan
            Row(
              children: TransactionTypes.all.map((type) {
                final selected = _selectedType == type;
                final color = TransactionTypes.colorFor(type);
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: type == TransactionTypes.expense ? 4 : 0,
                      left: type == TransactionTypes.income ? 4 : 0,
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _onTypeChanged(type, catProvider),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                          color: selected
                              ? color.withValues(alpha: 0.14)
                              : surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? color : border,
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              TransactionTypes.iconFor(type),
                              size: 16,
                              color: selected ? color : inkSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              type,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected ? color : inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            Text(
              'Kategori',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: inkSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: categories.map((cat) {
                final selected = _selectedCategory == cat;
                final color = catProvider.colorFor(cat);
                return ChoiceChip(
                  label: Text(cat),
                  avatar: Icon(
                    catProvider.iconFor(cat),
                    size: 16,
                    color: selected ? Colors.white : color,
                  ),
                  selected: selected,
                  selectedColor: color,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : inkPrimary,
                  ),
                  backgroundColor: surface,
                  side: BorderSide(color: selected ? color : border),
                  onSelected: (_) {
                    setState(() {
                      _selectedCategory = cat;
                      if (_hasClassificationChanged) {
                        _learnToDictionary = true;
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _amountCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Nominal (Rp)',
                      prefixText: 'Rp ',
                      errorText: _errorText,
                    ),
                    onChanged: (_) {
                      if (_errorText != null) {
                        setState(() => _errorText = null);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(14),
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Tanggal'),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 15,
                            color: inkSecondary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              DateFormatter.formatRelativeDate(_selectedDate),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Catatan',
                prefixIcon: Icon(Icons.edit_note_rounded),
              ),
            ),
            const SizedBox(height: 12),

            if (widget.transaction.normalizedText.isNotEmpty)
              Container(
                decoration: BoxDecoration(
                  color: AppTheme.primarySoftOf(context).withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: SwitchListTile(
                  dense: true,
                  activeColor: AppTheme.primary,
                  title: Text(
                    'Pelajari ke Kamus Mandiri',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: inkPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Ingat "${widget.transaction.normalizedText}" → $_selectedType · $_selectedCategory',
                    style: TextStyle(fontSize: 11.5, color: inkSecondary),
                  ),
                  value: _learnToDictionary,
                  onChanged: (val) => setState(() => _learnToDictionary = val),
                ),
              ),
            const SizedBox(height: 18),

            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _save,
                child: const Text('Simpan Perubahan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
