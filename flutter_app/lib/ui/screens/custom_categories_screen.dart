import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../domain/models.dart';
import '../../providers/category_provider.dart';

class CustomCategoriesScreen extends StatelessWidget {
  const CustomCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final catProvider = context.watch<CategoryProvider>();
    final items = catProvider.customCategories;

    return Scaffold(
      appBar: AppBar(title: const Text('Kategori Custom')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Kategori Baru'),
        onPressed: () => _showDialog(context),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
        children: [
          if (items.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.category_outlined,
                      size: 42,
                      color: AppTheme.inkMutedOf(context),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Belum ada kategori custom',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Buat kategori sendiri (mis. "Hewan Peliharaan", "Kopi", atau "Side Hustle"). Kategori custom langsung muncul di koreksi transaksi, filter riwayat, anggaran, dan kamus mandiri.',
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
            Card(
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, idx) {
                  final cat = items[idx];
                  final color = GoalColors.fromHex(cat.colorHex);
                  return ListTile(
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        CustomCategoryIcons.fromKey(cat.iconKey),
                        color: color,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      cat.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(cat.type),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 19),
                          onPressed: () => _showDialog(context, existing: cat),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 19,
                            color: Color(0xFFE11D48),
                          ),
                          onPressed: () {
                            if (cat.id != null) {
                              context
                                  .read<CategoryProvider>()
                                  .deleteCategory(cat.id!);
                            }
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showDialog(
    BuildContext context, {
    CustomCategory? existing,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => _CustomCategoryDialog(existing: existing),
    );
  }
}

class _CustomCategoryDialog extends StatefulWidget {
  final CustomCategory? existing;

  const _CustomCategoryDialog({this.existing});

  @override
  State<_CustomCategoryDialog> createState() => _CustomCategoryDialogState();
}

class _CustomCategoryDialogState extends State<_CustomCategoryDialog> {
  late TextEditingController _nameCtrl;
  late String _type;
  late String _iconKey;
  late String _colorHex;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _type = e?.type ?? TransactionTypes.expense;
    _iconKey = e?.iconKey ?? 'tag';
    _colorHex = e?.colorHex ?? GoalColors.hexOptions.first;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Nama kategori minimal 2 karakter.');
      return;
    }
    final provider = context.read<CategoryProvider>();
    try {
      if (widget.existing != null) {
        await provider.updateCategory(
          widget.existing!.copyWith(
            name: name,
            type: _type,
            iconKey: _iconKey,
            colorHex: _colorHex,
          ),
        );
      } else {
        await provider.createCategory(
          name: name,
          type: _type,
          iconKey: _iconKey,
          colorHex: _colorHex,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      setState(() => _error = 'Nama kategori sudah digunakan.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = GoalColors.fromHex(_colorHex);
    return AlertDialog(
      title: Text(
        widget.existing == null ? 'Kategori Custom Baru' : 'Edit Kategori',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: 'Nama Kategori',
                hintText: 'mis. Hewan Peliharaan',
                errorText: _error,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _type,
              decoration: const InputDecoration(labelText: 'Jenis'),
              items: const [
                TransactionTypes.expense,
                TransactionTypes.income,
              ]
                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _type = v);
              },
            ),
            const SizedBox(height: 12),
            const Text(
              'Ikon',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: CustomCategoryIcons.options.entries.map((e) {
                final selected = _iconKey == e.key;
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(() => _iconKey = e.key),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: selected
                          ? activeColor.withValues(alpha: 0.16)
                          : AppTheme.surfaceOf(context),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected
                            ? activeColor
                            : AppTheme.borderOf(context),
                      ),
                    ),
                    child: Icon(
                      e.value,
                      size: 19,
                      color: selected
                          ? activeColor
                          : AppTheme.inkSecondaryOf(context),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            const Text(
              'Warna',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: GoalColors.hexOptions.map((hex) {
                final c = GoalColors.fromHex(hex);
                final selected = _colorHex == hex;
                return InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => setState(() => _colorHex = hex),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(
                              color: AppTheme.inkPrimaryOf(context),
                              width: 2.5,
                            )
                          : null,
                    ),
                  ),
                );
              }).toList(),
            ),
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
