import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Hardware-backed secure vault built on flutter_secure_storage v11.
///
/// Security split:
/// - Auth secrets (tokens, verified student id, username, opt-in credential) live in
///   the encrypted Keystore namespace `lloyd_v2_auth_vault` (`resetOnError: true`).
/// - Non-secret device continuity & lock policy flags (`canonical_device_id`,
///   `app_lock_enabled`, `bio_login_enabled`) live in `SharedPreferences` so a
///   transient Keystore error can NEVER rotate device_id (bypassing bans) or
///   silently disable App Lock (fail-open bypass).
class SecureVaultService {
  SecureVaultService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(
                storageNamespace: 'lloyd_v2_auth_vault',
                resetOnError: true,
              ),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  static const String _kAccessToken = 'access_token';
  static const String _kRefreshToken = 'refresh_token';
  static const String _kVerifiedStudentId = 'verified_student_id';
  static const String _kUsername = 'username';
  static const String _kBioPassword = 'bio_password_opt_in';

  static const String _kCanonicalDeviceId = 'lloyd_canonical_device_id';
  static const String _kAppLockEnabled = 'lloyd_app_lock_enabled';
  static const String _kBioLoginEnabled = 'lloyd_bio_login_enabled';

  final FlutterSecureStorage _storage;
  final Uuid _uuid = const Uuid();
  Future<String>? _deviceIdInFlight;

  Future<String?> _safeRead(String key) async {
    try {
      return await _storage.read(key: key);
    } on PlatformException {
      try {
        await _storage.delete(key: key);
      } on PlatformException {
        // Ignore secondary failure.
      }
      return null;
    }
  }

  Future<void> _safeWrite(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } on PlatformException {
      // Surface cleanly as a no-op if Keystore transiently refuses write; caller validates auth state.
    }
  }

  Future<void> _safeDelete(String key) async {
    try {
      await _storage.delete(key: key);
    } on PlatformException {
      // Ignore delete error on corrupted key.
    }
  }

  Future<String?> getAccessToken() => _safeRead(_kAccessToken);

  Future<void> setAccessToken(String? token) async {
    if (token == null || token.isEmpty) {
      await _safeDelete(_kAccessToken);
    } else {
      await _safeWrite(_kAccessToken, token);
    }
  }

  Future<String?> getRefreshToken() => _safeRead(_kRefreshToken);

  Future<void> setRefreshToken(String? token) async {
    if (token == null || token.isEmpty) {
      await _safeDelete(_kRefreshToken);
    } else {
      await _safeWrite(_kRefreshToken, token);
    }
  }

  Future<int> getVerifiedStudentId() async {
    final raw = await _safeRead(_kVerifiedStudentId);
    return int.tryParse(raw ?? '') ?? 0;
  }

  Future<void> setVerifiedStudentId(int studentId) async {
    if (studentId <= 0) {
      await _safeDelete(_kVerifiedStudentId);
    } else {
      await _safeWrite(_kVerifiedStudentId, studentId.toString());
    }
  }

  Future<String> getUsername() async => (await _safeRead(_kUsername)) ?? '';

  Future<void> setUsername(String username) async {
    final trimmed = username.trim();
    if (trimmed.isEmpty) {
      await _safeDelete(_kUsername);
    } else {
      await _safeWrite(_kUsername, trimmed);
    }
  }

  Future<String> getOrCreateDeviceId() {
    final existingCall = _deviceIdInFlight;
    if (existingCall != null) return existingCall;
    final future = _resolveDeviceId().whenComplete(() => _deviceIdInFlight = null);
    _deviceIdInFlight = future;
    return future;
  }

  Future<String> _resolveDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_kCanonicalDeviceId);
    if (existing != null && existing.trim().isNotEmpty) {
      return existing.trim();
    }
    final fresh = _uuid.v4();
    await prefs.setString(_kCanonicalDeviceId, fresh);
    return fresh;
  }

  Future<void> setDeviceId(String deviceId) async {
    final trimmed = deviceId.trim();
    if (trimmed.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCanonicalDeviceId, trimmed);
  }

  Future<bool> isAppLockEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kAppLockEnabled) ?? false;
  }

  Future<void> setAppLockEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAppLockEnabled, enabled);
  }

  Future<bool> isBiometricLoginEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kBioLoginEnabled) ?? false;
  }

  Future<void> setBiometricLoginEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kBioLoginEnabled, enabled);
  }

  Future<void> saveBiometricPasswordOptIn(String password) async {
    if (password.isEmpty) return;
    await _safeWrite(_kBioPassword, password);
    await setBiometricLoginEnabled(true);
  }

  Future<String?> getBiometricPasswordOptIn() => _safeRead(_kBioPassword);

  Future<void> clearBiometricCredentials() async {
    await _safeDelete(_kBioPassword);
    await setBiometricLoginEnabled(false);
  }

  Future<bool> hasValidSession() async {
    final refresh = await getRefreshToken();
    final access = await getAccessToken();
    return (refresh != null && refresh.isNotEmpty) || (access != null && access.isNotEmpty);
  }

  /// Clears auth tokens AND any saved opt-in password while preserving canonical device_id.
  Future<void> clearAuthSession() async {
    await _safeDelete(_kAccessToken);
    await _safeDelete(_kRefreshToken);
    await _safeDelete(_kVerifiedStudentId);
    await _safeDelete(_kUsername);
    await _safeDelete(_kBioPassword);
    await setBiometricLoginEnabled(false);
  }
}
