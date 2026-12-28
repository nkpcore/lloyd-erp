import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../domain/models/attendance_models.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    AttendanceLogsTable,
    MonthlyStatsTable,
    WeeklyPeriodsTable,
    SeenAttendanceIdsTable,
    NotificationEventsTable,
    AppMetadataTable,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  static const int maxTrackedIds = 10000;
  static const int maxNotificationEvents = 50;

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_logs_date ON attendance_logs(attendance_date)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_logs_subject ON attendance_logs(subject_id, subject_name)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_seen_recorded ON seen_attendance_ids(recorded_at_ms)',
          );
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await customStatement('PRAGMA journal_mode = WAL');
          await customStatement('PRAGMA busy_timeout = 5000');
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'lloyd_attendance_v2',
      native: const DriftNativeOptions(shareAcrossIsolates: true),
    );
  }

  Future<void> replaceAttendanceLogs(List<AttendanceRecord> records) async {
    await transaction(() async {
      await delete(attendanceLogsTable).go();
      await batch((b) {
        b.insertAllOnConflictUpdate(
          attendanceLogsTable,
          records.map(
            (r) => AttendanceLogsTableCompanion.insert(
              id: Value(r.id),
              subjectId: Value(r.subjectId),
              subjectName: r.subjectName,
              facultyName: r.facultyName,
              lectureNo: Value(r.lectureNo),
              status: r.status,
              attendanceDate: r.attendanceDate.length >= 10
                  ? r.attendanceDate.substring(0, 10)
                  : r.attendanceDate,
              createdAt: Value(r.createdAt),
              rollNo: Value(r.rollNo),
            ),
          ),
        );
      });
    });
  }

  Future<List<AttendanceRecord>> getAllLogs() async {
    final rows = await (select(attendanceLogsTable)
          ..orderBy([
            (t) => OrderingTerm.desc(t.attendanceDate),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .get();
    return rows.map(_rowToRecord).toList();
  }

  Stream<List<AttendanceRecord>> watchAllLogs() {
    return (select(attendanceLogsTable)
          ..orderBy([
            (t) => OrderingTerm.desc(t.attendanceDate),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .watch()
        .map((rows) => rows.map(_rowToRecord).toList());
  }

  Stream<Map<String, DayCalendarSummary>> watchMonthDaySummaries(String yearMonthPrefix) {
    final pattern = '$yearMonthPrefix%';
    return customSelect(
      '''
      SELECT
        attendance_date AS date_key,
        SUM(CASE WHEN LOWER(TRIM(status)) = 'present' THEN 1 ELSE 0 END) AS present_count,
        SUM(CASE WHEN LOWER(TRIM(status)) = 'absent' THEN 1 ELSE 0 END) AS absent_count,
        COUNT(*) AS total_count
      FROM attendance_logs
      WHERE attendance_date LIKE ?
      GROUP BY attendance_date
      ''',
      variables: [Variable.withString(pattern)],
      readsFrom: {attendanceLogsTable},
    ).watch().map((rows) {
      return {
        for (final row in rows)
          row.read<String>('date_key'): DayCalendarSummary(
            dateKey: row.read<String>('date_key'),
            presentCount: row.read<int>('present_count'),
            absentCount: row.read<int>('absent_count'),
            totalCount: row.read<int>('total_count'),
          ),
      };
    });
  }

  Stream<List<AttendanceRecord>> watchLogsForDate(String dateKey) {
    return (select(attendanceLogsTable)
          ..where((t) => t.attendanceDate.equals(dateKey))
          ..orderBy([(t) => OrderingTerm.desc(t.id)]))
        .watch()
        .map((rows) => rows.map(_rowToRecord).toList());
  }

  Stream<List<AttendanceRecord>> watchSearchLogs({
    required String query,
    String statusFilter = 'all',
  }) {
    final normalized = query.trim().toLowerCase();
    return watchAllLogs().map((records) {
      return records.where((r) {
        if (statusFilter == 'present' && !r.isPresent) return false;
        if (statusFilter == 'absent' && !r.isAbsent) return false;
        if (normalized.isEmpty) return true;
        return r.subjectName.toLowerCase().contains(normalized) ||
            r.attendanceDate.toLowerCase().contains(normalized);
      }).toList();
    });
  }

  Stream<List<AttendanceRecord>> watchLogsForSubject(int subjectCode, String subjectName) {
    final lowerName = subjectName.trim().toLowerCase();
    return watchAllLogs().map((records) {
      return records
          .where(
            (r) =>
                (subjectCode > 0 && r.subjectId == subjectCode) ||
                r.subjectName.trim().toLowerCase() == lowerName,
          )
          .toList();
    });
  }

  Future<void> replaceMonthlyStats(List<MonthlySummary> stats) async {
    await transaction(() async {
      await delete(monthlyStatsTable).go();
      await batch((b) {
        b.insertAllOnConflictUpdate(
          monthlyStatsTable,
          stats.map(
            (m) => MonthlyStatsTableCompanion.insert(
              year: m.year,
              monthNumber: m.monthNumber,
              monthLabel: m.monthLabel,
              present: m.present,
              total: m.total,
              percentage: m.percentage,
            ),
          ),
        );
      });
    });
  }

  Future<List<MonthlySummary>> getMonthlyStats() async {
    final rows = await (select(monthlyStatsTable)
          ..orderBy([
            (t) => OrderingTerm.asc(t.year),
            (t) => OrderingTerm.asc(t.monthNumber),
          ]))
        .get();
    return rows
        .map(
          (r) => MonthlySummary(
            year: r.year,
            monthNumber: r.monthNumber,
            monthLabel: r.monthLabel,
            present: r.present,
            total: r.total,
            percentage: r.percentage,
          ),
        )
        .toList();
  }

  Future<void> replaceWeeklyPeriods(List<WeeklyPeriod> periods) async {
    await transaction(() async {
      await delete(weeklyPeriodsTable).go();
      await batch((b) {
        b.insertAllOnConflictUpdate(
          weeklyPeriodsTable,
          periods.map(
            (p) => WeeklyPeriodsTableCompanion.insert(
              routineId: p.routineId,
              periodDate: p.date,
              dayName: p.day,
              subjectId: Value(p.subjectId),
              subjectName: p.subjectName,
              startTime: p.startTime,
              endTime: p.endTime,
              roomNo: p.roomNo,
              status: p.status,
              teacherName: p.teacherName,
            ),
          ),
        );
      });
    });
  }

  Future<List<WeeklyPeriod>> getWeeklyPeriods() async {
    final rows = await select(weeklyPeriodsTable).get();
    return rows
        .map(
          (r) => WeeklyPeriod(
            routineId: r.routineId,
            subjectId: r.subjectId,
            subjectName: r.subjectName,
            startTime: r.startTime,
            endTime: r.endTime,
            roomNo: r.roomNo,
            status: r.status,
            teacherName: r.teacherName,
            date: r.periodDate,
            day: r.dayName,
          ),
        )
        .toList();
  }

  Future<Set<String>> getSeenIds() async {
    final rows = await select(seenAttendanceIdsTable).get();
    return rows.map((r) => r.keyId).toSet();
  }

  /// Deterministic FIFO eviction ordered by recorded_at_ms (fixes HashSet random eviction).
  Future<void> recordSeenIds(Iterable<String> keys, {bool delivered = false, int? nowMs}) async {
    final ts = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    await transaction(() async {
      await batch((b) {
        b.insertAll(
          seenAttendanceIdsTable,
          keys
              .where((k) => k.trim().isNotEmpty)
              .map(
                (k) => SeenAttendanceIdsTableCompanion.insert(
                  keyId: k.trim(),
                  recordedAtMs: ts,
                  isDelivered: Value(delivered),
                ),
              ),
          mode: InsertMode.insertOrReplace,
        );
      });
      await customStatement(
        '''
        DELETE FROM seen_attendance_ids
        WHERE key_id IN (
          SELECT key_id FROM seen_attendance_ids
          ORDER BY recorded_at_ms DESC
          LIMIT -1 OFFSET ?
        )
        ''',
        [maxTrackedIds],
      );
    });
  }

  Future<void> appendNotificationEvent({
    required int attendanceId,
    required String subjectName,
    required String status,
    required int timestampMs,
    required bool delivered,
    required String attendanceDate,
  }) async {
    await transaction(() async {
      await into(notificationEventsTable).insert(
        NotificationEventsTableCompanion.insert(
          attendanceId: attendanceId,
          subjectName: subjectName,
          status: status,
          timestampMs: timestampMs,
          delivered: delivered,
          attendanceDate: attendanceDate,
        ),
      );
      await customStatement(
        '''
        DELETE FROM notification_events
        WHERE row_id NOT IN (
          SELECT row_id FROM notification_events
          ORDER BY row_id DESC
          LIMIT ?
        )
        ''',
        [maxNotificationEvents],
      );
    });
  }

  Future<List<NotificationEventsTableData>> getRecentNotificationEvents() {
    return (select(notificationEventsTable)
          ..orderBy([(t) => OrderingTerm.desc(t.rowId)])
          ..limit(maxNotificationEvents))
        .get();
  }

  Future<String?> getMeta(String key) async {
    final row = await (select(appMetadataTable)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> setMeta(String key, String value) {
    return into(appMetadataTable).insertOnConflictUpdate(
      AppMetadataTableCompanion.insert(key: key, value: value),
    );
  }

  Future<void> clearUserData({bool keepNotificationPrefs = true}) async {
    await transaction(() async {
      await delete(attendanceLogsTable).go();
      await delete(monthlyStatsTable).go();
      await delete(weeklyPeriodsTable).go();
      await delete(seenAttendanceIdsTable).go();
      await delete(notificationEventsTable).go();
      if (!keepNotificationPrefs) {
        await delete(appMetadataTable).go();
      } else {
        await (delete(appMetadataTable)
              ..where(
                (t) => t.key.isNotIn([
                  'notification_enabled',
                  'onboarding_completed',
                  'last_dismissed_update_version',
                  'fleet_config_json',
                  'theme_mode',
                ]),
              ))
            .go();
      }
    });
  }

  AttendanceRecord _rowToRecord(AttendanceLogsTableData r) {
    return AttendanceRecord(
      id: r.id,
      subjectId: r.subjectId,
      subjectName: r.subjectName,
      facultyName: r.facultyName,
      lectureNo: r.lectureNo,
      status: r.status,
      attendanceDate: r.attendanceDate,
      createdAt: r.createdAt,
      rollNo: r.rollNo,
    );
  }
}
