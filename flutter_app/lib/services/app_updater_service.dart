import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'native_bridge.dart';

class AppReleaseInfo {
  final String tagName;
  final String version;
  final String releaseNotes;
  final String htmlUrl;
  final String apkName;
  final String apkDownloadUrl;
  final int apkSizeBytes;

  const AppReleaseInfo({
    required this.tagName,
    required this.version,
    required this.releaseNotes,
    required this.htmlUrl,
    required this.apkName,
    required this.apkDownloadUrl,
    required this.apkSizeBytes,
  });

  double get apkSizeMb => apkSizeBytes / (1024 * 1024);
}

class AppUpdaterService {
  static const String repoOwner = 'ridhoafan';
  static const String repoName = 'SakuChat';
  static const String latestReleaseEndpoint =
      'https://api.github.com/repos/$repoOwner/$repoName/releases/latest';

  /// Compares two semantic version strings (e.g. "1.1.0" vs "1.0.2").
  /// Returns > 0 if [remote] is newer than [current].
  static int compareVersions(String remote, String current) {
    List<int> parseParts(String v) {
      final clean = v.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first;
      final segments = clean.split('-').first.split('.');
      return List<int>.generate(
        3,
        (i) => i < segments.length ? (int.tryParse(segments[i]) ?? 0) : 0,
      );
    }

    final r = parseParts(remote);
    final c = parseParts(current);
    for (var i = 0; i < 3; i++) {
      if (r[i] != c[i]) return r[i].compareTo(c[i]);
    }
    return 0;
  }

  /// Selects the best APK asset from a GitHub release payload for the device ABI.
  static AppReleaseInfo? parseLatestReleaseJson(
    Map<String, dynamic> json, {
    required bool preferArm64,
  }) {
    final tagName = (json['tag_name'] as String?)?.trim() ?? '';
    if (tagName.isEmpty) return null;

    final assets = (json['assets'] as List?)
            ?.whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList() ??
        const <Map<String, dynamic>>[];

    Map<String, dynamic>? chosen;
    if (preferArm64) {
      for (final a in assets) {
        final name = (a['name'] as String? ?? '').toLowerCase();
        if (name.endsWith('arm64-v8a.apk')) {
          chosen = a;
          break;
        }
      }
    }
    chosen ??= assets.cast<Map<String, dynamic>?>().firstWhere(
          (a) => (a?['name'] as String? ?? '').toLowerCase().endsWith('universal.apk'),
          orElse: () => null,
        );
    chosen ??= assets.cast<Map<String, dynamic>?>().firstWhere(
          (a) => (a?['name'] as String? ?? '').toLowerCase().endsWith('.apk'),
          orElse: () => null,
        );

    if (chosen == null) return null;

    return AppReleaseInfo(
      tagName: tagName,
      version: tagName.replaceFirst(RegExp(r'^[vV]'), ''),
      releaseNotes: (json['body'] as String?)?.trim() ?? '',
      htmlUrl: (json['html_url'] as String?) ??
          'https://github.com/$repoOwner/$repoName/releases/latest',
      apkName: (chosen['name'] as String?) ?? 'SakuChat.apk',
      apkDownloadUrl: (chosen['browser_download_url'] as String?) ?? '',
      apkSizeBytes: (chosen['size'] as num?)?.toInt() ?? 0,
    );
  }

  /// Checks GitHub Releases using Dart's built-in HttpClient (0 extra dependencies).
  /// Returns [AppReleaseInfo] if a newer version is available, or null if up to date.
  static Future<AppReleaseInfo?> checkForUpdate({
    required String currentVersion,
    required bool preferArm64,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client
          .getUrl(Uri.parse(latestReleaseEndpoint))
          .timeout(const Duration(seconds: 8));
      request.headers.set(HttpHeaders.userAgentHeader, 'SakuChat-App');
      request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');

      final response = await request.close().timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        throw HttpException('GitHub API status ${response.statusCode}');
      }

      final body = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final info = parseLatestReleaseJson(decoded, preferArm64: preferArm64);
      if (info == null || info.apkDownloadUrl.isEmpty) return null;

      if (compareVersions(info.version, currentVersion) > 0) {
        return info;
      }
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Streams the release APK to `<cacheDir>/updates/sakuchat_update.apk` with progress.
  static Future<String> downloadApk(
    AppReleaseInfo release, {
    required String cacheDir,
    void Function(double progress)? onProgress,
  }) async {
    final updatesDir = Directory(p.join(cacheDir, 'updates'));
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }
    final targetPath = p.join(updatesDir.path, 'sakuchat_update.apk');
    final targetFile = File(targetPath);
    if (await targetFile.exists()) {
      await targetFile.delete();
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(Uri.parse(release.apkDownloadUrl));
      request.headers.set(HttpHeaders.userAgentHeader, 'SakuChat-App');
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('Download gagal (HTTP ${response.statusCode})');
      }

      final totalBytes =
          response.contentLength > 0 ? response.contentLength : release.apkSizeBytes;
      var received = 0;

      final sink = targetFile.openWrite();
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          received += chunk.length;
          if (totalBytes > 0 && onProgress != null) {
            onProgress((received / totalBytes).clamp(0.0, 1.0));
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      onProgress?.call(1.0);
      return targetPath;
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> downloadAndInstall(
    AppReleaseInfo release, {
    void Function(double progress)? onProgress,
  }) async {
    final appInfo = await NativeBridge.getAppInfo();
    final path = await downloadApk(
      release,
      cacheDir: appInfo.cacheDir,
      onProgress: onProgress,
    );
    await NativeBridge.installApk(path);
  }
}
