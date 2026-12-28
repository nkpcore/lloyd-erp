import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:workmanager/workmanager.dart';

import '../database/app_database.dart';
import '../repositories/attendance_repository.dart';
import 'auth_lock_service.dart';
import 'erp_api_service.dart';
import 'fleet_api_service.dart';
import 'notification_service.dart';
import 'secure_vault_service.dart';
import 'widget_sync_service.dart';

@pragma('vm:entry-point')
void backgroundSyncCallbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    if (taskName != BackgroundSyncService.workName) return true;

    final db = AppDatabase();
    final vault = SecureVaultService();
    final authLock = AuthLockService();
    final erp = ErpApiService(vault: vault, authLock: authLock);
    final fleet = FleetApiService();
    final notifications = NotificationService();
    final widgetSync = WidgetSyncService();

    try {
      if (!await vault.hasValidSession()) {
        return true;
      }

      final deviceId = await vault.getOrCreateDeviceId();
      final studentId = await vault.getVerifiedStudentId();
      String appVersion = '2.0.0';
      int versionCode = 1;
      try {
        final pkg = await PackageInfo.fromPlatform();
        if (pkg.version.trim().isNotEmpty) appVersion = pkg.version.trim();
        versionCode = int.tryParse(pkg.buildNumber.trim()) ?? 1;
      } on Exception {
        // Headless fallback keeps conservative version metadata without failing sync.
      }
      final results = await Future.wait([
        fleet.fetchFleetConfig(appVersion: appVersion),
        fleet.checkAccessStatus(deviceId: deviceId, studentId: studentId, appVersion: appVersion),
      ]);
      final config = results[0] as FleetConfig?;
      final accessStatus = results[1] as ({bool isBanned, String? reason})?;
      final decision = accessStatus?.isBanned == true
          ? AccessRevoked(accessStatus!.reason ?? 'Access restricted.')
          : FleetApiService.evaluateAccess(
              config: config,
              deviceId: deviceId,
              studentId: studentId,
              currentVersionCode: versionCode,
            );
      if (decision is AccessRevoked) {
        await Workmanager().cancelByUniqueName(BackgroundSyncService.workName);
        return true;
      }

      final repo = AttendanceRepository(
        db: db,
        api: erp,
        vault: vault,
        notifications: notifications,
        widgetSync: widgetSync,
      );
      await repo.syncAll(triggerNotifications: config?.notificationsEnabled != false);
      return true;
    } on ErpException catch (e) {
      if (e.kind == ErpErrorKind.authExpired) {
        // Stop retrying dead credentials; next interactive login will reschedule sync.
        await Workmanager().cancelByUniqueName(BackgroundSyncService.workName);
        return true;
      }
      return false;
    } on Exception {
      return false;
    } finally {
      notifications.dispose();
      await db.close();
    }
  });
}

class BackgroundSyncService {
  static const String workName = 'lloyd_attendance_periodic_sync';

  Future<void> initializeAndSchedule({int intervalMinutes = 60}) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    final clamped = intervalMinutes.clamp(15, 1440);
    await Workmanager().initialize(backgroundSyncCallbackDispatcher);
    await Workmanager().registerPeriodicTask(
      workName,
      workName,
      frequency: Duration(minutes: clamped),
      flexInterval: Duration(minutes: (clamped ~/ 4).clamp(5, 30)),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      constraints: Constraints(networkType: NetworkType.connected),
    );
  }

  /// Cancels ONLY our named sync task (never cancelAll()).
  Future<void> cancelSync() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    await Workmanager().cancelByUniqueName(workName);
  }
}
