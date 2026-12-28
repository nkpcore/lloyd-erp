import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Process-wide cross-isolate refresh-token lock.
/// On Android, delegates to AuthLockPlugin (registered via GeneratedPluginRegistrant
/// across BOTH MainActivity and headless WorkManager engines).
/// Never silently degrades PlatformException to an isolate-local lock on Android.
class AuthLockService {
  AuthLockService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('com.lloyd.attendance/auth_lock');

  final MethodChannel _channel;
  Completer<void>? _localLock;

  Future<T> runExclusive<T>(Future<T> Function() action) async {
    if (!Platform.isAndroid) {
      return _runLocalExclusive(action);
    }

    final leaseToken = await _channel.invokeMethod<String>('acquire', {'timeoutMs': 15000});
    if (leaseToken == null) {
      throw TimeoutException('Timed out waiting for auth refresh lock.');
    }

    try {
      return await action();
    } finally {
      try {
        await _channel.invokeMethod<bool>('release', {'token': leaseToken});
      } on PlatformException {
        // Lease expires automatically in Kotlin after MAX_LEASE_MS (50s).
      }
    }
  }

  Future<T> _runLocalExclusive<T>(Future<T> Function() action) async {
    while (_localLock != null) {
      await _localLock!.future;
    }
    final gate = Completer<void>();
    _localLock = gate;
    try {
      return await action();
    } finally {
      _localLock = null;
      gate.complete();
    }
  }
}
