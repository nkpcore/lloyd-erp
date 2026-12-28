import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../database/app_database.dart';
import 'secure_vault_service.dart';

/// Executes one-time crash-safe migration from Kotlin v1.0.x storage to Flutter v2.0.0.
class LegacyMigrationService {
  LegacyMigrationService({
    required this._vault,
    required AppDatabase database,
    MethodChannel? channel,
  })  : _db = database,
        _channel = channel ?? const MethodChannel('com.lloyd.attendance/legacy_migration');

  final SecureVaultService _vault;
  final AppDatabase _db;
  final MethodChannel _channel;
  Future<void>? _inFlight;

  Future<void> runIfNeeded() {
    final existing = _inFlight;
    if (existing != null) return existing;
    final future = _run().whenComplete(() => _inFlight = null);
    _inFlight = future;
    return future;
  }

  Future<void> _run() async {
    if (!Platform.isAndroid) return;
    final alreadyMigrated = await _db.getMeta('legacy_v1_migrated');
    final cleanupDone = await _db.getMeta('legacy_cleanup_done');
    if (alreadyMigrated == 'true') {
      if (cleanupDone != 'true') {
        await _tryAcknowledge();
      }
      return;
    }

    Map<Object?, Object?>? raw;
    try {
      raw = await _channel.invokeMethod<Map<Object?, Object?>>('readLegacyState');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }

    if (raw == null || raw['alreadyMigrated'] == true) {
      await _db.setMeta('legacy_v1_migrated', 'true');
      await _db.setMeta('legacy_cleanup_done', 'true');
      return;
    }

    if (raw['hasLegacyData'] != true) {
      await _db.setMeta('legacy_v1_migrated', 'true');
      await _tryAcknowledge();
      return;
    }

    final canonicalDeviceId = _asString(raw['canonicalDeviceId']);
    if (canonicalDeviceId.isNotEmpty) {
      await _vault.setDeviceId(canonicalDeviceId);
    }

    final refreshToken = _asString(raw['refreshToken']);
    if (refreshToken.isNotEmpty) {
      await _vault.setRefreshToken(refreshToken);
    }

    final verifiedStudentId = _asInt(raw['verifiedStudentId']);
    if (verifiedStudentId > 0) {
      await _vault.setVerifiedStudentId(verifiedStudentId);
    }

    final username = _asString(raw['username']);
    if (username.isNotEmpty) {
      await _vault.setUsername(username);
    }

    final appLock = _asNullableBool(raw['appLockEnabled']);
    if (appLock != null) await _vault.setAppLockEnabled(appLock);

    final bioLogin = _asNullableBool(raw['biometricLoginEnabled']);
    if (bioLogin != null) await _vault.setBiometricLoginEnabled(bioLogin);

    final section = _asString(raw['selectedSection']);
    if (section.isNotEmpty) await _db.setMeta('selected_section', section);

    final notifEnabled = _asNullableBool(raw['notificationEnabled']);
    if (notifEnabled != null) {
      await _db.setMeta('notification_enabled', notifEnabled ? 'true' : 'false');
    }

    final onboarding = _asNullableBool(raw['onboardingCompleted']);
    if (onboarding != null) {
      await _db.setMeta('onboarding_completed', onboarding ? 'true' : 'false');
    }

    final dismissedVer = _asString(raw['lastDismissedUpdateVersion']);
    if (dismissedVer.isNotEmpty) {
      await _db.setMeta('last_dismissed_update_version', dismissedVer);
    }

    final bootstrapComplete = _asNullableBool(raw['bootstrapComplete']) ?? false;
    await _db.setMeta('bootstrap_complete', bootstrapComplete ? 'true' : 'false');

    final bootstrapTs = _asInt(raw['bootstrapTimestamp']);
    if (bootstrapTs > 0) await _db.setMeta('bootstrap_timestamp', bootstrapTs.toString());

    final lastEmpty = _asInt(raw['lastEmptyBootstrapAttempt']);
    if (lastEmpty > 0) await _db.setMeta('last_empty_bootstrap_attempt', lastEmpty.toString());

    final lastSeenId = _asInt(raw['lastSeenAttendanceId']);
    if (lastSeenId > 0) await _db.setMeta('last_seen_attendance_id', lastSeenId.toString());

    final seenIds = ((raw['seenAttendanceIds'] is List) ? (raw['seenAttendanceIds'] as List) : const [])
        .whereType<String>()
        .toList();
    if (seenIds.isNotEmpty) {
      await _db.recordSeenIds(seenIds);
    }

    final deliveredIds = ((raw['deliveredAttendanceIds'] is List) ? (raw['deliveredAttendanceIds'] as List) : const [])
        .whereType<String>()
        .toList();
    if (deliveredIds.isNotEmpty) {
      await _db.recordSeenIds(deliveredIds, delivered: true);
    }

    final eventsJson = _asString(raw['notificationEventsJson']);
    if (eventsJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(eventsJson);
        if (decoded is List) {
          for (final entry in decoded.take(50)) {
            if (entry is! Map) continue;
            await _db.appendNotificationEvent(
              attendanceId: _asInt(entry['id']),
              subjectName: _asString(entry['subject']),
              status: _asString(entry['status']),
              timestampMs: _asInt(entry['timestamp']),
              delivered: _asNullableBool(entry['delivered']) ?? false,
              attendanceDate: _asString(entry['date']),
            );
          }
        }
      } on FormatException {
        // Ignore corrupt legacy notification event log.
      }
    }

    final cachedFleet = _asString(raw['cachedFleetConfig']);
    if (cachedFleet.isNotEmpty) {
      await _db.setMeta('fleet_config_json', cachedFleet);
    }

    final bannedDevices = ((raw['localBannedDevices'] is List) ? (raw['localBannedDevices'] as List) : const [])
        .whereType<String>()
        .toList();
    if (bannedDevices.isNotEmpty) {
      await _db.setMeta('local_banned_devices', jsonEncode(bannedDevices));
    }

    final bannedStudents = ((raw['localBannedStudents'] is List) ? (raw['localBannedStudents'] as List) : const [])
        .whereType<String>()
        .toList();
    if (bannedStudents.isNotEmpty) {
      await _db.setMeta('local_banned_students', jsonEncode(bannedStudents));
    }

    // Commit import flag before acknowledging wipe; retry cleanup on next launch if ack fails.
    await _db.setMeta('legacy_v1_migrated', 'true');
    await _tryAcknowledge();
  }

  Future<void> _tryAcknowledge() async {
    try {
      final ok = await _channel.invokeMethod<bool>('acknowledgeMigration');
      if (ok == true) {
        await _db.setMeta('legacy_cleanup_done', 'true');
      }
    } on PlatformException {
      // Will retry cleanup on next launch because legacy_cleanup_done stays unset.
    } on MissingPluginException {
      // Non-fatal in test environments.
    }
  }

  static String _asString(Object? v) => v is String ? v.trim() : '';

  static int _asInt(Object? v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim()) ?? 0;
    return 0;
  }

  static bool? _asNullableBool(Object? v) {
    if (v is bool) return v;
    if (v is String) {
      final l = v.trim().toLowerCase();
      if (l == 'true') return true;
      if (l == 'false') return false;
    }
    return null;
  }
}
