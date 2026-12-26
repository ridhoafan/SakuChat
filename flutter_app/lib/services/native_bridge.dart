import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class NativeAppInfo {
  final String versionName;
  final int versionCode;
  final List<String> abis;
  final String cacheDir;

  const NativeAppInfo({
    required this.versionName,
    required this.versionCode,
    required this.abis,
    required this.cacheDir,
  });

  bool get supportsArm64 => abis.contains('arm64-v8a');
}

class NativeBridge {
  static const MethodChannel _channel = MethodChannel('id.sakuchat/native');
  static bool _handlerRegistered = false;
  static void Function(Map<String, dynamic> payload)? _shareListener;

  static bool get isAndroid => !kIsWeb && Platform.isAndroid;

  /// Registers listener for live warm-start Android Share intents (`ACTION_SEND`).
  static void setShareListener(
    void Function(Map<String, dynamic> payload)? listener,
  ) {
    _shareListener = listener;
    if (!_handlerRegistered && isAndroid) {
      _handlerRegistered = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onShareReceived' && call.arguments is Map) {
          final payload = Map<String, dynamic>.from(call.arguments as Map);
          _shareListener?.call(payload);
        }
      });
    }
  }

  /// Fetches any buffered Share intent received during cold start.
  static Future<Map<String, dynamic>?> getInitialShare() async {
    if (!isAndroid) return null;
    try {
      final result = await _channel.invokeMethod<Object?>('getInitialShare');
      if (result is Map) {
        return Map<String, dynamic>.from(result);
      }
      return null;
    } catch (e) {
      debugPrint('NativeBridge.getInitialShare skipped: $e');
      return null;
    }
  }

  /// Returns installed version, supported ABIs, and cacheDir without extra plugins.
  static Future<NativeAppInfo> getAppInfo() async {
    if (!isAndroid) {
      return NativeAppInfo(
        versionName: '1.1.0',
        versionCode: 2,
        abis: const ['arm64-v8a'],
        cacheDir: Directory.systemTemp.path,
      );
    }
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>('getAppInfo');
      if (raw != null) {
        return NativeAppInfo(
          versionName: (raw['versionName'] as String?) ?? '1.1.0',
          versionCode: (raw['versionCode'] as num?)?.toInt() ?? 2,
          abis: (raw['abis'] as List?)?.cast<String>() ?? const ['arm64-v8a'],
          cacheDir: (raw['cacheDir'] as String?) ?? Directory.systemTemp.path,
        );
      }
    } catch (e) {
      debugPrint('NativeBridge.getAppInfo fallback: $e');
    }
    return NativeAppInfo(
      versionName: '1.1.0',
      versionCode: 2,
      abis: const ['arm64-v8a'],
      cacheDir: Directory.systemTemp.path,
    );
  }

  /// Launches Android's native Package Installer for a downloaded APK inside cacheDir/updates/.
  static Future<void> installApk(String filePath) async {
    if (!isAndroid) {
      throw UnsupportedError('Instalasi APK otomatis hanya tersedia di Android.');
    }
    await _channel.invokeMethod<bool>('installApk', {'filePath': filePath});
  }
}
