import 'dart:async';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../data/database/app_database.dart';
import '../../data/repositories/attendance_repository.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/services/auth_lock_service.dart';
import '../../data/services/background_sync_service.dart';
import '../../data/services/erp_api_service.dart';
import '../../data/services/fleet_api_service.dart';
import '../../data/services/legacy_migration_service.dart';
import '../../data/services/notification_service.dart';
import '../../data/services/ota_platform_service.dart';
import '../../data/services/receipt_print_service.dart';
import '../../data/services/secure_vault_service.dart';
import '../../data/services/syllabus_asset_service.dart';
import '../../data/services/widget_sync_service.dart';
import '../../domain/models/attendance_models.dart';
import 'haptics/lloyd_haptics.dart';
import 'theme/lloyd_theme.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final secureVaultProvider = Provider<SecureVaultService>((ref) => SecureVaultService());
final authLockProvider = Provider<AuthLockService>((ref) => AuthLockService());
final notificationServiceProvider = Provider<NotificationService>((ref) {
  final service = NotificationService();
  ref.onDispose(service.dispose);
  return service;
});
final widgetSyncServiceProvider = Provider<WidgetSyncService>((ref) => WidgetSyncService());
final backgroundSyncServiceProvider = Provider<BackgroundSyncService>((ref) => BackgroundSyncService());
final otaPlatformServiceProvider = Provider<OtaPlatformService>((ref) => OtaPlatformService());
final receiptPrintServiceProvider = Provider<ReceiptPrintService>((ref) => ReceiptPrintService());
final syllabusAssetServiceProvider = Provider<SyllabusAssetService>((ref) => SyllabusAssetService());

final legacyMigrationServiceProvider = Provider<LegacyMigrationService>((ref) {
  return LegacyMigrationService(
    vault: ref.watch(secureVaultProvider),
    database: ref.watch(appDatabaseProvider),
  );
});

final erpApiServiceProvider = Provider<ErpApiService>((ref) {
  return ErpApiService(
    vault: ref.watch(secureVaultProvider),
    authLock: ref.watch(authLockProvider),
  );
});

final fleetApiServiceProvider = Provider<FleetApiService>((ref) => FleetApiService());

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepository(
    db: ref.watch(appDatabaseProvider),
    api: ref.watch(erpApiServiceProvider),
    vault: ref.watch(secureVaultProvider),
    notifications: ref.watch(notificationServiceProvider),
    widgetSync: ref.watch(widgetSyncServiceProvider),
  );
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    vault: ref.watch(secureVaultProvider),
    api: ref.watch(erpApiServiceProvider),
    db: ref.watch(appDatabaseProvider),
    bgSync: ref.watch(backgroundSyncServiceProvider),
  );
});

enum AppSessionStatus { loading, unauthenticated, locked, authenticated }

/// Light-mode first theme mode controller (defaults to [ThemeMode.light]).
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    Future.microtask(_load);
    return ThemeMode.light;
  }

  Future<void> _load() async {
    final saved = await ref.read(appDatabaseProvider).getMeta('theme_mode');
    state = switch (saved) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    final raw = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await ref.read(appDatabaseProvider).setMeta('theme_mode', raw);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

/// Persisted color palette controller (Honey Linen, Matcha Sage, Terracotta, Cobalt Ink, Plum Dusk).
class AppPaletteNotifier extends Notifier<AppPalette> {
  @override
  AppPalette build() {
    Future.microtask(_load);
    return AppPalette.honeyLinen;
  }

  Future<void> _load() async {
    final saved = await ref.read(appDatabaseProvider).getMeta('app_palette');
    if (saved != null && saved.isNotEmpty) {
      state = AppPalette.fromId(saved);
    }
  }

  Future<void> setPalette(AppPalette palette) async {
    state = palette;
    await ref.read(appDatabaseProvider).setMeta('app_palette', palette.id);
  }
}

final appPaletteProvider = NotifierProvider<AppPaletteNotifier, AppPalette>(AppPaletteNotifier.new);

/// Optional Dynamic Material You toggle (defaults to false to keep Honey Linen brand default).
class DynamicColorNotifier extends Notifier<bool> {
  @override
  bool build() {
    Future.microtask(_load);
    return false;
  }

  Future<void> _load() async {
    final saved = await ref.read(appDatabaseProvider).getMeta('dynamic_color_enabled');
    state = saved == 'true';
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    await ref.read(appDatabaseProvider).setMeta('dynamic_color_enabled', enabled ? 'true' : 'false');
  }
}

final dynamicColorProvider = NotifierProvider<DynamicColorNotifier, bool>(DynamicColorNotifier.new);

/// User-selectable Homepage layout variants, persisted in Drift `sync_meta`.
enum HomeLayout {
  editorial('editorial', 'Editorial', 'Balanced card & ledger'),
  minimal('minimal', 'Minimal', 'Pure unboxed timetable'),
  dial('dial', 'Dial', 'Arc gauge & tile grid'),
  focus('focus', 'Focus', 'Below-goal triage first');

  const HomeLayout(this.id, this.label, this.subtitle);

  final String id;
  final String label;
  final String subtitle;

  static HomeLayout fromId(String? id) => HomeLayout.values.firstWhere(
        (l) => l.id == id,
        orElse: () => HomeLayout.editorial,
      );
}

class HomeLayoutNotifier extends Notifier<HomeLayout> {
  static const String metaKey = 'home_layout';

  @override
  HomeLayout build() {
    Future.microtask(_load);
    return HomeLayout.editorial;
  }

  Future<void> _load() async {
    final saved = await ref.read(appDatabaseProvider).getMeta(metaKey);
    if (saved != null && saved.isNotEmpty) {
      state = HomeLayout.fromId(saved);
    }
  }

  Future<void> setLayout(HomeLayout layout) async {
    state = layout;
    await ref.read(appDatabaseProvider).setMeta(metaKey, layout.id);
  }
}

final homeLayoutProvider = NotifierProvider<HomeLayoutNotifier, HomeLayout>(HomeLayoutNotifier.new);

/// Global haptic vibration toggle (persisted, defaults to true).
class HapticsEnabledNotifier extends Notifier<bool> {
  @override
  bool build() {
    Future.microtask(_load);
    return true;
  }

  Future<void> _load() async {
    final saved = await ref.read(appDatabaseProvider).getMeta('haptics_enabled');
    final value = saved != 'false';
    LloydHaptics.enabled = value;
    state = value;
  }

  Future<void> setEnabled(bool enabled) async {
    LloydHaptics.enabled = enabled;
    state = enabled;
    await ref.read(appDatabaseProvider).setMeta('haptics_enabled', enabled ? 'true' : 'false');
    if (enabled) LloydHaptics.confirm();
  }
}

final hapticsEnabledProvider = NotifierProvider<HapticsEnabledNotifier, bool>(HapticsEnabledNotifier.new);

/// User-configurable attendance goal (0%–100%, default 75%), persisted in Drift `sync_meta`.
class TargetGoalNotifier extends Notifier<int> {
  static const int defaultGoal = 75;
  static const int minGoal = 0;
  static const int maxGoal = 100;
  static const String metaKey = 'target_attendance_goal';

  @override
  int build() {
    Future.microtask(_load);
    return defaultGoal;
  }

  Future<void> _load() async {
    final saved = int.tryParse((await ref.read(appDatabaseProvider).getMeta(metaKey)) ?? '');
    if (saved != null && saved >= minGoal && saved <= maxGoal) {
      state = saved;
    }
  }

  Future<void> setGoal(int goal) async {
    final clamped = goal.clamp(minGoal, maxGoal);
    state = clamped;
    await ref.read(appDatabaseProvider).setMeta(metaKey, clamped.toString());
  }
}

final targetGoalProvider = NotifierProvider<TargetGoalNotifier, int>(TargetGoalNotifier.new);

class AppBootstrapState {
  const AppBootstrapState({
    required this.sessionStatus,
    this.accessDecision = const AccessAuthorized(),
    this.deviceId = '',
    this.studentName = '',
    this.admissionNo = '',
    this.showOnboarding = false,
    this.introSeen = true,
  });

  final AppSessionStatus sessionStatus;
  final AccessDecision accessDecision;
  final String deviceId;
  final String studentName;
  final String admissionNo;
  final bool showOnboarding;
  final bool introSeen;

  AppBootstrapState copyWith({
    AppSessionStatus? sessionStatus,
    AccessDecision? accessDecision,
    String? deviceId,
    String? studentName,
    String? admissionNo,
    bool? showOnboarding,
    bool? introSeen,
  }) {
    return AppBootstrapState(
      sessionStatus: sessionStatus ?? this.sessionStatus,
      accessDecision: accessDecision ?? this.accessDecision,
      deviceId: deviceId ?? this.deviceId,
      studentName: studentName ?? this.studentName,
      admissionNo: admissionNo ?? this.admissionNo,
      showOnboarding: showOnboarding ?? this.showOnboarding,
      introSeen: introSeen ?? this.introSeen,
    );
  }
}

class AppSessionNotifier extends Notifier<AppBootstrapState> {
  @override
  AppBootstrapState build() {
    Future.microtask(initialize);
    return const AppBootstrapState(sessionStatus: AppSessionStatus.loading);
  }

  Future<void> initialize() async {
    final auth = ref.read(authRepositoryProvider);
    final db = ref.read(appDatabaseProvider);
    final vault = ref.read(secureVaultProvider);

    // Fast-path local boot: never block first frame on fleet HTTP timeouts (up to 6–10s).
    var hasSession = await auth.hasSession();
    final alreadyMigrated = (await db.getMeta('legacy_v1_migrated')) == 'true';
    if (!hasSession && !alreadyMigrated) {
      // Only block for migration on Android first-ever v1 -> v2 launch with no local session.
      await ref.read(legacyMigrationServiceProvider).runIfNeeded();
      hasSession = await auth.hasSession();
    } else if (!alreadyMigrated) {
      unawaited(ref.read(legacyMigrationServiceProvider).runIfNeeded());
    }

    final results = await Future.wait([
      auth.getDeviceId(),
      vault.getVerifiedStudentId(),
      auth.getUsername(),
      db.getMeta('onboarding_completed'),
      db.getMeta('intro_screens_seen'),
      ref.read(attendanceRepositoryProvider).loadCachedProfile(),
      auth.isAppLockEnabled(),
      auth.canUseBiometrics(),
    ]);

    final deviceId = results[0] as String;
    final studentId = results[1] as int;
    final username = results[2] as String;
    final onboardingDone = (results[3] as String?) == 'true';
    final introSeen = (results[4] as String?) == 'true';
    final cachedProfile = results[5] as UserProfileInfo;
    final lockEnabled = results[6] as bool;
    final canBio = results[7] as bool;

    final shouldLock = hasSession && lockEnabled && canBio;
    state = AppBootstrapState(
      sessionStatus: !hasSession
          ? AppSessionStatus.unauthenticated
          : (shouldLock ? AppSessionStatus.locked : AppSessionStatus.authenticated),
      accessDecision: const AccessAuthorized(),
      deviceId: deviceId,
      studentName: cachedProfile.name,
      admissionNo: cachedProfile.admissionNo.isNotEmpty ? cachedProfile.admissionNo : username,
      showOnboarding: hasSession && !onboardingDone && !shouldLock,
      introSeen: introSeen,
    );

    // Run notifications, background sync registration, and fleet/ban checks asynchronously post-frame.
    unawaited(_runPostBootChecks(
      deviceId: deviceId,
      studentId: studentId,
      scheduleSync: hasSession && !shouldLock,
    ));
  }

  Future<void> _runPostBootChecks({
    required String deviceId,
    required int studentId,
    required bool scheduleSync,
  }) async {
    try {
      await ref.read(notificationServiceProvider).initialize();
    } on Exception {
      // Non-fatal.
    }
    if (scheduleSync) {
      try {
        await ref.read(backgroundSyncServiceProvider).initializeAndSchedule();
      } on Exception {
        // Non-fatal.
      }
    }

    final fleet = ref.read(fleetApiServiceProvider);
    final db = ref.read(appDatabaseProvider);
    String appVersion = '2.0.0';
    int versionCode = 1;
    try {
      final pkg = await PackageInfo.fromPlatform();
      if (pkg.version.trim().isNotEmpty) appVersion = pkg.version.trim();
      versionCode = int.tryParse(pkg.buildNumber.trim()) ?? 1;
    } on Exception {
      // Keep conservative fallback if platform info is unavailable (e.g. widget tests).
    }

    final checks = await Future.wait([
      fleet.fetchFleetConfig(appVersion: appVersion),
      fleet.checkAccessStatus(deviceId: deviceId, studentId: studentId, appVersion: appVersion),
    ]);
    final config = checks[0] as FleetConfig?;
    final accessStatus = checks[1] as ({bool isBanned, String? reason})?;
    final decision = accessStatus?.isBanned == true
        ? AccessRevoked(
            accessStatus!.reason?.isNotEmpty == true
                ? accessStatus.reason!
                : 'Access has been restricted for this device or account.',
          )
        : FleetApiService.evaluateAccess(
            config: config,
            deviceId: deviceId,
            studentId: studentId,
            currentVersionCode: versionCode,
          );
    if (decision is! AccessAuthorized || decision.broadcastNotice != state.accessDecision.letNotice) {
      state = state.copyWith(accessDecision: decision);
    }

    if (config?.telemetryEnabled != false && deviceId.isNotEmpty) {
      unawaited(_sendThrottledTelemetry(
        db: db,
        fleet: fleet,
        deviceId: deviceId,
        studentId: studentId,
        appVersion: appVersion,
        versionCode: versionCode,
      ));
    }
  }

  Future<void> _sendThrottledTelemetry({
    required AppDatabase db,
    required FleetApiService fleet,
    required String deviceId,
    required int studentId,
    required String appVersion,
    required int versionCode,
  }) async {
    try {
      final lastRaw = await db.getMeta('last_telemetry_sent_ms');
      final lastMs = int.tryParse(lastRaw ?? '') ?? 0;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if (nowMs - lastMs < 15 * 60 * 1000) return;

      final profile = await ref.read(attendanceRepositoryProvider).loadCachedProfile();
      final notifPref = (await db.getMeta('notification_enabled')) != 'false';
      final appLock = await ref.read(authRepositoryProvider).isAppLockEnabled();
      final layout = ref.read(homeLayoutProvider).id;
      final themeMode = ref.read(themeModeProvider).name;
      final paletteId = ref.read(appPaletteProvider).id;
      final goal = ref.read(targetGoalProvider);

      String osVersion = Platform.operatingSystem;
      String deviceModel = 'Unknown';
      int? sdkInt;
      String? abi;
      if (Platform.isAndroid) {
        final android = await DeviceInfoPlugin().androidInfo;
        osVersion = 'Android ${android.version.release}';
        deviceModel = '${android.manufacturer} ${android.model}'.trim();
        sdkInt = android.version.sdkInt;
        abi = android.supportedAbis.isNotEmpty ? android.supportedAbis.first : null;
      }

      await fleet.sendTelemetry(
        deviceId: deviceId,
        studentId: studentId,
        studentName: profile.name.isNotEmpty ? profile.name : state.studentName,
        appVersion: appVersion,
        versionCode: versionCode,
        osVersion: osVersion,
        deviceModel: deviceModel,
        section: profile.section,
        semester: profile.semester,
        attendanceGoal: goal,
        homeLayout: layout,
        themeMode: themeMode,
        paletteId: paletteId,
        appLockEnabled: appLock,
        notificationsEnabled: notifPref,
        sdkInt: sdkInt,
        abi: abi,
        lastSyncOk: true,
      );
      await db.setMeta('last_telemetry_sent_ms', nowMs.toString());
    } on Exception {
      // Best-effort operational telemetry never disrupts user session.
    }
  }

  Future<void> onSignedIn(UserProfileInfo profile) async {
    await ref.read(attendanceRepositoryProvider).saveProfile(profile);
    final db = ref.read(appDatabaseProvider);
    final onboardingDone = (await db.getMeta('onboarding_completed')) == 'true';
    state = state.copyWith(
      sessionStatus: AppSessionStatus.authenticated,
      studentName: profile.name,
      admissionNo: profile.admissionNo,
      showOnboarding: !onboardingDone,
    );
  }

  Future<void> completeIntroScreens({required bool enableNotifications}) async {
    final db = ref.read(appDatabaseProvider);
    await db.setMeta('intro_screens_seen', 'true');
    if (enableNotifications) {
      await db.setMeta('onboarding_completed', 'true');
      final granted = await ref.read(notificationServiceProvider).requestPermission();
      await db.setMeta('notification_enabled', granted ? 'true' : 'false');
    }
    state = state.copyWith(
      introSeen: true,
      showOnboarding: false,
    );
  }

  Future<void> completeOnboarding({required bool enableNotifications}) async {
    final db = ref.read(appDatabaseProvider);
    await db.setMeta('onboarding_completed', 'true');
    if (enableNotifications) {
      final granted = await ref.read(notificationServiceProvider).requestPermission();
      await db.setMeta('notification_enabled', granted ? 'true' : 'false');
    }
    state = state.copyWith(showOnboarding: false);
  }

  void unlock() {
    state = state.copyWith(sessionStatus: AppSessionStatus.authenticated);
    Future.microtask(() => ref.read(backgroundSyncServiceProvider).initializeAndSchedule());
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    state = state.copyWith(
      sessionStatus: AppSessionStatus.unauthenticated,
      studentName: '',
      showOnboarding: false,
    );
  }

  Future<void> retryAccessCheck() async {
    final vault = ref.read(secureVaultProvider);
    final studentId = await vault.getVerifiedStudentId();
    final deviceId = await ref.read(authRepositoryProvider).getDeviceId();
    await _runPostBootChecks(deviceId: deviceId, studentId: studentId, scheduleSync: false);
  }
}

extension on AccessDecision {
  String? get letNotice => this is AccessAuthorized ? (this as AccessAuthorized).broadcastNotice : null;
}

final appSessionProvider = NotifierProvider<AppSessionNotifier, AppBootstrapState>(AppSessionNotifier.new);
