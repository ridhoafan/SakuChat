import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../data/backup_service.dart';
import '../../data/database_helper.dart';
import '../../data/sakuchat_repository.dart';
import '../../domain/models.dart';
import '../../nlp/tfidf_classifier.dart';
import '../../providers/budget_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/dictionary_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/recurring_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/update_provider.dart';
import '../widgets/update_dialog.dart';
import 'budgets_screen.dart';
import 'custom_categories_screen.dart';
import 'recurring_rules_screen.dart';

class SettingsDictionaryScreen extends StatefulWidget {
  const SettingsDictionaryScreen({super.key});

  @override
  State<SettingsDictionaryScreen> createState() =>
      _SettingsDictionaryScreenState();
}

class _SettingsDictionaryScreenState extends State<SettingsDictionaryScreen> {
  ModelMetadata? _loadedMeta;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      context.read<DictionaryProvider>().refresh();
      final meta = await context.read<ChatProvider>().loadModelMetadata();
      if (mounted) setState(() => _loadedMeta = meta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final dictProvider = context.watch<DictionaryProvider>();
    final chatProvider = context.watch<ChatProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final updateProvider = context.watch<UpdateProvider>();
    final meta = _loadedMeta ?? chatProvider.modelMetadata;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan & Menu'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Theme Mode Section
          Text(
            'Tampilan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppTheme.inkPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    label: Text('Sistem'),
                    icon: Icon(Icons.brightness_auto_rounded, size: 17),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    label: Text('Terang'),
                    icon: Icon(Icons.light_mode_rounded, size: 17),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    label: Text('Gelap'),
                    icon: Icon(Icons.dark_mode_rounded, size: 17),
                  ),
                ],
                selected: {themeProvider.themeMode},
                onSelectionChanged: (selected) {
                  themeProvider.setThemeMode(selected.first);
                },
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Management shortcuts
          Text(
            'Perencanaan & Kustomisasi',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppTheme.inkPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.pie_chart_outline_rounded),
                  title: const Text(
                    'Anggaran Bulanan',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Atur batas pengeluaran & peringatan otomatis di chat.',
                    style: TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BudgetsScreen()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.event_repeat_rounded),
                  title: const Text(
                    'Transaksi Rutin',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Jadwal tagihan/gajian dengan konfirmasi 1-tap di chat.',
                    style: TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const RecurringRulesScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.category_outlined),
                  title: const Text(
                    'Kategori Custom',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Tambah kategori sendiri untuk koreksi & filter.',
                    style: TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CustomCategoriesScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Self-Learning Dictionary Section
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kamus Belajar Mandiri',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.inkPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Frasa yang kamu koreksi diprioritaskan 100% di chat berikutnya.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.inkSecondaryOf(context),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tambah'),
                onPressed: () => _showRuleDialog(context),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (dictProvider.entries.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(
                      Icons.auto_stories_outlined,
                      size: 36,
                      color: AppTheme.inkMutedOf(context),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Kamus mandiri masih kosong',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Koreksi kategori transaksi di layar chat, atau tambahkan aturan manual di atas.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.inkSecondaryOf(context),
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
                itemCount: dictProvider.entries.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final entry = dictProvider.entries[index];
                  final typeColor = TransactionTypes.colorFor(entry.type);
                  return ListTile(
                    title: Text(
                      '"${entry.phrase}"',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      '${entry.type} · ${entry.category} · dipakai ${entry.usageCount}x',
                      style: TextStyle(fontSize: 12, color: typeColor),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Edit aturan',
                          icon: const Icon(Icons.edit_outlined, size: 19),
                          onPressed: () =>
                              _showRuleDialog(context, existing: entry),
                        ),
                        IconButton(
                          tooltip: 'Hapus aturan',
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 19,
                            color: Color(0xFFE11D48),
                          ),
                          onPressed: () {
                            if (entry.id != null) {
                              context
                                  .read<DictionaryProvider>()
                                  .deleteRule(entry.id!);
                            }
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

          const SizedBox(height: 20),

          // Backup, Restore & Export CSV
          Text(
            'Backup, Restore & Export Lokal',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppTheme.inkPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.upload_file_rounded),
                  title: const Text(
                    'Export Backup JSON',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Simpan seluruh transaksi, target, anggaran, rutin & kamus.',
                    style: TextStyle(fontSize: 12),
                  ),
                  onTap: () => _exportBackupJson(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore_rounded),
                  title: const Text(
                    'Restore dari Backup JSON',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Pilih file .json dengan opsi Ganti Semua atau Gabungkan.',
                    style: TextStyle(fontSize: 12),
                  ),
                  onTap: () => _restoreBackupJson(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.table_chart_outlined),
                  title: const Text(
                    'Export CSV (Siap Buka di Excel)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Unduh seluruh riwayat transaksi dalam format .csv.',
                    style: TextStyle(fontSize: 12),
                  ),
                  onTap: () => _exportCsv(context),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // In-App Update Section
          Text(
            'Update Aplikasi',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppTheme.inkPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: Icon(
                Icons.system_update_rounded,
                color: updateProvider.hasUpdate
                    ? AppTheme.primaryTextOf(context)
                    : null,
              ),
              title: Text(
                updateProvider.hasUpdate
                    ? 'Versi ${updateProvider.availableRelease!.tagName} tersedia'
                    : 'SakuChat v${updateProvider.currentVersion}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                updateProvider.statusMessage ??
                    'Cek rilis terbaru langsung dari GitHub Releases (data lokal tetap aman).',
                style: const TextStyle(fontSize: 12),
              ),
              trailing: updateProvider.isChecking
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : FilledButton.tonal(
                      onPressed: () async {
                        if (updateProvider.hasUpdate) {
                          await showUpdateDialog(context);
                          return;
                        }
                        final rel =
                            await context.read<UpdateProvider>().checkNow();
                        if (rel != null && context.mounted) {
                          await showUpdateDialog(context);
                        }
                      },
                      child: Text(
                        updateProvider.hasUpdate ? 'Pasang' : 'Cek',
                      ),
                    ),
            ),
          ),

          const SizedBox(height: 20),

          // Offline ML Model Info
          Text(
            'Informasi Model AI Offline',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppTheme.inkPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const _InfoRow(
                    label: 'Mode Eksekusi',
                    value: '100% Full Offline',
                  ),
                  const _InfoRow(
                    label: 'Arsitektur',
                    value: 'TF-IDF (1,2) + 2 LogisticRegression',
                  ),
                  _InfoRow(
                    label: 'Versi Model',
                    value: meta != null ? 'v${meta.version}' : 'Memuat...',
                  ),
                  _InfoRow(
                    label: 'Ukuran Aset',
                    value: meta != null
                        ? '${meta.fileSizeKb.toStringAsFixed(1)} KB (< 500 KB)'
                        : '-',
                  ),
                  _InfoRow(
                    label: 'Kosakata Fitur',
                    value: meta != null ? '${meta.vocabSize} n-gram' : '-',
                  ),
                  _InfoRow(
                    label: 'Dataset Latih',
                    value: meta != null
                        ? '${meta.datasetSize} kalimat Indonesia'
                        : '-',
                  ),
                  _InfoRow(
                    label: 'F1-Score (Jenis / Kategori)',
                    value: meta != null
                        ? '${(meta.typeF1Macro * 100).toStringAsFixed(1)}% / ${(meta.categoryF1Macro * 100).toStringAsFixed(1)}%'
                        : '-',
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Local Data Management
          Text(
            'Manajemen Data Lokal',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppTheme.inkPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: const Text(
                    'Bersihkan Riwayat Chat',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Menghapus tampilan chat saja; data transaksi & kamus tetap aman.',
                    style: TextStyle(fontSize: 12),
                  ),
                  onTap: () => _confirmClearChat(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.delete_forever_rounded,
                    color: Color(0xFFE11D48),
                  ),
                  title: const Text(
                    'Reset Seluruh Data',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFE11D48),
                    ),
                  ),
                  subtitle: const Text(
                    'Menghapus semua chat, transaksi, target, anggaran, rutin & kamus.',
                    style: TextStyle(fontSize: 12),
                  ),
                  onTap: () => _confirmResetAll(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  SakuChatRepository _createRepo() => SakuChatRepository(DatabaseHelper());

  Future<void> _exportBackupJson(BuildContext context) async {
    try {
      final jsonStr = await BackupService.exportJsonString(_createRepo());
      final stamp = DateFormatter.formatFileDateStamp(DateTime.now());
      final fileName = 'sakuchat_backup_$stamp.json';
      final bytes = Uint8List.fromList(utf8.encode(jsonStr));

      final outputPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan Backup SakuChat',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ['json'],
        bytes: bytes,
      );

      if (outputPath != null && !Platform.isAndroid && !Platform.isIOS) {
        await File(outputPath).writeAsString(jsonStr, encoding: utf8);
      }

      if (!context.mounted) return;
      if (outputPath != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Backup tersimpan: $fileName'),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'Salin',
              onPressed: () =>
                  Clipboard.setData(ClipboardData(text: jsonStr)),
            ),
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuat backup: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _exportCsv(BuildContext context) async {
    try {
      final csvStr = await BackupService.exportCsvString(_createRepo());
      final stamp = DateFormatter.formatFileDateStamp(DateTime.now());
      final fileName = 'sakuchat_transaksi_$stamp.csv';
      final bytes = Uint8List.fromList(utf8.encode(csvStr));

      final outputPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan Export CSV',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ['csv'],
        bytes: bytes,
      );

      if (outputPath != null && !Platform.isAndroid && !Platform.isIOS) {
        await File(outputPath).writeAsString(csvStr, encoding: utf8);
      }

      if (!context.mounted) return;
      if (outputPath != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('CSV tersimpan: $fileName'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal export CSV: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _restoreBackupJson(BuildContext context) async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        dialogTitle: 'Pilih File Backup JSON',
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) return;

      final file = picked.files.single;
      String jsonStr;
      if (file.bytes != null) {
        jsonStr = utf8.decode(file.bytes!);
      } else if (file.path != null) {
        jsonStr = await File(file.path!).readAsString(encoding: utf8);
      } else {
        throw const FormatException('Tidak dapat membaca isi file.');
      }

      final preview = BackupService.parseAndValidateBackup(jsonStr);
      if (!context.mounted) return;

      final mode = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Restore Data Backup'),
          content: Text(
            'Ditemukan (skema v${preview.schemaVersion}):\n'
            '• ${preview.transactionCount} transaksi\n'
            '• ${preview.goalCount} target tabungan\n'
            '• ${preview.dictionaryCount} aturan kamus\n'
            '• ${preview.budgetCount} anggaran bulanan\n'
            '• ${preview.recurringCount} jadwal rutin\n'
            '• ${preview.customCategoryCount} kategori custom\n\n'
            'Pilih mode restore:',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop('merge'),
              child: const Text('Gabungkan'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop('replace'),
              child: const Text('Ganti Semua'),
            ),
          ],
        ),
      );

      if (mode == null || !context.mounted) return;
      await BackupService.restoreFromJson(
        _createRepo(),
        jsonStr,
        replaceAll: mode == 'replace',
      );

      if (!context.mounted) return;
      await Future.wait([
        context.read<ThemeProvider>().load(),
        context.read<ChatProvider>().loadInitial(),
        context.read<FinanceProvider>().refreshAll(),
        context.read<DictionaryProvider>().refresh(),
        context.read<CategoryProvider>().refresh(),
        context.read<BudgetProvider>().refresh(),
        context.read<RecurringProvider>().refresh(),
      ]);

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mode == 'replace'
                ? 'Backup berhasil dipulihkan (ganti semua).'
                : 'Backup berhasil digabungkan.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal restore backup: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _showRuleDialog(
    BuildContext context, {
    DictionaryEntry? existing,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => _DictionaryRuleDialog(existing: existing),
    );
  }

  Future<void> _confirmClearChat(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bersihkan Riwayat Chat?'),
        content: const Text(
          'Semua gelembung percakapan akan dibersihkan, tetapi catatan transaksi dan saldo tetap tersimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Bersihkan'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<ChatProvider>().clearChatHistory();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Riwayat chat berhasil dibersihkan.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _confirmResetAll(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Semua Data SakuChat?'),
        content: const Text(
          'Tindakan ini tidak dapat dibatalkan. Seluruh transaksi, saldo, target tabungan, anggaran, jadwal rutin, kategori custom, chat, dan kamus akan dihapus permanen.',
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
            child: const Text('Ya, Hapus Semua'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<ChatProvider>().resetAllData();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Semua data lokal telah direset.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.inkSecondaryOf(context),
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppTheme.inkPrimaryOf(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _DictionaryRuleDialog extends StatefulWidget {
  final DictionaryEntry? existing;

  const _DictionaryRuleDialog({this.existing});

  @override
  State<_DictionaryRuleDialog> createState() => _DictionaryRuleDialogState();
}

class _DictionaryRuleDialogState extends State<_DictionaryRuleDialog> {
  late TextEditingController _phraseCtrl;
  late String _selectedType;
  late String _selectedCategory;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _phraseCtrl = TextEditingController(text: e?.phrase ?? '');
    _selectedType = e?.type ?? TransactionTypes.expense;
    _selectedCategory = e?.category ?? AppCategories.food;
  }

  @override
  void dispose() {
    _phraseCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final phrase = _phraseCtrl.text.trim();
    if (phrase.length < 2) {
      setState(() => _error = 'Masukkan frasa minimal 2 karakter.');
      return;
    }

    final provider = context.read<DictionaryProvider>();
    if (widget.existing != null) {
      await provider.updateRule(
        widget.existing!.copyWith(
          phrase: phrase,
          type: _selectedType,
          category: _selectedCategory,
        ),
      );
    } else {
      await provider.upsertRule(
        phrase: phrase,
        type: _selectedType,
        category: _selectedCategory,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final catProvider = context.watch<CategoryProvider>();
    final categories = catProvider.categoriesForType(_selectedType);
    return AlertDialog(
      title: Text(
        widget.existing == null ? 'Tambah Aturan Kamus' : 'Edit Aturan Kamus',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _phraseCtrl,
            decoration: InputDecoration(
              labelText: 'Frasa / Kata Kunci',
              hintText: 'mis. es kopi susu, iuran futsal',
              errorText: _error,
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _selectedType,
            decoration: const InputDecoration(labelText: 'Jenis Transaksi'),
            items: TransactionTypes.all
                .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                .toList(),
            onChanged: (val) {
              if (val == null) return;
              setState(() {
                _selectedType = val;
                final valid = catProvider.categoriesForType(val);
                if (!valid.contains(_selectedCategory)) {
                  _selectedCategory = AppCategories.defaultCategoryForType(val);
                }
              });
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: categories.contains(_selectedCategory)
                ? _selectedCategory
                : categories.first,
            decoration: const InputDecoration(labelText: 'Kategori'),
            items: categories
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: (val) {
              if (val != null) setState(() => _selectedCategory = val);
            },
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
