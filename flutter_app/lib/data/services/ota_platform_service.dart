import 'dart:io';

import 'package:flutter/services.dart';

class OtaPlatformService {
  OtaPlatformService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('com.lloyd.attendance/ota');

  final MethodChannel _channel;

  Future<String> downloadAndInstall({
    required String downloadUrl,
    required String expectedSha256,
    void Function(double progress)? onProgress,
    void Function(String status, String? message)? onStatus,
  }) async {
    if (!Platform.isAndroid) {
      throw UnsupportedError('Direct APK installation is supported on Android only.');
    }

    var keepHandlerForSession = false;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onProgress' && onProgress != null) {
        final progress = (call.arguments as num?)?.toDouble() ?? 0.0;
        onProgress(progress.clamp(0.0, 1.0));
      } else if (call.method == 'onInstallStatus') {
        final map = call.arguments is Map ? call.arguments as Map : const {};
        final status = (map['status'] ?? '').toString();
        final message = map['message']?.toString();
        if (status.isNotEmpty && onStatus != null) onStatus(status, message);
        if (status == 'success' || status == 'failed') {
          _channel.setMethodCallHandler(null);
        }
      }
    });

    try {
      final result = await _channel.invokeMethod<String>(
        'downloadAndInstall',
        {
          'downloadUrl': downloadUrl,
          'expectedSha256': expectedSha256,
        },
      );
      final normalized = result ?? 'started';
      keepHandlerForSession = normalized == 'session_committed' && onStatus != null;
      return normalized;
    } finally {
      if (!keepHandlerForSession) {
        _channel.setMethodCallHandler(null);
      }
    }
  }
}
