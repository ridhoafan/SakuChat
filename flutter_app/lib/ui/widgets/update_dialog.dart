import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../providers/update_provider.dart';

Future<void> showUpdateDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => const _UpdateDialog(),
  );
}

class _UpdateDialog extends StatelessWidget {
  const _UpdateDialog();

  @override
  Widget build(BuildContext context) {
    final update = context.watch<UpdateProvider>();
    final release = update.availableRelease;

    if (release == null) {
      return AlertDialog(
        title: const Text('Update Aplikasi'),
        content: Text(
          update.statusMessage ??
              'SakuChat v${update.currentVersion} sudah versi terbaru.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Tutup'),
          ),
        ],
      );
    }

    return AlertDialog(
      title: Row(
        children: [
          Icon(
            Icons.system_update_rounded,
            color: AppTheme.primaryTextOf(context),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Update ${release.tagName}'),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Versi terpasang: v${update.currentVersion} → Baru: ${release.tagName}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.inkSecondaryOf(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'File: ${release.apkName} (${release.apkSizeMb.toStringAsFixed(1)} MB)',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.inkMutedOf(context),
              ),
            ),
            if (release.releaseNotes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceOf(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderOf(context)),
                ),
                child: Text(
                  release.releaseNotes,
                  style: const TextStyle(fontSize: 12, height: 1.4),
                ),
              ),
            ],
            if (update.isDownloading) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: update.downloadProgress > 0
                      ? update.downloadProgress
                      : null,
                  minHeight: 7,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Mengunduh... ${(update.downloadProgress * 100).round()}%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryTextOf(context),
                ),
              ),
            ] else if (update.statusMessage != null) ...[
              const SizedBox(height: 10),
              Text(
                update.statusMessage!,
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.inkSecondaryOf(context),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              'Data keuangan SQLite lokal kamu tetap aman saat update.',
              style: TextStyle(
                fontSize: 11.5,
                color: AppTheme.inkMutedOf(context),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: update.isDownloading
              ? null
              : () => Navigator.of(context).pop(),
          child: const Text('Nanti'),
        ),
        FilledButton.icon(
          onPressed: update.isDownloading
              ? null
              : () async {
                  final err = await context
                      .read<UpdateProvider>()
                      .downloadAndInstall();
                  if (err != null && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(err),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
          icon: const Icon(Icons.download_rounded, size: 18),
          label: Text(
            update.isDownloading ? 'Mengunduh...' : 'Update Sekarang',
          ),
        ),
      ],
    );
  }
}
