import 'dart:convert';

import 'package:dio/dio.dart';

class FleetConfig {
  const FleetConfig({
    this.minVersionCode = 1,
    this.minRecommendedVersionCode = 0,
    this.latestVersionName = '',
    this.otaChannel = 'stable',
    this.bannedStudents = const {},
    this.bannedDevices = const {},
    this.broadcastNotice,
    this.broadcastSeverity = 'info',
    this.broadcastExpiresAt,
    this.maintenanceMode = false,
    this.maintenanceMessage,
    this.downloadUrl,
    this.sha256,
    this.notificationsEnabled = true,
    this.telemetryEnabled = true,
    this.feedbackEnabled = true,
    this.forceRefreshIntervalMin = 60,
    this.defaultGoal = 75,
    this.supportUrl,
    this.featureFlags = const {},
  });

  final int minVersionCode;
  final int minRecommendedVersionCode;
  final String latestVersionName;
  final String otaChannel;
  final Set<String> bannedStudents;
  final Set<String> bannedDevices;
  final String? broadcastNotice;
  final String broadcastSeverity;
  final DateTime? broadcastExpiresAt;
  final bool maintenanceMode;
  final String? maintenanceMessage;
  final String? downloadUrl;
  final String? sha256;
  final bool notificationsEnabled;
  final bool telemetryEnabled;
  final bool feedbackEnabled;
  final int forceRefreshIntervalMin;
  final int defaultGoal;
  final String? supportUrl;
  final Map<String, bool> featureFlags;

  bool isFeatureEnabled(String key) => featureFlags[key] ?? true;

  String? get activeBroadcastNotice {
    final msg = broadcastNotice?.trim() ?? '';
    if (msg.isEmpty) return null;
    final exp = broadcastExpiresAt;
    if (exp != null && DateTime.now().toUtc().isAfter(exp.toUtc())) return null;
    return msg;
  }

  factory FleetConfig.fromJson(Map<String, dynamic> json) {
    Set<String> toLowerSet(Object? raw) {
      if (raw is! List) return const {};
      return raw.map((e) => e.toString().trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }

    int parseIntOr(Object? raw, int fallback) => raw is num
        ? raw.toInt()
        : int.tryParse(raw?.toString().trim() ?? '') ?? fallback;

    final parsedMin = parseIntOr(json['min_version_code'], 1);
    final parsedRec = parseIntOr(json['min_recommended_version_code'], 0);
    final parsedIv = parseIntOr(json['force_refresh_interval_min'], 60).clamp(15, 1440);
    final parsedGoal = parseIntOr(json['default_goal'], 75).clamp(0, 100);
    final rawFlags = json['feature_flags'];
    final flags = <String, bool>{};
    if (rawFlags is Map) {
      for (final entry in rawFlags.entries) {
        flags[entry.key.toString()] = entry.value != false;
      }
    }
    final rawExp = (json['broadcast_expires_at'] as String?)?.trim();
    final parsedExp = (rawExp != null && rawExp.isNotEmpty) ? DateTime.tryParse(rawExp) : null;
    final rawSev = (json['broadcast_severity'] as String?)?.trim().toLowerCase();
    final severity = (rawSev == 'warn' || rawSev == 'urgent') ? rawSev! : 'info';
    final rawCh = (json['ota_channel'] as String?)?.trim().toLowerCase();

    return FleetConfig(
      minVersionCode: parsedMin < 1 ? 1 : parsedMin,
      minRecommendedVersionCode: parsedRec < 0 ? 0 : parsedRec,
      latestVersionName: (json['latest_version_name'] as String?)?.trim() ?? '',
      otaChannel: rawCh == 'beta' ? 'beta' : 'stable',
      bannedStudents: toLowerSet(json['banned_students']),
      bannedDevices: toLowerSet(json['banned_devices']),
      broadcastNotice: (json['broadcast_notice'] as String?)?.trim(),
      broadcastSeverity: severity,
      broadcastExpiresAt: parsedExp,
      maintenanceMode: json['maintenance_mode'] == true,
      maintenanceMessage: (json['maintenance_message'] as String?)?.trim(),
      downloadUrl: (json['download_url'] as String?)?.trim(),
      sha256: (json['sha256'] as String?)?.trim(),
      notificationsEnabled: json['notifications_enabled'] != false,
      telemetryEnabled: json['telemetry_enabled'] != false,
      feedbackEnabled: json['feedback_enabled'] != false,
      forceRefreshIntervalMin: parsedIv,
      defaultGoal: parsedGoal,
      supportUrl: (json['support_url'] as String?)?.trim(),
      featureFlags: flags,
    );
  }
}

sealed class AccessDecision {
  const AccessDecision();
}

final class AccessAuthorized extends AccessDecision {
  const AccessAuthorized({this.broadcastNotice});
  final String? broadcastNotice;
}

final class AccessMaintenance extends AccessDecision {
  const AccessMaintenance(this.message);
  final String message;
}

final class AccessRevoked extends AccessDecision {
  const AccessRevoked(this.reason);
  final String reason;
}

final class AccessOutdatedVersion extends AccessDecision {
  const AccessOutdatedVersion({
    required this.minVersionCode,
    this.downloadUrl,
    this.sha256,
  });

  final int minVersionCode;
  final String? downloadUrl;
  final String? sha256;
}

class OtaReleaseInfo {
  const OtaReleaseInfo({
    required this.hasUpdate,
    required this.latestVersion,
    required this.currentVersion,
    required this.releaseNotes,
    this.downloadUrl,
    this.expectedSha256,
  });

  final bool hasUpdate;
  final String latestVersion;
  final String currentVersion;
  final String releaseNotes;
  final String? downloadUrl;
  final String? expectedSha256;
}

class FleetApiService {
  FleetApiService({
    Dio? dio,
    this.fleetBaseUrl = defaultFleetBaseUrl,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 6),
                receiveTimeout: const Duration(seconds: 10),
                headers: {'Accept': 'application/json'},
                validateStatus: (code) => code != null && code < 600,
              ),
            );

  static const String defaultFleetBaseUrl = 'https://lloyd-erp-sand.vercel.app';
  static const String githubLatestApi = 'https://api.github.com/repos/nkpcore/lloyd-erp/releases/latest';

  final Dio _dio;
  final String fleetBaseUrl;

  Future<FleetConfig?> fetchFleetConfig({required String appVersion}) async {
    try {
      final resp = await _dio.get<dynamic>(
        '${fleetBaseUrl.replaceAll(RegExp(r'/+$'), '')}/api/config',
        options: Options(headers: {'User-Agent': 'LloydERP-Flutter/$appVersion'}),
      );
      if (resp.statusCode != 200) return null;
      final raw = resp.data;
      if (raw is String && raw.trimLeft().startsWith('<')) return null;
      final map = raw is Map<String, dynamic> ? raw : jsonDecode(raw.toString()) as Map<String, dynamic>;
      return FleetConfig.fromJson(map);
    } on DioException {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Non-enumerating check of ONLY this device/student's ban status via POST /api/access-check.
  Future<({bool isBanned, String? reason})?> checkAccessStatus({
    required String deviceId,
    required int studentId,
    required String appVersion,
  }) async {
    if (deviceId.trim().isEmpty && studentId <= 0) return null;
    try {
      final resp = await _dio.post<dynamic>(
        '${fleetBaseUrl.replaceAll(RegExp(r'/+$'), '')}/api/access-check',
        data: {
          if (deviceId.trim().isNotEmpty) 'device_id': deviceId.trim(),
          if (studentId > 0) 'student_id': studentId,
        },
        options: Options(
          headers: {
            'Content-Type': 'application/json',
            'User-Agent': 'LloydERP-Flutter/$appVersion',
          },
        ),
      );
      if (resp.statusCode != 200) return null;
      final raw = resp.data;
      if (raw is String && raw.trimLeft().startsWith('<')) return null;
      final map = raw is Map<String, dynamic> ? raw : jsonDecode(raw.toString()) as Map<String, dynamic>;
      return (
        isBanned: map['is_banned'] == true,
        reason: (map['reason'] as String?)?.trim(),
      );
    } on DioException {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Checks fleet /api/ota first (avoids campus NAT 60 req/hr GitHub limit),
  /// falling back to GitHub Releases API while still extracting asset digest / .sha256.
  Future<OtaReleaseInfo> checkForUpdates({required String currentVersion}) async {
    final cleanCurrent = currentVersion.replaceFirst(RegExp(r'^v'), '').split('+').first;
    final base = fleetBaseUrl.replaceAll(RegExp(r'/+$'), '');

    try {
      final resp = await _dio.get<dynamic>(
        '$base/api/ota',
        queryParameters: {'current_version': cleanCurrent},
        options: Options(headers: {'User-Agent': 'LloydERP-Flutter/$cleanCurrent'}),
      );
      if (resp.statusCode == 200 && resp.data is Map<String, dynamic>) {
        final data = resp.data as Map<String, dynamic>;
        return OtaReleaseInfo(
          hasUpdate: data['has_update'] == true,
          latestVersion: (data['latest_version'] as String?) ?? cleanCurrent,
          currentVersion: cleanCurrent,
          releaseNotes: (data['release_notes'] as String?) ?? '',
          downloadUrl: (data['download_url'] as String?)?.trim(),
          expectedSha256: _normalizeHash(data['sha256'] as String?),
        );
      }
    } on DioException {
      // Fall through to GitHub fallback.
    }

    try {
      final gh = await _dio.get<dynamic>(
        githubLatestApi,
        options: Options(headers: {'Accept': 'application/vnd.github+json'}),
      );
      if (gh.statusCode == 200 && gh.data is Map<String, dynamic>) {
        final data = gh.data as Map<String, dynamic>;
        final tag = ((data['tag_name'] as String?) ?? '').replaceFirst(RegExp(r'^v'), '');
        final assets = (data['assets'] as List<dynamic>?)?.whereType<Map<String, dynamic>>().toList() ?? [];
        Map<String, dynamic>? apkAsset;
        for (final a in assets) {
          final name = ((a['name'] as String?) ?? '').toLowerCase();
          if (name.endsWith('.apk') && name.contains('arm64')) {
            apkAsset = a;
            break;
          }
        }
        apkAsset ??= assets.cast<Map<String, dynamic>?>().firstWhere(
              (a) => ((a?['name'] as String?) ?? '').toLowerCase().endsWith('.apk'),
              orElse: () => null,
            );
        String? sha256 = _normalizeHash(apkAsset?['digest'] as String?);
        if (sha256 == null) {
          final shaAsset = assets.cast<Map<String, dynamic>?>().firstWhere(
                (a) => ((a?['name'] as String?) ?? '').toLowerCase().endsWith('.sha256'),
                orElse: () => null,
              );
          final shaUrl = shaAsset?['browser_download_url'] as String?;
          if (shaUrl != null && shaUrl.startsWith('https://')) {
            final shaResp = await _dio.get<String>(shaUrl, options: Options(responseType: ResponseType.plain));
            if (shaResp.statusCode == 200 && shaResp.data != null) {
              sha256 = _normalizeHash(shaResp.data!.trim().split(RegExp(r'\s+')).first);
            }
          }
        }

        final isNewer = isNewerSemver(tag, cleanCurrent);
        return OtaReleaseInfo(
          hasUpdate: isNewer && apkAsset != null,
          latestVersion: tag.isNotEmpty ? tag : cleanCurrent,
          currentVersion: cleanCurrent,
          releaseNotes: (data['body'] as String?) ?? '',
          downloadUrl: apkAsset?['browser_download_url'] as String?,
          expectedSha256: sha256,
        );
      }
    } on DioException {
      // Return safe no-update error state below.
    }

    return OtaReleaseInfo(
      hasUpdate: false,
      latestVersion: cleanCurrent,
      currentVersion: cleanCurrent,
      releaseNotes: 'Unable to reach update server right now.',
    );
  }

  Future<void> sendTelemetry({
    required String deviceId,
    required int studentId,
    required String studentName,
    required String appVersion,
    required int versionCode,
    required String osVersion,
    required String deviceModel,
    String? section,
    String? semester,
    int? attendanceGoal,
    String? homeLayout,
    String? themeMode,
    String? paletteId,
    bool? appLockEnabled,
    bool? notificationsEnabled,
    bool? widgetEnabled,
    int? sdkInt,
    String? abi,
    String? installSource,
    bool? lastSyncOk,
    int? syncErrorCount,
  }) async {
    final base = fleetBaseUrl.replaceAll(RegExp(r'/+$'), '');
    try {
      await _dio.post<dynamic>(
        '$base/api/telemetry',
        data: {
          'device_id': deviceId,
          'student_id': studentId,
          'student_name': studentName,
          'app_version': appVersion,
          'version_code': versionCode,
          'os_version': osVersion,
          'device_model': deviceModel,
          'timestamp': DateTime.now().toUtc().toIso8601String(),
          if (section != null && section.trim().isNotEmpty) 'section': section.trim(),
          if (semester != null && semester.trim().isNotEmpty) 'semester': semester.trim(),
          if (attendanceGoal != null) 'attendance_goal': attendanceGoal.clamp(0, 100),
          if (homeLayout != null && homeLayout.isNotEmpty) 'home_layout': homeLayout,
          if (themeMode != null && themeMode.isNotEmpty) 'theme_mode': themeMode,
          if (paletteId != null && paletteId.isNotEmpty) 'palette_id': paletteId,
          'app_lock_enabled': ?appLockEnabled,
          'notifications_enabled': ?notificationsEnabled,
          'widget_enabled': ?widgetEnabled,
          'sdk_int': ?sdkInt,
          if (abi != null && abi.trim().isNotEmpty) 'abi': abi.trim(),
          if (installSource != null && installSource.trim().isNotEmpty) 'install_source': installSource.trim(),
          'last_sync_ok': ?lastSyncOk,
          'sync_error_count': ?syncErrorCount,
        },
        options: Options(headers: {'Content-Type': 'application/json'}),
      );
    } on DioException {
      // Telemetry is strictly best-effort.
    }
  }

  Future<({String id, String submittedAt})> submitFeedback({
    required String message,
    required String category,
    required int studentId,
    required String appVersion,
    required String deviceModel,
  }) async {
    final base = fleetBaseUrl.replaceAll(RegExp(r'/+$'), '');
    final resp = await _dio.post<dynamic>(
      '$base/api/feedback',
      data: {
        'message': message.trim(),
        'category': category,
        if (studentId > 0) 'student_id': studentId,
        'app_version': appVersion,
        'device_model': deviceModel,
      },
      options: Options(headers: {'Content-Type': 'application/json'}),
    );
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      throw Exception('Feedback submission failed (HTTP ${resp.statusCode}).');
    }
    final map = resp.data is Map<String, dynamic> ? resp.data as Map<String, dynamic> : <String, dynamic>{};
    return (
      id: (map['id'] ?? '').toString(),
      submittedAt: (map['submitted_at'] ?? '').toString(),
    );
  }

  static AccessDecision evaluateAccess({
    required FleetConfig? config,
    required String deviceId,
    required int studentId,
    required int currentVersionCode,
    Set<String> localBannedDevices = const {},
    Set<String> localBannedStudents = const {},
  }) {
    final devKey = deviceId.trim().toLowerCase();
    final stuKey = studentId > 0 ? studentId.toString() : '';

    if (devKey.isNotEmpty && localBannedDevices.contains(devKey)) {
      return const AccessRevoked('This device has been restricted.');
    }
    if (stuKey.isNotEmpty && localBannedStudents.contains(stuKey)) {
      return const AccessRevoked('This student account has been restricted.');
    }
    if (config == null) return const AccessAuthorized();

    if (config.maintenanceMode) {
      return AccessMaintenance(
        config.maintenanceMessage?.isNotEmpty == true
            ? config.maintenanceMessage!
            : 'Service is undergoing maintenance. Please try again shortly.',
      );
    }
    if (devKey.isNotEmpty && config.bannedDevices.contains(devKey)) {
      return const AccessRevoked('This device has been restricted.');
    }
    if (stuKey.isNotEmpty && config.bannedStudents.contains(stuKey)) {
      return const AccessRevoked('This student account has been restricted.');
    }
    if (currentVersionCode < config.minVersionCode) {
      return AccessOutdatedVersion(
        minVersionCode: config.minVersionCode,
        downloadUrl: config.downloadUrl,
        sha256: config.sha256,
      );
    }
    return AccessAuthorized(broadcastNotice: config.activeBroadcastNotice);
  }

  /// Validates an OTA APK URL strictly before handing it off to the native installer.
  static bool validateDownloadUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return false;
    final trimmed = rawUrl.trim();
    if (trimmed.contains('\\')) return false;
    final lower = trimmed.toLowerCase();
    if (lower.contains('%2e') || lower.contains('%2f') || lower.contains('%5c')) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    if (uri.userInfo.isNotEmpty) return false;
    if (uri.hasPort && uri.port != 443) return false;
    final host = uri.host.toLowerCase();
    const allowedHosts = {
      'github.com',
      'objects.githubusercontent.com',
      'objects.githubassets.com',
      'releases.githubusercontent.com',
      'release-assets.githubusercontent.com',
      'github-releases.githubusercontent.com',
      'lloyd-erp-sand.vercel.app',
    };
    if (!allowedHosts.contains(host)) return false;
    if (uri.pathSegments.any((seg) => seg == '..' || seg == '.')) return false;
    final lowerPath = uri.path.toLowerCase();
    if (host == 'github.com') {
      return lowerPath.startsWith('/nkpcore/lloyd-erp/releases/download/') && lowerPath.endsWith('.apk');
    }
    if (host == 'lloyd-erp-sand.vercel.app') {
      return lowerPath == '/api/ota/download' || lowerPath == '/ota/download' || lowerPath.endsWith('.apk');
    }
    return true;
  }

  /// Semver comparison honoring prerelease precedence (e.g. 2.0.0-beta.1 < 2.0.0).
  static bool isNewerSemver(String candidate, String current) {
    final candClean = candidate.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first;
    final currClean = current.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first;
    if (candClean.isEmpty) return false;

    final candParts = candClean.split('-');
    final currParts = currClean.split('-');
    final corePattern = RegExp(r'^\d+(\.\d+)*$');
    if (!corePattern.hasMatch(candParts.first)) return false;
    if (!corePattern.hasMatch(currParts.first)) return true;

    List<int> parseCore(String v) {
      final nums = v.split('.').map((p) => int.tryParse(p) ?? 0).toList();
      while (nums.length < 3) {
        nums.add(0);
      }
      return nums;
    }

    final a = parseCore(candParts.first);
    final b = parseCore(currParts.first);
    for (var i = 0; i < 3; i++) {
      if (a[i] > b[i]) return true;
      if (a[i] < b[i]) return false;
    }

    final aPre = candParts.length > 1 ? candParts.sublist(1).join('-') : '';
    final bPre = currParts.length > 1 ? currParts.sublist(1).join('-') : '';
    if (aPre.isEmpty && bPre.isNotEmpty) return true;
    if (aPre.isNotEmpty && bPre.isEmpty) return false;
    if (aPre == bPre) return false;

    final aIds = aPre.split('.');
    final bIds = bPre.split('.');
    final len = aIds.length > bIds.length ? aIds.length : bIds.length;
    for (var i = 0; i < len; i++) {
      if (i >= aIds.length) return false;
      if (i >= bIds.length) return true;
      final ai = int.tryParse(aIds[i]);
      final bi = int.tryParse(bIds[i]);
      if (ai != null && bi != null) {
        if (ai != bi) return ai > bi;
      } else if (ai != null) {
        return false;
      } else if (bi != null) {
        return true;
      } else {
        final cmp = aIds[i].compareTo(bIds[i]);
        if (cmp != 0) return cmp > 0;
      }
    }
    return false;
  }

  String? _normalizeHash(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final clean = raw.trim().toLowerCase().replaceFirst(RegExp(r'^sha256:'), '');
    return RegExp(r'^[0-9a-f]{64}$').hasMatch(clean) ? clean : null;
  }
}
