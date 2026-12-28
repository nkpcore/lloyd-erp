import 'package:drift/drift.dart';

class AttendanceLogsTable extends Table {
  @override
  String get tableName => 'attendance_logs';

  IntColumn get id => integer()();
  IntColumn get subjectId => integer().nullable()();
  TextColumn get subjectName => text()();
  TextColumn get facultyName => text()();
  TextColumn get lectureNo => text().nullable()();
  TextColumn get status => text()();
  TextColumn get attendanceDate => text()();
  TextColumn get createdAt => text().nullable()();
  TextColumn get rollNo => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class MonthlyStatsTable extends Table {
  @override
  String get tableName => 'monthly_stats';

  IntColumn get year => integer()();
  IntColumn get monthNumber => integer()();
  TextColumn get monthLabel => text()();
  IntColumn get present => integer()();
  IntColumn get total => integer()();
  RealColumn get percentage => real()();

  @override
  Set<Column<Object>> get primaryKey => {year, monthNumber};
}

class WeeklyPeriodsTable extends Table {
  @override
  String get tableName => 'weekly_periods';

  IntColumn get routineId => integer()();
  TextColumn get periodDate => text()();
  TextColumn get dayName => text()();
  IntColumn get subjectId => integer().nullable()();
  TextColumn get subjectName => text()();
  TextColumn get startTime => text()();
  TextColumn get endTime => text()();
  TextColumn get roomNo => text()();
  TextColumn get status => text()();
  TextColumn get teacherName => text()();

  @override
  Set<Column<Object>> get primaryKey => {routineId, periodDate, startTime};
}

class SeenAttendanceIdsTable extends Table {
  @override
  String get tableName => 'seen_attendance_ids';

  TextColumn get keyId => text()();
  IntColumn get recordedAtMs => integer()();
  BoolColumn get isDelivered => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {keyId};
}

class NotificationEventsTable extends Table {
  @override
  String get tableName => 'notification_events';

  IntColumn get rowId => integer().autoIncrement()();
  IntColumn get attendanceId => integer()();
  TextColumn get subjectName => text()();
  TextColumn get status => text()();
  IntColumn get timestampMs => integer()();
  BoolColumn get delivered => boolean()();
  TextColumn get attendanceDate => text()();
}

class AppMetadataTable extends Table {
  @override
  String get tableName => 'app_metadata';

  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
