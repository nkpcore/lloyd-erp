import 'dart:async';
import 'dart:convert';

import '../../domain/models/attendance_models.dart';
import '../../domain/use_cases/attendance_calculator.dart';
import '../../domain/use_cases/attendance_change_detector.dart';
import '../../domain/use_cases/attendance_reconciler.dart';
import '../database/app_database.dart';
import '../services/erp_api_service.dart';
import '../services/notification_service.dart';
import '../services/secure_vault_service.dart';
import '../services/widget_sync_service.dart';

class AttendanceSyncResult {
  const AttendanceSyncResult({
    required this.overall,
    required this.reconciliation,
    required this.newAlertsSent,
    this.fromCache = false,
  });

  final OverallAttendance overall;
  final ReconciliationReport reconciliation;
  final int newAlertsSent;
  final bool fromCache;
}

class AttendanceRepository {
  AttendanceRepository({
    required this._db,
    required this._api,
    required this._vault,
    required this._notifications,
    required this._widgetSync,
  });

  final AppDatabase _db;
  final ErpApiService _api;
  final SecureVaultService _vault;
  final NotificationService _notifications;
  final WidgetSyncService _widgetSync;

  Future<OverallAttendance> loadCachedOverall() async {
    final results = await Future.wait<Object?>([
      _db.getMonthlyStats(),
      _db.getAllLogs(),
      _db.getMeta('user_profile_json'),
      _vault.getVerifiedStudentId(),
      _db.getMeta('selected_section'),
      _db.getMeta('last_sync_ms'),
      _db.getMeta('history_complete'),
      _db.getMeta('history_total_server'),
    ]);
    final months = results[0]! as List<MonthlySummary>;
    final logs = results[1]! as List<AttendanceRecord>;
    final profile = _decodeProfile(results[2] as String?);
    final studentId = results[3]! as int;
    final section = (results[4] as String?) ?? profile.section;
    final lastUpdated = int.tryParse((results[5] as String?) ?? '') ?? 0;
    final complete = (results[6] as String?) != 'false';
    final totalServer = int.tryParse((results[7] as String?) ?? '');

    return _buildOverall(
      months: months,
      logs: logs,
      studentName: profile.name,
      rollNo: profile.rollNo,
      studentId: studentId > 0 ? studentId : profile.studentId,
      section: section,
      lastUpdatedMillis: lastUpdated,
      isHistoryComplete: complete,
      totalItemsFromServer: totalServer,
    );
  }

  Future<ReconciliationReport> computeCachedReconciliation() async {
    final results = await Future.wait<Object?>([
      _db.getMonthlyStats(),
      _db.getAllLogs(),
    ]);
    final months = results[0]! as List<MonthlySummary>;
    final logs = results[1]! as List<AttendanceRecord>;
    final monthlyPresent = months.fold<int>(0, (sum, m) => sum + m.present);
    final monthlyTotal = months.fold<int>(0, (sum, m) => sum + m.total);
    return AttendanceReconciler.reconcile(
      monthlyPresent: monthlyPresent,
      monthlyTotal: monthlyTotal,
      logs: logs,
    );
  }

  Stream<Map<String, DayCalendarSummary>> watchMonthSummaries(String yearMonthPrefix) =>
      _db.watchMonthDaySummaries(yearMonthPrefix);

  Stream<List<AttendanceRecord>> watchLogsForDate(String dateKey) =>
      _db.watchLogsForDate(dateKey);

  Stream<List<AttendanceRecord>> watchSearchLogs({
    required String query,
    String statusFilter = 'all',
  }) =>
      _db.watchSearchLogs(query: query, statusFilter: statusFilter);

  Stream<List<AttendanceRecord>> watchLogsForSubject(int subjectCode, String subjectName) =>
      _db.watchLogsForSubject(subjectCode, subjectName);

  Stream<List<AttendanceRecord>> watchAllLogs() => _db.watchAllLogs();

  Future<List<WeeklyPeriod>> getCachedWeeklyPeriods() => _db.getWeeklyPeriods();

  Future<UserProfileInfo> loadCachedProfile() async {
    final raw = await _db.getMeta('user_profile_json');
    return _decodeProfile(raw);
  }

  Future<AttendanceSyncResult> syncAll({
    bool triggerNotifications = true,
    bool deferSecondaryWork = false,
    void Function(OverallAttendance overall, ReconciliationReport? reconciliation)? onProgress,
  }) async {
    final prep = await Future.wait<Object?>([
      _db.getMeta('monthly_etag'),
      _db.getMeta('monthly_last_modified'),
      _vault.getVerifiedStudentId(),
      loadCachedProfile(),
      _db.getMeta('selected_section'),
    ]);
    final etag = prep[0] as String?;
    final lastModified = prep[1] as String?;
    var studentId = prep[2]! as int;
    var profile = prep[3]! as UserProfileInfo;
    var section = (prep[4] as String?) ?? profile.section;

    // Launch all independent ERP requests concurrently instead of sequentially.
    final monthlyFuture = _api.fetchMonthlyAttendance(etag: etag, lastModified: lastModified);
    final weeklyFuture = _api.fetchWeeklyAttendance().catchError((_) => <WeeklyPeriod>[]);
    final profileFuture = _api
        .fetchProfile()
        .then<UserProfileInfo?>((p) => p)
        .catchError((_) => null);
    Future<AttendanceLogsFetchResult>? logsFuture =
        studentId > 0 ? _api.fetchStudentAttendanceLogs(studentId: studentId) : null;

    final monthlyResult = await monthlyFuture;
    if (monthlyResult.etag != null) unawaited(_db.setMeta('monthly_etag', monthlyResult.etag!));
    if (monthlyResult.lastModified != null) {
      unawaited(_db.setMeta('monthly_last_modified', monthlyResult.lastModified!));
    }

    final months = monthlyResult.notModified ? await _db.getMonthlyStats() : monthlyResult.months;
    if (!monthlyResult.notModified) {
      await _db.replaceMonthlyStats(months);
    }

    if (studentId <= 0 && (monthlyResult.studentId ?? 0) > 0) {
      studentId = monthlyResult.studentId!;
      await _vault.setVerifiedStudentId(studentId);
    }
    if ((monthlyResult.photoUrl ?? '').isNotEmpty && profile.photoUrl.isEmpty) {
      profile = profile.mergeFallback(UserProfileInfo(photoUrl: monthlyResult.photoUrl!));
    }

    // Progressive paint: surface real monthly totals before slower log pages finish.
    if (onProgress != null && months.isNotEmpty) {
      final cachedLogs = await _db.getAllLogs();
      final partialOverall = _buildOverall(
        months: months,
        logs: cachedLogs,
        studentName: profile.name.isNotEmpty ? profile.name : (monthlyResult.studentName ?? ''),
        rollNo: profile.rollNo,
        studentId: studentId,
        section: section,
        lastUpdatedMillis: DateTime.now().millisecondsSinceEpoch,
        isHistoryComplete: true,
        totalItemsFromServer: null,
      );
      onProgress(partialOverall, null);
    }

    // If studentId was only discovered via monthly/profile response, fetch logs now.
    if (logsFuture == null) {
      if (studentId <= 0) {
        final fetchedProfile = await profileFuture;
        if (fetchedProfile != null) {
          profile = fetchedProfile.mergeFallback(profile);
          if (profile.section.isNotEmpty) section = profile.section;
          if (profile.studentId > 0) {
            studentId = profile.studentId;
            await _vault.setVerifiedStudentId(studentId);
          }
          await _db.setMeta('user_profile_json', _encodeProfile(profile));
        }
      }
      logsFuture = _api.fetchStudentAttendanceLogs(studentId: studentId);
    }

    final logsResult = await logsFuture;
    await Future.wait([
      _db.replaceAttendanceLogs(logsResult.records),
      _db.setMeta('history_complete', logsResult.isHistoryComplete ? 'true' : 'false'),
      if (logsResult.totalItemsFromServer != null)
        _db.setMeta('history_total_server', logsResult.totalItemsFromServer.toString()),
    ]);

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await _db.setMeta('last_sync_ms', nowMs.toString());

    final overall = _buildOverall(
      months: months,
      logs: logsResult.records,
      studentName: profile.name.isNotEmpty ? profile.name : (monthlyResult.studentName ?? ''),
      rollNo: profile.rollNo,
      studentId: studentId,
      section: section,
      lastUpdatedMillis: nowMs,
      isHistoryComplete: logsResult.isHistoryComplete,
      totalItemsFromServer: logsResult.totalItemsFromServer,
    );

    final monthlyPresent = months.fold<int>(0, (sum, m) => sum + m.present);
    final monthlyTotal = months.fold<int>(0, (sum, m) => sum + m.total);
    final reconciliation = AttendanceReconciler.reconcile(
      monthlyPresent: monthlyPresent,
      monthlyTotal: monthlyTotal,
      logs: logsResult.records,
    );

    Future<int> finishSecondary() async {
      final weekly = await weeklyFuture;
      if (weekly.isNotEmpty) {
        await _db.replaceWeeklyPeriods(weekly);
      }

      final fetchedProfile = await profileFuture;
      if (fetchedProfile != null) {
        profile = fetchedProfile.mergeFallback(profile);
        await _db.setMeta('user_profile_json', _encodeProfile(profile));
        if (profile.section.isNotEmpty) {
          section = profile.section;
          await _db.setMeta('selected_section', profile.section);
        }
        if (studentId <= 0 && profile.studentId > 0) {
          studentId = profile.studentId;
          await _vault.setVerifiedStudentId(studentId);
        }
        if (onProgress != null &&
            (profile.name != overall.studentName || section != overall.section)) {
          onProgress(
            _buildOverall(
              months: months,
              logs: logsResult.records,
              studentName: profile.name.isNotEmpty ? profile.name : overall.studentName,
              rollNo: profile.rollNo,
              studentId: studentId,
              section: section,
              lastUpdatedMillis: nowMs,
              isHistoryComplete: logsResult.isHistoryComplete,
              totalItemsFromServer: logsResult.totalItemsFromServer,
            ),
            reconciliation,
          );
        }
      } else if (profile.photoUrl.isNotEmpty || profile.name.isNotEmpty) {
        await _db.setMeta('user_profile_json', _encodeProfile(profile));
      }

      var alertsSent = 0;
      final notifEnabled = (await _db.getMeta('notification_enabled')) != 'false';
      if (triggerNotifications && notifEnabled) {
        alertsSent = await _processNotificationChanges(logsResult.records, nowMs);
      }
      final goal = int.tryParse((await _db.getMeta('target_attendance_goal')) ?? '') ?? 75;
      await _widgetSync.pushSnapshot(overall: overall, targetGoal: goal);
      return alertsSent;
    }

    if (deferSecondaryWork) {
      unawaited(finishSecondary().catchError((_) => 0));
      return AttendanceSyncResult(
        overall: overall,
        reconciliation: reconciliation,
        newAlertsSent: 0,
      );
    }

    final alertsSent = await finishSecondary();
    return AttendanceSyncResult(
      overall: overall,
      reconciliation: reconciliation,
      newAlertsSent: alertsSent,
    );
  }

  Future<int> _processNotificationChanges(List<AttendanceRecord> logs, int nowMs) async {
    final bootstrapDone = (await _db.getMeta('bootstrap_complete')) == 'true';
    final emptyBootstrapTs = int.tryParse((await _db.getMeta('last_empty_bootstrap_attempt')) ?? '') ?? 0;

    if (!bootstrapDone) {
      if (logs.isEmpty) {
        await _db.setMeta('last_empty_bootstrap_attempt', nowMs.toString());
        return 0;
      }
      if (emptyBootstrapTs == 0) {
        // First real non-empty sync suppresses historical burst and seeds seen IDs.
        final maxId = logs.fold<int>(0, (m, r) => r.id > m ? r.id : m);
        await _db.recordSeenIds([
          for (final r in logs) ...[r.id.toString(), r.signature],
        ], nowMs: nowMs);
        await _db.setMeta('last_seen_attendance_id', maxId.toString());
        await _db.setMeta('bootstrap_complete', 'true');
        await _db.setMeta('bootstrap_timestamp', nowMs.toString());
        return 0;
      }
      await _db.setMeta('bootstrap_complete', 'true');
      await _db.setMeta('bootstrap_timestamp', nowMs.toString());
    }

    final seenIds = await _db.getSeenIds();
    final lastSeenId = int.tryParse((await _db.getMeta('last_seen_attendance_id')) ?? '') ?? 0;
    final events = AttendanceChangeDetector.detectNewMarks(
      logs: logs,
      seenIds: seenIds,
      isFirstBootstrap: false,
      lastSeenId: lastSeenId,
      enforceDateFilter: true,
    );

    var deliveredCount = 0;
    for (final ev in events) {
      final delivered = await _notifications.showAttendanceAlert(ev);
      if (delivered) deliveredCount++;
      await _db.appendNotificationEvent(
        attendanceId: ev.attendanceId,
        subjectName: ev.subjectName,
        status: ev.isPresent ? 'Present' : 'Absent',
        timestampMs: nowMs,
        delivered: delivered,
        attendanceDate: ev.attendanceDate,
      );
      final rec = logs.firstWhere((r) => r.id == ev.attendanceId);
      await _db.recordSeenIds([rec.id.toString(), rec.signature], delivered: delivered, nowMs: nowMs);
    }

    if (deliveredCount >= 2) {
      await _notifications.showSummaryIfMultiple(deliveredCount);
    }

    final maxId = logs.fold<int>(lastSeenId, (m, r) => r.id > m ? r.id : m);
    if (maxId > lastSeenId) {
      await _db.setMeta('last_seen_attendance_id', maxId.toString());
    }
    await _db.setMeta('last_notification_check_ms', nowMs.toString());
    return deliveredCount;
  }

  OverallAttendance _buildOverall({
    required List<MonthlySummary> months,
    required List<AttendanceRecord> logs,
    required String studentName,
    required String rollNo,
    required int studentId,
    required String section,
    required int lastUpdatedMillis,
    required bool isHistoryComplete,
    int? totalItemsFromServer,
  }) {
    var totalPresent = months.fold<int>(0, (sum, m) => sum + (m.present < 0 ? 0 : m.present));
    var totalClasses = months.fold<int>(0, (sum, m) => sum + (m.total < 0 ? 0 : m.total));

    final seenIds = <int>{};
    final uniqueLogs = <AttendanceRecord>[];
    for (final r in logs) {
      if (r.id > 0 && !seenIds.add(r.id)) continue;
      uniqueLogs.add(r);
    }

    if (totalClasses == 0 && uniqueLogs.isNotEmpty) {
      for (final r in uniqueLogs) {
        if (r.isPresent) {
          totalPresent++;
          totalClasses++;
        } else if (r.isAbsent) {
          totalClasses++;
        }
      }
    }
    totalPresent = totalPresent.clamp(0, totalClasses);

    final grouped = <String, ({int code, String name, String teacher, int present, int absent})>{};
    for (final r in uniqueLogs) {
      if (!r.isPresent && !r.isAbsent) continue;
      final key = (r.subjectId != null && r.subjectId! > 0)
          ? 'id_${r.subjectId}'
          : 'name_${r.subjectName.trim().toLowerCase()}';
      final prev = grouped[key];
      grouped[key] = (
        code: r.subjectId ?? prev?.code ?? 0,
        name: r.subjectName.isNotEmpty ? r.subjectName : (prev?.name ?? ''),
        teacher: r.facultyName.isNotEmpty ? r.facultyName : (prev?.teacher ?? ''),
        present: (prev?.present ?? 0) + (r.isPresent ? 1 : 0),
        absent: (prev?.absent ?? 0) + (r.isAbsent ? 1 : 0),
      );
    }

    final subjects = grouped.values.map((g) {
      final total = g.present + g.absent;
      final pct = AttendancePercentage.of(g.present, total);
      return SubjectAttendance(
        subjectCode: g.code,
        subjectName: g.name,
        presentCount: g.present,
        totalClasses: total,
        absentCount: g.absent,
        percentage: pct,
        health: AttendanceHealth.fromPercentage(pct),
        teacherName: g.teacher,
        thresholds: AttendanceCalculator.calculateAllThresholds(g.present, total),
      );
    }).toList()
      ..sort((a, b) => a.subjectName.toLowerCase().compareTo(b.subjectName.toLowerCase()));

    final pct = AttendancePercentage.of(totalPresent, totalClasses);
    return OverallAttendance(
      studentName: studentName,
      rollNumber: rollNo,
      studentId: studentId,
      section: section,
      totalPresent: totalPresent,
      totalClasses: totalClasses,
      totalAbsent: (totalClasses - totalPresent).clamp(0, totalClasses),
      percentage: pct,
      health: AttendanceHealth.fromPercentage(pct),
      subjects: subjects,
      thresholds: AttendanceCalculator.calculateAllThresholds(totalPresent, totalClasses),
      lastUpdatedMillis: lastUpdatedMillis,
      isHistoryComplete: isHistoryComplete,
      totalItemsFromServer: totalItemsFromServer,
    );
  }

  String _encodeProfile(UserProfileInfo p) => jsonEncode({
        'studentId': p.studentId,
        'name': p.name,
        'admissionNo': p.admissionNo,
        'registrationNo': p.registrationNo,
        'email': p.email,
        'course': p.course,
        'branch': p.branch,
        'semester': p.semester,
        'section': p.section,
        'rollNo': p.rollNo,
        'phone': p.phone,
        'gender': p.gender,
        'bloodGroup': p.bloodGroup,
        'dob': p.dob,
        'role': p.role,
        'classId': p.classId,
        'sectionId': p.sectionId,
        'photoUrl': p.photoUrl,
      });

  Future<void> saveProfile(UserProfileInfo profile) async {
    final existing = await loadCachedProfile();
    final merged = profile.mergeFallback(existing);
    await _db.setMeta('user_profile_json', _encodeProfile(merged));
    if (merged.section.isNotEmpty) {
      await _db.setMeta('selected_section', merged.section);
    }
  }

  UserProfileInfo _decodeProfile(String? raw) {
    if (raw == null || raw.isEmpty) return const UserProfileInfo();
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return UserProfileInfo(
        studentId: (m['studentId'] as num?)?.toInt() ?? 0,
        name: (m['name'] as String?) ?? '',
        admissionNo: (m['admissionNo'] as String?) ?? '',
        registrationNo: (m['registrationNo'] as String?) ?? '',
        email: (m['email'] as String?) ?? '',
        course: (m['course'] as String?) ?? '',
        branch: (m['branch'] as String?) ?? '',
        semester: (m['semester'] as String?) ?? '',
        section: (m['section'] as String?) ?? '',
        rollNo: (m['rollNo'] as String?) ?? '',
        phone: (m['phone'] as String?) ?? '',
        gender: (m['gender'] as String?) ?? '',
        bloodGroup: (m['bloodGroup'] as String?) ?? '',
        dob: (m['dob'] as String?) ?? '',
        role: (m['role'] as String?) ?? '',
        classId: (m['classId'] as num?)?.toInt(),
        sectionId: (m['sectionId'] as num?)?.toInt(),
        photoUrl: ErpApiService.resolveErpAssetUrl((m['photoUrl'] as String?) ?? ''),
      );
    } on FormatException {
      return const UserProfileInfo();
    }
  }
}
