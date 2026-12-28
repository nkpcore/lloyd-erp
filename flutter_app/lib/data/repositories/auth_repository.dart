import 'dart:io';

import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../domain/models/attendance_models.dart';
import '../database/app_database.dart';
import '../services/background_sync_service.dart';
import '../services/erp_api_service.dart';
import '../services/secure_vault_service.dart';

class AuthRepository {
  AuthRepository({
    required this._vault,
    required this._api,
    required this._db,
    required this._bgSync,
    LocalAuthentication? localAuth,
  }) : _localAuth = localAuth ?? LocalAuthentication();

  final SecureVaultService _vault;
  final ErpApiService _api;
  final AppDatabase _db;
  final BackgroundSyncService _bgSync;
  final LocalAuthentication _localAuth;
  Future<bool>? _biometricInFlight;

  Future<bool> hasSession() => _vault.hasValidSession();
  Future<String> getUsername() => _vault.getUsername();
  Future<String> getDeviceId() => _vault.getOrCreateDeviceId();
  Future<bool> isAppLockEnabled() => _vault.isAppLockEnabled();
  Future<void> setAppLockEnabled(bool enabled) => _vault.setAppLockEnabled(enabled);
  Future<bool> isBiometricLoginEnabled() => _vault.isBiometricLoginEnabled();

  Future<bool> canUseBiometrics() async {
    if (!Platform.isAndroid && !Platform.isIOS) return false;
    try {
      return await _localAuth.canCheckBiometrics && await _localAuth.isDeviceSupported();
    } on PlatformException {
      return false;
    }
  }

  Future<bool> promptBiometric({required String reason}) {
    final existing = _biometricInFlight;
    if (existing != null) return existing;
    final future = _doPromptBiometric(reason: reason).whenComplete(() {
      _biometricInFlight = null;
    });
    _biometricInFlight = future;
    return future;
  }

  Future<bool> _doPromptBiometric({required String reason}) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } on PlatformException {
      return false;
    }
  }

  Future<bool> hasSavedBiometricLogin() async {
    if (!await _vault.isBiometricLoginEnabled()) return false;
    final pw = await _vault.getBiometricPasswordOptIn();
    final user = await _vault.getUsername();
    return user.isNotEmpty && pw != null && pw.isNotEmpty;
  }

  Future<void> forgetBiometricCredentials() => _vault.clearBiometricCredentials();

  Future<UserProfileInfo> signIn({
    required String username,
    required String password,
    bool saveForBiometric = false,
  }) async {
    final deviceId = await _vault.getOrCreateDeviceId();
    final pkg = await PackageInfo.fromPlatform();
    final result = await _api.login(
      username: username,
      password: password,
      deviceId: deviceId,
      appVersion: pkg.version,
    );
    if (saveForBiometric) {
      await _vault.saveBiometricPasswordOptIn(password);
    }
    await _bgSync.initializeAndSchedule();
    return result.profile;
  }

  Future<UserProfileInfo?> signInWithBiometric() async {
    if (!await hasSavedBiometricLogin()) return null;
    final verified = await promptBiometric(reason: 'Sign in to Lloyd Attendance');
    if (!verified) return null;
    final username = await _vault.getUsername();
    final password = await _vault.getBiometricPasswordOptIn();
    if (username.isEmpty || password == null || password.isEmpty) return null;
    return signIn(username: username, password: password, saveForBiometric: false);
  }

  Future<void> signOut() async {
    await _bgSync.cancelSync();
    await _vault.clearAuthSession();
    await _db.clearUserData(keepNotificationPrefs: true);
  }
}
