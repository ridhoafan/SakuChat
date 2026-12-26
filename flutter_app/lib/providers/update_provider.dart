import 'package:flutter/foundation.dart';

import '../data/sakuchat_repository.dart';
import '../services/app_updater_service.dart';
import '../services/native_bridge.dart';

class UpdateProvider extends ChangeNotifier {
  static const String _lastCheckKey = 'last_update_check_ms';
  static const Duration _silentInterval = Duration(hours: 24);

  final SakuChatRepository _repository;

  String _currentVersion = '1.1.0';
  bool _preferArm64 = true;
  AppReleaseInfo? _availableRelease;
  bool _bannerDismissed = false;
  bool _isChecking = false;
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  String? _statusMessage;

  UpdateProvider(this._repository);

  String get currentVersion => _currentVersion;
  AppReleaseInfo? get availableRelease => _availableRelease;
  bool get hasUpdate => _availableRelease != null;
  bool get showBanner => _availableRelease != null && !_bannerDismissed;
  bool get isChecking => _isChecking;
  bool get isDownloading => _isDownloading;
  double get downloadProgress => _downloadProgress;
  String? get statusMessage => _statusMessage;

  Future<void> initAndCheckSilentlyIfDue() async {
    final appInfo = await NativeBridge.getAppInfo();
    _currentVersion = appInfo.versionName;
    _preferArm64 = appInfo.supportsArm64;
    notifyListeners();

    // Only auto-check on Android (desktop/tests stay 100% quiet)
    if (!NativeBridge.isAndroid) return;

    final lastMsStr = await _repository.getSetting(_lastCheckKey);
    final lastMs = int.tryParse(lastMsStr ?? '') ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs - lastMs < _silentInterval.inMilliseconds) return;

    await _repository.setSetting(_lastCheckKey, nowMs.toString());
    try {
      final release = await AppUpdaterService.checkForUpdate(
        currentVersion: _currentVersion,
        preferArm64: _preferArm64,
      );
      if (release != null) {
        _availableRelease = release;
        _bannerDismissed = false;
        notifyListeners();
      }
    } catch (_) {
      // Fail silently when offline — SakuChat remains 100% offline-first.
    }
  }

  /// Manual check triggered by user in Settings.
  Future<AppReleaseInfo?> checkNow() async {
    if (_isChecking) return _availableRelease;
    _isChecking = true;
    _statusMessage = null;
    notifyListeners();

    try {
      final appInfo = await NativeBridge.getAppInfo();
      _currentVersion = appInfo.versionName;
      _preferArm64 = appInfo.supportsArm64;

      final release = await AppUpdaterService.checkForUpdate(
        currentVersion: _currentVersion,
        preferArm64: _preferArm64,
      );
      await _repository.setSetting(
        _lastCheckKey,
        DateTime.now().millisecondsSinceEpoch.toString(),
      );

      _availableRelease = release;
      if (release != null) {
        _bannerDismissed = false;
        _statusMessage = 'Versi baru v${release.version} tersedia!';
      } else {
        _statusMessage = 'SakuChat v$_currentVersion sudah versi terbaru.';
      }
      return release;
    } catch (_) {
      _statusMessage =
          'Tidak bisa memeriksa update. Pastikan perangkat terhubung internet.';
      return null;
    } finally {
      _isChecking = false;
      notifyListeners();
    }
  }

  Future<String?> downloadAndInstall() async {
    final release = _availableRelease;
    if (release == null || _isDownloading) return null;

    _isDownloading = true;
    _downloadProgress = 0.0;
    _statusMessage = 'Mengunduh ${release.apkName}...';
    notifyListeners();

    try {
      await AppUpdaterService.downloadAndInstall(
        release,
        onProgress: (p) {
          _downloadProgress = p;
          notifyListeners();
        },
      );
      _statusMessage = 'Installer dibuka. Ikuti petunjuk Android untuk memperbarui.';
      return null;
    } catch (e) {
      final err = 'Gagal mengunduh/memasang update: $e';
      _statusMessage = err;
      return err;
    } finally {
      _isDownloading = false;
      notifyListeners();
    }
  }

  void dismissBanner() {
    _bannerDismissed = true;
    notifyListeners();
  }
}
