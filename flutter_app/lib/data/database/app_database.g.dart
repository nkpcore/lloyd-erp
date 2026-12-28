// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $AttendanceLogsTableTable extends AttendanceLogsTable
    with TableInfo<$AttendanceLogsTableTable, AttendanceLogsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AttendanceLogsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _subjectIdMeta = const VerificationMeta(
    'subjectId',
  );
  @override
  late final GeneratedColumn<int> subjectId = GeneratedColumn<int>(
    'subject_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _subjectNameMeta = const VerificationMeta(
    'subjectName',
  );
  @override
  late final GeneratedColumn<String> subjectName = GeneratedColumn<String>(
    'subject_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _facultyNameMeta = const VerificationMeta(
    'facultyName',
  );
  @override
  late final GeneratedColumn<String> facultyName = GeneratedColumn<String>(
    'faculty_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lectureNoMeta = const VerificationMeta(
    'lectureNo',
  );
  @override
  late final GeneratedColumn<String> lectureNo = GeneratedColumn<String>(
    'lecture_no',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attendanceDateMeta = const VerificationMeta(
    'attendanceDate',
  );
  @override
  late final GeneratedColumn<String> attendanceDate = GeneratedColumn<String>(
    'attendance_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rollNoMeta = const VerificationMeta('rollNo');
  @override
  late final GeneratedColumn<String> rollNo = GeneratedColumn<String>(
    'roll_no',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    subjectId,
    subjectName,
    facultyName,
    lectureNo,
    status,
    attendanceDate,
    createdAt,
    rollNo,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'attendance_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<AttendanceLogsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('subject_id')) {
      context.handle(
        _subjectIdMeta,
        subjectId.isAcceptableOrUnknown(data['subject_id']!, _subjectIdMeta),
      );
    }
    if (data.containsKey('subject_name')) {
      context.handle(
        _subjectNameMeta,
        subjectName.isAcceptableOrUnknown(
          data['subject_name']!,
          _subjectNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_subjectNameMeta);
    }
    if (data.containsKey('faculty_name')) {
      context.handle(
        _facultyNameMeta,
        facultyName.isAcceptableOrUnknown(
          data['faculty_name']!,
          _facultyNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_facultyNameMeta);
    }
    if (data.containsKey('lecture_no')) {
      context.handle(
        _lectureNoMeta,
        lectureNo.isAcceptableOrUnknown(data['lecture_no']!, _lectureNoMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('attendance_date')) {
      context.handle(
        _attendanceDateMeta,
        attendanceDate.isAcceptableOrUnknown(
          data['attendance_date']!,
          _attendanceDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_attendanceDateMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('roll_no')) {
      context.handle(
        _rollNoMeta,
        rollNo.isAcceptableOrUnknown(data['roll_no']!, _rollNoMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AttendanceLogsTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AttendanceLogsTableData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      subjectId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}subject_id'],
      ),
      subjectName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subject_name'],
      )!,
      facultyName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}faculty_name'],
      )!,
      lectureNo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lecture_no'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      attendanceDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}attendance_date'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      ),
      rollNo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}roll_no'],
      ),
    );
  }

  @override
  $AttendanceLogsTableTable createAlias(String alias) {
    return $AttendanceLogsTableTable(attachedDatabase, alias);
  }
}

class AttendanceLogsTableData extends DataClass
    implements Insertable<AttendanceLogsTableData> {
  final int id;
  final int? subjectId;
  final String subjectName;
  final String facultyName;
  final String? lectureNo;
  final String status;
  final String attendanceDate;
  final String? createdAt;
  final String? rollNo;
  const AttendanceLogsTableData({
    required this.id,
    this.subjectId,
    required this.subjectName,
    required this.facultyName,
    this.lectureNo,
    required this.status,
    required this.attendanceDate,
    this.createdAt,
    this.rollNo,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || subjectId != null) {
      map['subject_id'] = Variable<int>(subjectId);
    }
    map['subject_name'] = Variable<String>(subjectName);
    map['faculty_name'] = Variable<String>(facultyName);
    if (!nullToAbsent || lectureNo != null) {
      map['lecture_no'] = Variable<String>(lectureNo);
    }
    map['status'] = Variable<String>(status);
    map['attendance_date'] = Variable<String>(attendanceDate);
    if (!nullToAbsent || createdAt != null) {
      map['created_at'] = Variable<String>(createdAt);
    }
    if (!nullToAbsent || rollNo != null) {
      map['roll_no'] = Variable<String>(rollNo);
    }
    return map;
  }

  AttendanceLogsTableCompanion toCompanion(bool nullToAbsent) {
    return AttendanceLogsTableCompanion(
      id: Value(id),
      subjectId: subjectId == null && nullToAbsent
          ? const Value.absent()
          : Value(subjectId),
      subjectName: Value(subjectName),
      facultyName: Value(facultyName),
      lectureNo: lectureNo == null && nullToAbsent
          ? const Value.absent()
          : Value(lectureNo),
      status: Value(status),
      attendanceDate: Value(attendanceDate),
      createdAt: createdAt == null && nullToAbsent
          ? const Value.absent()
          : Value(createdAt),
      rollNo: rollNo == null && nullToAbsent
          ? const Value.absent()
          : Value(rollNo),
    );
  }

  factory AttendanceLogsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AttendanceLogsTableData(
      id: serializer.fromJson<int>(json['id']),
      subjectId: serializer.fromJson<int?>(json['subjectId']),
      subjectName: serializer.fromJson<String>(json['subjectName']),
      facultyName: serializer.fromJson<String>(json['facultyName']),
      lectureNo: serializer.fromJson<String?>(json['lectureNo']),
      status: serializer.fromJson<String>(json['status']),
      attendanceDate: serializer.fromJson<String>(json['attendanceDate']),
      createdAt: serializer.fromJson<String?>(json['createdAt']),
      rollNo: serializer.fromJson<String?>(json['rollNo']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'subjectId': serializer.toJson<int?>(subjectId),
      'subjectName': serializer.toJson<String>(subjectName),
      'facultyName': serializer.toJson<String>(facultyName),
      'lectureNo': serializer.toJson<String?>(lectureNo),
      'status': serializer.toJson<String>(status),
      'attendanceDate': serializer.toJson<String>(attendanceDate),
      'createdAt': serializer.toJson<String?>(createdAt),
      'rollNo': serializer.toJson<String?>(rollNo),
    };
  }

  AttendanceLogsTableData copyWith({
    int? id,
    Value<int?> subjectId = const Value.absent(),
    String? subjectName,
    String? facultyName,
    Value<String?> lectureNo = const Value.absent(),
    String? status,
    String? attendanceDate,
    Value<String?> createdAt = const Value.absent(),
    Value<String?> rollNo = const Value.absent(),
  }) => AttendanceLogsTableData(
    id: id ?? this.id,
    subjectId: subjectId.present ? subjectId.value : this.subjectId,
    subjectName: subjectName ?? this.subjectName,
    facultyName: facultyName ?? this.facultyName,
    lectureNo: lectureNo.present ? lectureNo.value : this.lectureNo,
    status: status ?? this.status,
    attendanceDate: attendanceDate ?? this.attendanceDate,
    createdAt: createdAt.present ? createdAt.value : this.createdAt,
    rollNo: rollNo.present ? rollNo.value : this.rollNo,
  );
  AttendanceLogsTableData copyWithCompanion(AttendanceLogsTableCompanion data) {
    return AttendanceLogsTableData(
      id: data.id.present ? data.id.value : this.id,
      subjectId: data.subjectId.present ? data.subjectId.value : this.subjectId,
      subjectName: data.subjectName.present
          ? data.subjectName.value
          : this.subjectName,
      facultyName: data.facultyName.present
          ? data.facultyName.value
          : this.facultyName,
      lectureNo: data.lectureNo.present ? data.lectureNo.value : this.lectureNo,
      status: data.status.present ? data.status.value : this.status,
      attendanceDate: data.attendanceDate.present
          ? data.attendanceDate.value
          : this.attendanceDate,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      rollNo: data.rollNo.present ? data.rollNo.value : this.rollNo,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AttendanceLogsTableData(')
          ..write('id: $id, ')
          ..write('subjectId: $subjectId, ')
          ..write('subjectName: $subjectName, ')
          ..write('facultyName: $facultyName, ')
          ..write('lectureNo: $lectureNo, ')
          ..write('status: $status, ')
          ..write('attendanceDate: $attendanceDate, ')
          ..write('createdAt: $createdAt, ')
          ..write('rollNo: $rollNo')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    subjectId,
    subjectName,
    facultyName,
    lectureNo,
    status,
    attendanceDate,
    createdAt,
    rollNo,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AttendanceLogsTableData &&
          other.id == this.id &&
          other.subjectId == this.subjectId &&
          other.subjectName == this.subjectName &&
          other.facultyName == this.facultyName &&
          other.lectureNo == this.lectureNo &&
          other.status == this.status &&
          other.attendanceDate == this.attendanceDate &&
          other.createdAt == this.createdAt &&
          other.rollNo == this.rollNo);
}

class AttendanceLogsTableCompanion
    extends UpdateCompanion<AttendanceLogsTableData> {
  final Value<int> id;
  final Value<int?> subjectId;
  final Value<String> subjectName;
  final Value<String> facultyName;
  final Value<String?> lectureNo;
  final Value<String> status;
  final Value<String> attendanceDate;
  final Value<String?> createdAt;
  final Value<String?> rollNo;
  const AttendanceLogsTableCompanion({
    this.id = const Value.absent(),
    this.subjectId = const Value.absent(),
    this.subjectName = const Value.absent(),
    this.facultyName = const Value.absent(),
    this.lectureNo = const Value.absent(),
    this.status = const Value.absent(),
    this.attendanceDate = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rollNo = const Value.absent(),
  });
  AttendanceLogsTableCompanion.insert({
    this.id = const Value.absent(),
    this.subjectId = const Value.absent(),
    required String subjectName,
    required String facultyName,
    this.lectureNo = const Value.absent(),
    required String status,
    required String attendanceDate,
    this.createdAt = const Value.absent(),
    this.rollNo = const Value.absent(),
  }) : subjectName = Value(subjectName),
       facultyName = Value(facultyName),
       status = Value(status),
       attendanceDate = Value(attendanceDate);
  static Insertable<AttendanceLogsTableData> custom({
    Expression<int>? id,
    Expression<int>? subjectId,
    Expression<String>? subjectName,
    Expression<String>? facultyName,
    Expression<String>? lectureNo,
    Expression<String>? status,
    Expression<String>? attendanceDate,
    Expression<String>? createdAt,
    Expression<String>? rollNo,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (subjectId != null) 'subject_id': subjectId,
      if (subjectName != null) 'subject_name': subjectName,
      if (facultyName != null) 'faculty_name': facultyName,
      if (lectureNo != null) 'lecture_no': lectureNo,
      if (status != null) 'status': status,
      if (attendanceDate != null) 'attendance_date': attendanceDate,
      if (createdAt != null) 'created_at': createdAt,
      if (rollNo != null) 'roll_no': rollNo,
    });
  }

  AttendanceLogsTableCompanion copyWith({
    Value<int>? id,
    Value<int?>? subjectId,
    Value<String>? subjectName,
    Value<String>? facultyName,
    Value<String?>? lectureNo,
    Value<String>? status,
    Value<String>? attendanceDate,
    Value<String?>? createdAt,
    Value<String?>? rollNo,
  }) {
    return AttendanceLogsTableCompanion(
      id: id ?? this.id,
      subjectId: subjectId ?? this.subjectId,
      subjectName: subjectName ?? this.subjectName,
      facultyName: facultyName ?? this.facultyName,
      lectureNo: lectureNo ?? this.lectureNo,
      status: status ?? this.status,
      attendanceDate: attendanceDate ?? this.attendanceDate,
      createdAt: createdAt ?? this.createdAt,
      rollNo: rollNo ?? this.rollNo,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (subjectId.present) {
      map['subject_id'] = Variable<int>(subjectId.value);
    }
    if (subjectName.present) {
      map['subject_name'] = Variable<String>(subjectName.value);
    }
    if (facultyName.present) {
      map['faculty_name'] = Variable<String>(facultyName.value);
    }
    if (lectureNo.present) {
      map['lecture_no'] = Variable<String>(lectureNo.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (attendanceDate.present) {
      map['attendance_date'] = Variable<String>(attendanceDate.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (rollNo.present) {
      map['roll_no'] = Variable<String>(rollNo.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AttendanceLogsTableCompanion(')
          ..write('id: $id, ')
          ..write('subjectId: $subjectId, ')
          ..write('subjectName: $subjectName, ')
          ..write('facultyName: $facultyName, ')
          ..write('lectureNo: $lectureNo, ')
          ..write('status: $status, ')
          ..write('attendanceDate: $attendanceDate, ')
          ..write('createdAt: $createdAt, ')
          ..write('rollNo: $rollNo')
          ..write(')'))
        .toString();
  }
}

class $MonthlyStatsTableTable extends MonthlyStatsTable
    with TableInfo<$MonthlyStatsTableTable, MonthlyStatsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MonthlyStatsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  @override
  late final GeneratedColumn<int> year = GeneratedColumn<int>(
    'year',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _monthNumberMeta = const VerificationMeta(
    'monthNumber',
  );
  @override
  late final GeneratedColumn<int> monthNumber = GeneratedColumn<int>(
    'month_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _monthLabelMeta = const VerificationMeta(
    'monthLabel',
  );
  @override
  late final GeneratedColumn<String> monthLabel = GeneratedColumn<String>(
    'month_label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _presentMeta = const VerificationMeta(
    'present',
  );
  @override
  late final GeneratedColumn<int> present = GeneratedColumn<int>(
    'present',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _totalMeta = const VerificationMeta('total');
  @override
  late final GeneratedColumn<int> total = GeneratedColumn<int>(
    'total',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _percentageMeta = const VerificationMeta(
    'percentage',
  );
  @override
  late final GeneratedColumn<double> percentage = GeneratedColumn<double>(
    'percentage',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    year,
    monthNumber,
    monthLabel,
    present,
    total,
    percentage,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'monthly_stats';
  @override
  VerificationContext validateIntegrity(
    Insertable<MonthlyStatsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('year')) {
      context.handle(
        _yearMeta,
        year.isAcceptableOrUnknown(data['year']!, _yearMeta),
      );
    } else if (isInserting) {
      context.missing(_yearMeta);
    }
    if (data.containsKey('month_number')) {
      context.handle(
        _monthNumberMeta,
        monthNumber.isAcceptableOrUnknown(
          data['month_number']!,
          _monthNumberMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_monthNumberMeta);
    }
    if (data.containsKey('month_label')) {
      context.handle(
        _monthLabelMeta,
        monthLabel.isAcceptableOrUnknown(data['month_label']!, _monthLabelMeta),
      );
    } else if (isInserting) {
      context.missing(_monthLabelMeta);
    }
    if (data.containsKey('present')) {
      context.handle(
        _presentMeta,
        present.isAcceptableOrUnknown(data['present']!, _presentMeta),
      );
    } else if (isInserting) {
      context.missing(_presentMeta);
    }
    if (data.containsKey('total')) {
      context.handle(
        _totalMeta,
        total.isAcceptableOrUnknown(data['total']!, _totalMeta),
      );
    } else if (isInserting) {
      context.missing(_totalMeta);
    }
    if (data.containsKey('percentage')) {
      context.handle(
        _percentageMeta,
        percentage.isAcceptableOrUnknown(data['percentage']!, _percentageMeta),
      );
    } else if (isInserting) {
      context.missing(_percentageMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {year, monthNumber};
  @override
  MonthlyStatsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MonthlyStatsTableData(
      year: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}year'],
      )!,
      monthNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}month_number'],
      )!,
      monthLabel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}month_label'],
      )!,
      present: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}present'],
      )!,
      total: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total'],
      )!,
      percentage: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}percentage'],
      )!,
    );
  }

  @override
  $MonthlyStatsTableTable createAlias(String alias) {
    return $MonthlyStatsTableTable(attachedDatabase, alias);
  }
}

class MonthlyStatsTableData extends DataClass
    implements Insertable<MonthlyStatsTableData> {
  final int year;
  final int monthNumber;
  final String monthLabel;
  final int present;
  final int total;
  final double percentage;
  const MonthlyStatsTableData({
    required this.year,
    required this.monthNumber,
    required this.monthLabel,
    required this.present,
    required this.total,
    required this.percentage,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['year'] = Variable<int>(year);
    map['month_number'] = Variable<int>(monthNumber);
    map['month_label'] = Variable<String>(monthLabel);
    map['present'] = Variable<int>(present);
    map['total'] = Variable<int>(total);
    map['percentage'] = Variable<double>(percentage);
    return map;
  }

  MonthlyStatsTableCompanion toCompanion(bool nullToAbsent) {
    return MonthlyStatsTableCompanion(
      year: Value(year),
      monthNumber: Value(monthNumber),
      monthLabel: Value(monthLabel),
      present: Value(present),
      total: Value(total),
      percentage: Value(percentage),
    );
  }

  factory MonthlyStatsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MonthlyStatsTableData(
      year: serializer.fromJson<int>(json['year']),
      monthNumber: serializer.fromJson<int>(json['monthNumber']),
      monthLabel: serializer.fromJson<String>(json['monthLabel']),
      present: serializer.fromJson<int>(json['present']),
      total: serializer.fromJson<int>(json['total']),
      percentage: serializer.fromJson<double>(json['percentage']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'year': serializer.toJson<int>(year),
      'monthNumber': serializer.toJson<int>(monthNumber),
      'monthLabel': serializer.toJson<String>(monthLabel),
      'present': serializer.toJson<int>(present),
      'total': serializer.toJson<int>(total),
      'percentage': serializer.toJson<double>(percentage),
    };
  }

  MonthlyStatsTableData copyWith({
    int? year,
    int? monthNumber,
    String? monthLabel,
    int? present,
    int? total,
    double? percentage,
  }) => MonthlyStatsTableData(
    year: year ?? this.year,
    monthNumber: monthNumber ?? this.monthNumber,
    monthLabel: monthLabel ?? this.monthLabel,
    present: present ?? this.present,
    total: total ?? this.total,
    percentage: percentage ?? this.percentage,
  );
  MonthlyStatsTableData copyWithCompanion(MonthlyStatsTableCompanion data) {
    return MonthlyStatsTableData(
      year: data.year.present ? data.year.value : this.year,
      monthNumber: data.monthNumber.present
          ? data.monthNumber.value
          : this.monthNumber,
      monthLabel: data.monthLabel.present
          ? data.monthLabel.value
          : this.monthLabel,
      present: data.present.present ? data.present.value : this.present,
      total: data.total.present ? data.total.value : this.total,
      percentage: data.percentage.present
          ? data.percentage.value
          : this.percentage,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MonthlyStatsTableData(')
          ..write('year: $year, ')
          ..write('monthNumber: $monthNumber, ')
          ..write('monthLabel: $monthLabel, ')
          ..write('present: $present, ')
          ..write('total: $total, ')
          ..write('percentage: $percentage')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(year, monthNumber, monthLabel, present, total, percentage);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MonthlyStatsTableData &&
          other.year == this.year &&
          other.monthNumber == this.monthNumber &&
          other.monthLabel == this.monthLabel &&
          other.present == this.present &&
          other.total == this.total &&
          other.percentage == this.percentage);
}

class MonthlyStatsTableCompanion
    extends UpdateCompanion<MonthlyStatsTableData> {
  final Value<int> year;
  final Value<int> monthNumber;
  final Value<String> monthLabel;
  final Value<int> present;
  final Value<int> total;
  final Value<double> percentage;
  final Value<int> rowid;
  const MonthlyStatsTableCompanion({
    this.year = const Value.absent(),
    this.monthNumber = const Value.absent(),
    this.monthLabel = const Value.absent(),
    this.present = const Value.absent(),
    this.total = const Value.absent(),
    this.percentage = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MonthlyStatsTableCompanion.insert({
    required int year,
    required int monthNumber,
    required String monthLabel,
    required int present,
    required int total,
    required double percentage,
    this.rowid = const Value.absent(),
  }) : year = Value(year),
       monthNumber = Value(monthNumber),
       monthLabel = Value(monthLabel),
       present = Value(present),
       total = Value(total),
       percentage = Value(percentage);
  static Insertable<MonthlyStatsTableData> custom({
    Expression<int>? year,
    Expression<int>? monthNumber,
    Expression<String>? monthLabel,
    Expression<int>? present,
    Expression<int>? total,
    Expression<double>? percentage,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (year != null) 'year': year,
      if (monthNumber != null) 'month_number': monthNumber,
      if (monthLabel != null) 'month_label': monthLabel,
      if (present != null) 'present': present,
      if (total != null) 'total': total,
      if (percentage != null) 'percentage': percentage,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MonthlyStatsTableCompanion copyWith({
    Value<int>? year,
    Value<int>? monthNumber,
    Value<String>? monthLabel,
    Value<int>? present,
    Value<int>? total,
    Value<double>? percentage,
    Value<int>? rowid,
  }) {
    return MonthlyStatsTableCompanion(
      year: year ?? this.year,
      monthNumber: monthNumber ?? this.monthNumber,
      monthLabel: monthLabel ?? this.monthLabel,
      present: present ?? this.present,
      total: total ?? this.total,
      percentage: percentage ?? this.percentage,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (year.present) {
      map['year'] = Variable<int>(year.value);
    }
    if (monthNumber.present) {
      map['month_number'] = Variable<int>(monthNumber.value);
    }
    if (monthLabel.present) {
      map['month_label'] = Variable<String>(monthLabel.value);
    }
    if (present.present) {
      map['present'] = Variable<int>(present.value);
    }
    if (total.present) {
      map['total'] = Variable<int>(total.value);
    }
    if (percentage.present) {
      map['percentage'] = Variable<double>(percentage.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MonthlyStatsTableCompanion(')
          ..write('year: $year, ')
          ..write('monthNumber: $monthNumber, ')
          ..write('monthLabel: $monthLabel, ')
          ..write('present: $present, ')
          ..write('total: $total, ')
          ..write('percentage: $percentage, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WeeklyPeriodsTableTable extends WeeklyPeriodsTable
    with TableInfo<$WeeklyPeriodsTableTable, WeeklyPeriodsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WeeklyPeriodsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _routineIdMeta = const VerificationMeta(
    'routineId',
  );
  @override
  late final GeneratedColumn<int> routineId = GeneratedColumn<int>(
    'routine_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _periodDateMeta = const VerificationMeta(
    'periodDate',
  );
  @override
  late final GeneratedColumn<String> periodDate = GeneratedColumn<String>(
    'period_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dayNameMeta = const VerificationMeta(
    'dayName',
  );
  @override
  late final GeneratedColumn<String> dayName = GeneratedColumn<String>(
    'day_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _subjectIdMeta = const VerificationMeta(
    'subjectId',
  );
  @override
  late final GeneratedColumn<int> subjectId = GeneratedColumn<int>(
    'subject_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _subjectNameMeta = const VerificationMeta(
    'subjectName',
  );
  @override
  late final GeneratedColumn<String> subjectName = GeneratedColumn<String>(
    'subject_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startTimeMeta = const VerificationMeta(
    'startTime',
  );
  @override
  late final GeneratedColumn<String> startTime = GeneratedColumn<String>(
    'start_time',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endTimeMeta = const VerificationMeta(
    'endTime',
  );
  @override
  late final GeneratedColumn<String> endTime = GeneratedColumn<String>(
    'end_time',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _roomNoMeta = const VerificationMeta('roomNo');
  @override
  late final GeneratedColumn<String> roomNo = GeneratedColumn<String>(
    'room_no',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _teacherNameMeta = const VerificationMeta(
    'teacherName',
  );
  @override
  late final GeneratedColumn<String> teacherName = GeneratedColumn<String>(
    'teacher_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    routineId,
    periodDate,
    dayName,
    subjectId,
    subjectName,
    startTime,
    endTime,
    roomNo,
    status,
    teacherName,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'weekly_periods';
  @override
  VerificationContext validateIntegrity(
    Insertable<WeeklyPeriodsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('routine_id')) {
      context.handle(
        _routineIdMeta,
        routineId.isAcceptableOrUnknown(data['routine_id']!, _routineIdMeta),
      );
    } else if (isInserting) {
      context.missing(_routineIdMeta);
    }
    if (data.containsKey('period_date')) {
      context.handle(
        _periodDateMeta,
        periodDate.isAcceptableOrUnknown(data['period_date']!, _periodDateMeta),
      );
    } else if (isInserting) {
      context.missing(_periodDateMeta);
    }
    if (data.containsKey('day_name')) {
      context.handle(
        _dayNameMeta,
        dayName.isAcceptableOrUnknown(data['day_name']!, _dayNameMeta),
      );
    } else if (isInserting) {
      context.missing(_dayNameMeta);
    }
    if (data.containsKey('subject_id')) {
      context.handle(
        _subjectIdMeta,
        subjectId.isAcceptableOrUnknown(data['subject_id']!, _subjectIdMeta),
      );
    }
    if (data.containsKey('subject_name')) {
      context.handle(
        _subjectNameMeta,
        subjectName.isAcceptableOrUnknown(
          data['subject_name']!,
          _subjectNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_subjectNameMeta);
    }
    if (data.containsKey('start_time')) {
      context.handle(
        _startTimeMeta,
        startTime.isAcceptableOrUnknown(data['start_time']!, _startTimeMeta),
      );
    } else if (isInserting) {
      context.missing(_startTimeMeta);
    }
    if (data.containsKey('end_time')) {
      context.handle(
        _endTimeMeta,
        endTime.isAcceptableOrUnknown(data['end_time']!, _endTimeMeta),
      );
    } else if (isInserting) {
      context.missing(_endTimeMeta);
    }
    if (data.containsKey('room_no')) {
      context.handle(
        _roomNoMeta,
        roomNo.isAcceptableOrUnknown(data['room_no']!, _roomNoMeta),
      );
    } else if (isInserting) {
      context.missing(_roomNoMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('teacher_name')) {
      context.handle(
        _teacherNameMeta,
        teacherName.isAcceptableOrUnknown(
          data['teacher_name']!,
          _teacherNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_teacherNameMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {routineId, periodDate, startTime};
  @override
  WeeklyPeriodsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WeeklyPeriodsTableData(
      routineId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}routine_id'],
      )!,
      periodDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}period_date'],
      )!,
      dayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day_name'],
      )!,
      subjectId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}subject_id'],
      ),
      subjectName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subject_name'],
      )!,
      startTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_time'],
      )!,
      endTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_time'],
      )!,
      roomNo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}room_no'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      teacherName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}teacher_name'],
      )!,
    );
  }

  @override
  $WeeklyPeriodsTableTable createAlias(String alias) {
    return $WeeklyPeriodsTableTable(attachedDatabase, alias);
  }
}

class WeeklyPeriodsTableData extends DataClass
    implements Insertable<WeeklyPeriodsTableData> {
  final int routineId;
  final String periodDate;
  final String dayName;
  final int? subjectId;
  final String subjectName;
  final String startTime;
  final String endTime;
  final String roomNo;
  final String status;
  final String teacherName;
  const WeeklyPeriodsTableData({
    required this.routineId,
    required this.periodDate,
    required this.dayName,
    this.subjectId,
    required this.subjectName,
    required this.startTime,
    required this.endTime,
    required this.roomNo,
    required this.status,
    required this.teacherName,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['routine_id'] = Variable<int>(routineId);
    map['period_date'] = Variable<String>(periodDate);
    map['day_name'] = Variable<String>(dayName);
    if (!nullToAbsent || subjectId != null) {
      map['subject_id'] = Variable<int>(subjectId);
    }
    map['subject_name'] = Variable<String>(subjectName);
    map['start_time'] = Variable<String>(startTime);
    map['end_time'] = Variable<String>(endTime);
    map['room_no'] = Variable<String>(roomNo);
    map['status'] = Variable<String>(status);
    map['teacher_name'] = Variable<String>(teacherName);
    return map;
  }

  WeeklyPeriodsTableCompanion toCompanion(bool nullToAbsent) {
    return WeeklyPeriodsTableCompanion(
      routineId: Value(routineId),
      periodDate: Value(periodDate),
      dayName: Value(dayName),
      subjectId: subjectId == null && nullToAbsent
          ? const Value.absent()
          : Value(subjectId),
      subjectName: Value(subjectName),
      startTime: Value(startTime),
      endTime: Value(endTime),
      roomNo: Value(roomNo),
      status: Value(status),
      teacherName: Value(teacherName),
    );
  }

  factory WeeklyPeriodsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WeeklyPeriodsTableData(
      routineId: serializer.fromJson<int>(json['routineId']),
      periodDate: serializer.fromJson<String>(json['periodDate']),
      dayName: serializer.fromJson<String>(json['dayName']),
      subjectId: serializer.fromJson<int?>(json['subjectId']),
      subjectName: serializer.fromJson<String>(json['subjectName']),
      startTime: serializer.fromJson<String>(json['startTime']),
      endTime: serializer.fromJson<String>(json['endTime']),
      roomNo: serializer.fromJson<String>(json['roomNo']),
      status: serializer.fromJson<String>(json['status']),
      teacherName: serializer.fromJson<String>(json['teacherName']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'routineId': serializer.toJson<int>(routineId),
      'periodDate': serializer.toJson<String>(periodDate),
      'dayName': serializer.toJson<String>(dayName),
      'subjectId': serializer.toJson<int?>(subjectId),
      'subjectName': serializer.toJson<String>(subjectName),
      'startTime': serializer.toJson<String>(startTime),
      'endTime': serializer.toJson<String>(endTime),
      'roomNo': serializer.toJson<String>(roomNo),
      'status': serializer.toJson<String>(status),
      'teacherName': serializer.toJson<String>(teacherName),
    };
  }

  WeeklyPeriodsTableData copyWith({
    int? routineId,
    String? periodDate,
    String? dayName,
    Value<int?> subjectId = const Value.absent(),
    String? subjectName,
    String? startTime,
    String? endTime,
    String? roomNo,
    String? status,
    String? teacherName,
  }) => WeeklyPeriodsTableData(
    routineId: routineId ?? this.routineId,
    periodDate: periodDate ?? this.periodDate,
    dayName: dayName ?? this.dayName,
    subjectId: subjectId.present ? subjectId.value : this.subjectId,
    subjectName: subjectName ?? this.subjectName,
    startTime: startTime ?? this.startTime,
    endTime: endTime ?? this.endTime,
    roomNo: roomNo ?? this.roomNo,
    status: status ?? this.status,
    teacherName: teacherName ?? this.teacherName,
  );
  WeeklyPeriodsTableData copyWithCompanion(WeeklyPeriodsTableCompanion data) {
    return WeeklyPeriodsTableData(
      routineId: data.routineId.present ? data.routineId.value : this.routineId,
      periodDate: data.periodDate.present
          ? data.periodDate.value
          : this.periodDate,
      dayName: data.dayName.present ? data.dayName.value : this.dayName,
      subjectId: data.subjectId.present ? data.subjectId.value : this.subjectId,
      subjectName: data.subjectName.present
          ? data.subjectName.value
          : this.subjectName,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      endTime: data.endTime.present ? data.endTime.value : this.endTime,
      roomNo: data.roomNo.present ? data.roomNo.value : this.roomNo,
      status: data.status.present ? data.status.value : this.status,
      teacherName: data.teacherName.present
          ? data.teacherName.value
          : this.teacherName,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WeeklyPeriodsTableData(')
          ..write('routineId: $routineId, ')
          ..write('periodDate: $periodDate, ')
          ..write('dayName: $dayName, ')
          ..write('subjectId: $subjectId, ')
          ..write('subjectName: $subjectName, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('roomNo: $roomNo, ')
          ..write('status: $status, ')
          ..write('teacherName: $teacherName')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    routineId,
    periodDate,
    dayName,
    subjectId,
    subjectName,
    startTime,
    endTime,
    roomNo,
    status,
    teacherName,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WeeklyPeriodsTableData &&
          other.routineId == this.routineId &&
          other.periodDate == this.periodDate &&
          other.dayName == this.dayName &&
          other.subjectId == this.subjectId &&
          other.subjectName == this.subjectName &&
          other.startTime == this.startTime &&
          other.endTime == this.endTime &&
          other.roomNo == this.roomNo &&
          other.status == this.status &&
          other.teacherName == this.teacherName);
}

class WeeklyPeriodsTableCompanion
    extends UpdateCompanion<WeeklyPeriodsTableData> {
  final Value<int> routineId;
  final Value<String> periodDate;
  final Value<String> dayName;
  final Value<int?> subjectId;
  final Value<String> subjectName;
  final Value<String> startTime;
  final Value<String> endTime;
  final Value<String> roomNo;
  final Value<String> status;
  final Value<String> teacherName;
  final Value<int> rowid;
  const WeeklyPeriodsTableCompanion({
    this.routineId = const Value.absent(),
    this.periodDate = const Value.absent(),
    this.dayName = const Value.absent(),
    this.subjectId = const Value.absent(),
    this.subjectName = const Value.absent(),
    this.startTime = const Value.absent(),
    this.endTime = const Value.absent(),
    this.roomNo = const Value.absent(),
    this.status = const Value.absent(),
    this.teacherName = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WeeklyPeriodsTableCompanion.insert({
    required int routineId,
    required String periodDate,
    required String dayName,
    this.subjectId = const Value.absent(),
    required String subjectName,
    required String startTime,
    required String endTime,
    required String roomNo,
    required String status,
    required String teacherName,
    this.rowid = const Value.absent(),
  }) : routineId = Value(routineId),
       periodDate = Value(periodDate),
       dayName = Value(dayName),
       subjectName = Value(subjectName),
       startTime = Value(startTime),
       endTime = Value(endTime),
       roomNo = Value(roomNo),
       status = Value(status),
       teacherName = Value(teacherName);
  static Insertable<WeeklyPeriodsTableData> custom({
    Expression<int>? routineId,
    Expression<String>? periodDate,
    Expression<String>? dayName,
    Expression<int>? subjectId,
    Expression<String>? subjectName,
    Expression<String>? startTime,
    Expression<String>? endTime,
    Expression<String>? roomNo,
    Expression<String>? status,
    Expression<String>? teacherName,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (routineId != null) 'routine_id': routineId,
      if (periodDate != null) 'period_date': periodDate,
      if (dayName != null) 'day_name': dayName,
      if (subjectId != null) 'subject_id': subjectId,
      if (subjectName != null) 'subject_name': subjectName,
      if (startTime != null) 'start_time': startTime,
      if (endTime != null) 'end_time': endTime,
      if (roomNo != null) 'room_no': roomNo,
      if (status != null) 'status': status,
      if (teacherName != null) 'teacher_name': teacherName,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WeeklyPeriodsTableCompanion copyWith({
    Value<int>? routineId,
    Value<String>? periodDate,
    Value<String>? dayName,
    Value<int?>? subjectId,
    Value<String>? subjectName,
    Value<String>? startTime,
    Value<String>? endTime,
    Value<String>? roomNo,
    Value<String>? status,
    Value<String>? teacherName,
    Value<int>? rowid,
  }) {
    return WeeklyPeriodsTableCompanion(
      routineId: routineId ?? this.routineId,
      periodDate: periodDate ?? this.periodDate,
      dayName: dayName ?? this.dayName,
      subjectId: subjectId ?? this.subjectId,
      subjectName: subjectName ?? this.subjectName,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      roomNo: roomNo ?? this.roomNo,
      status: status ?? this.status,
      teacherName: teacherName ?? this.teacherName,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (routineId.present) {
      map['routine_id'] = Variable<int>(routineId.value);
    }
    if (periodDate.present) {
      map['period_date'] = Variable<String>(periodDate.value);
    }
    if (dayName.present) {
      map['day_name'] = Variable<String>(dayName.value);
    }
    if (subjectId.present) {
      map['subject_id'] = Variable<int>(subjectId.value);
    }
    if (subjectName.present) {
      map['subject_name'] = Variable<String>(subjectName.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<String>(startTime.value);
    }
    if (endTime.present) {
      map['end_time'] = Variable<String>(endTime.value);
    }
    if (roomNo.present) {
      map['room_no'] = Variable<String>(roomNo.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (teacherName.present) {
      map['teacher_name'] = Variable<String>(teacherName.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WeeklyPeriodsTableCompanion(')
          ..write('routineId: $routineId, ')
          ..write('periodDate: $periodDate, ')
          ..write('dayName: $dayName, ')
          ..write('subjectId: $subjectId, ')
          ..write('subjectName: $subjectName, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('roomNo: $roomNo, ')
          ..write('status: $status, ')
          ..write('teacherName: $teacherName, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SeenAttendanceIdsTableTable extends SeenAttendanceIdsTable
    with TableInfo<$SeenAttendanceIdsTableTable, SeenAttendanceIdsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SeenAttendanceIdsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyIdMeta = const VerificationMeta('keyId');
  @override
  late final GeneratedColumn<String> keyId = GeneratedColumn<String>(
    'key_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recordedAtMsMeta = const VerificationMeta(
    'recordedAtMs',
  );
  @override
  late final GeneratedColumn<int> recordedAtMs = GeneratedColumn<int>(
    'recorded_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isDeliveredMeta = const VerificationMeta(
    'isDelivered',
  );
  @override
  late final GeneratedColumn<bool> isDelivered = GeneratedColumn<bool>(
    'is_delivered',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_delivered" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [keyId, recordedAtMs, isDelivered];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'seen_attendance_ids';
  @override
  VerificationContext validateIntegrity(
    Insertable<SeenAttendanceIdsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key_id')) {
      context.handle(
        _keyIdMeta,
        keyId.isAcceptableOrUnknown(data['key_id']!, _keyIdMeta),
      );
    } else if (isInserting) {
      context.missing(_keyIdMeta);
    }
    if (data.containsKey('recorded_at_ms')) {
      context.handle(
        _recordedAtMsMeta,
        recordedAtMs.isAcceptableOrUnknown(
          data['recorded_at_ms']!,
          _recordedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recordedAtMsMeta);
    }
    if (data.containsKey('is_delivered')) {
      context.handle(
        _isDeliveredMeta,
        isDelivered.isAcceptableOrUnknown(
          data['is_delivered']!,
          _isDeliveredMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {keyId};
  @override
  SeenAttendanceIdsTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SeenAttendanceIdsTableData(
      keyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key_id'],
      )!,
      recordedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}recorded_at_ms'],
      )!,
      isDelivered: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_delivered'],
      )!,
    );
  }

  @override
  $SeenAttendanceIdsTableTable createAlias(String alias) {
    return $SeenAttendanceIdsTableTable(attachedDatabase, alias);
  }
}

class SeenAttendanceIdsTableData extends DataClass
    implements Insertable<SeenAttendanceIdsTableData> {
  final String keyId;
  final int recordedAtMs;
  final bool isDelivered;
  const SeenAttendanceIdsTableData({
    required this.keyId,
    required this.recordedAtMs,
    required this.isDelivered,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key_id'] = Variable<String>(keyId);
    map['recorded_at_ms'] = Variable<int>(recordedAtMs);
    map['is_delivered'] = Variable<bool>(isDelivered);
    return map;
  }

  SeenAttendanceIdsTableCompanion toCompanion(bool nullToAbsent) {
    return SeenAttendanceIdsTableCompanion(
      keyId: Value(keyId),
      recordedAtMs: Value(recordedAtMs),
      isDelivered: Value(isDelivered),
    );
  }

  factory SeenAttendanceIdsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SeenAttendanceIdsTableData(
      keyId: serializer.fromJson<String>(json['keyId']),
      recordedAtMs: serializer.fromJson<int>(json['recordedAtMs']),
      isDelivered: serializer.fromJson<bool>(json['isDelivered']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'keyId': serializer.toJson<String>(keyId),
      'recordedAtMs': serializer.toJson<int>(recordedAtMs),
      'isDelivered': serializer.toJson<bool>(isDelivered),
    };
  }

  SeenAttendanceIdsTableData copyWith({
    String? keyId,
    int? recordedAtMs,
    bool? isDelivered,
  }) => SeenAttendanceIdsTableData(
    keyId: keyId ?? this.keyId,
    recordedAtMs: recordedAtMs ?? this.recordedAtMs,
    isDelivered: isDelivered ?? this.isDelivered,
  );
  SeenAttendanceIdsTableData copyWithCompanion(
    SeenAttendanceIdsTableCompanion data,
  ) {
    return SeenAttendanceIdsTableData(
      keyId: data.keyId.present ? data.keyId.value : this.keyId,
      recordedAtMs: data.recordedAtMs.present
          ? data.recordedAtMs.value
          : this.recordedAtMs,
      isDelivered: data.isDelivered.present
          ? data.isDelivered.value
          : this.isDelivered,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SeenAttendanceIdsTableData(')
          ..write('keyId: $keyId, ')
          ..write('recordedAtMs: $recordedAtMs, ')
          ..write('isDelivered: $isDelivered')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(keyId, recordedAtMs, isDelivered);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SeenAttendanceIdsTableData &&
          other.keyId == this.keyId &&
          other.recordedAtMs == this.recordedAtMs &&
          other.isDelivered == this.isDelivered);
}

class SeenAttendanceIdsTableCompanion
    extends UpdateCompanion<SeenAttendanceIdsTableData> {
  final Value<String> keyId;
  final Value<int> recordedAtMs;
  final Value<bool> isDelivered;
  final Value<int> rowid;
  const SeenAttendanceIdsTableCompanion({
    this.keyId = const Value.absent(),
    this.recordedAtMs = const Value.absent(),
    this.isDelivered = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SeenAttendanceIdsTableCompanion.insert({
    required String keyId,
    required int recordedAtMs,
    this.isDelivered = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : keyId = Value(keyId),
       recordedAtMs = Value(recordedAtMs);
  static Insertable<SeenAttendanceIdsTableData> custom({
    Expression<String>? keyId,
    Expression<int>? recordedAtMs,
    Expression<bool>? isDelivered,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (keyId != null) 'key_id': keyId,
      if (recordedAtMs != null) 'recorded_at_ms': recordedAtMs,
      if (isDelivered != null) 'is_delivered': isDelivered,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SeenAttendanceIdsTableCompanion copyWith({
    Value<String>? keyId,
    Value<int>? recordedAtMs,
    Value<bool>? isDelivered,
    Value<int>? rowid,
  }) {
    return SeenAttendanceIdsTableCompanion(
      keyId: keyId ?? this.keyId,
      recordedAtMs: recordedAtMs ?? this.recordedAtMs,
      isDelivered: isDelivered ?? this.isDelivered,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (keyId.present) {
      map['key_id'] = Variable<String>(keyId.value);
    }
    if (recordedAtMs.present) {
      map['recorded_at_ms'] = Variable<int>(recordedAtMs.value);
    }
    if (isDelivered.present) {
      map['is_delivered'] = Variable<bool>(isDelivered.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SeenAttendanceIdsTableCompanion(')
          ..write('keyId: $keyId, ')
          ..write('recordedAtMs: $recordedAtMs, ')
          ..write('isDelivered: $isDelivered, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NotificationEventsTableTable extends NotificationEventsTable
    with TableInfo<$NotificationEventsTableTable, NotificationEventsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotificationEventsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _rowIdMeta = const VerificationMeta('rowId');
  @override
  late final GeneratedColumn<int> rowId = GeneratedColumn<int>(
    'row_id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _attendanceIdMeta = const VerificationMeta(
    'attendanceId',
  );
  @override
  late final GeneratedColumn<int> attendanceId = GeneratedColumn<int>(
    'attendance_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _subjectNameMeta = const VerificationMeta(
    'subjectName',
  );
  @override
  late final GeneratedColumn<String> subjectName = GeneratedColumn<String>(
    'subject_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timestampMsMeta = const VerificationMeta(
    'timestampMs',
  );
  @override
  late final GeneratedColumn<int> timestampMs = GeneratedColumn<int>(
    'timestamp_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deliveredMeta = const VerificationMeta(
    'delivered',
  );
  @override
  late final GeneratedColumn<bool> delivered = GeneratedColumn<bool>(
    'delivered',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("delivered" IN (0, 1))',
    ),
  );
  static const VerificationMeta _attendanceDateMeta = const VerificationMeta(
    'attendanceDate',
  );
  @override
  late final GeneratedColumn<String> attendanceDate = GeneratedColumn<String>(
    'attendance_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    rowId,
    attendanceId,
    subjectName,
    status,
    timestampMs,
    delivered,
    attendanceDate,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notification_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<NotificationEventsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('row_id')) {
      context.handle(
        _rowIdMeta,
        rowId.isAcceptableOrUnknown(data['row_id']!, _rowIdMeta),
      );
    }
    if (data.containsKey('attendance_id')) {
      context.handle(
        _attendanceIdMeta,
        attendanceId.isAcceptableOrUnknown(
          data['attendance_id']!,
          _attendanceIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_attendanceIdMeta);
    }
    if (data.containsKey('subject_name')) {
      context.handle(
        _subjectNameMeta,
        subjectName.isAcceptableOrUnknown(
          data['subject_name']!,
          _subjectNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_subjectNameMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('timestamp_ms')) {
      context.handle(
        _timestampMsMeta,
        timestampMs.isAcceptableOrUnknown(
          data['timestamp_ms']!,
          _timestampMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_timestampMsMeta);
    }
    if (data.containsKey('delivered')) {
      context.handle(
        _deliveredMeta,
        delivered.isAcceptableOrUnknown(data['delivered']!, _deliveredMeta),
      );
    } else if (isInserting) {
      context.missing(_deliveredMeta);
    }
    if (data.containsKey('attendance_date')) {
      context.handle(
        _attendanceDateMeta,
        attendanceDate.isAcceptableOrUnknown(
          data['attendance_date']!,
          _attendanceDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_attendanceDateMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {rowId};
  @override
  NotificationEventsTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NotificationEventsTableData(
      rowId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}row_id'],
      )!,
      attendanceId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attendance_id'],
      )!,
      subjectName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subject_name'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      timestampMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp_ms'],
      )!,
      delivered: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}delivered'],
      )!,
      attendanceDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}attendance_date'],
      )!,
    );
  }

  @override
  $NotificationEventsTableTable createAlias(String alias) {
    return $NotificationEventsTableTable(attachedDatabase, alias);
  }
}

class NotificationEventsTableData extends DataClass
    implements Insertable<NotificationEventsTableData> {
  final int rowId;
  final int attendanceId;
  final String subjectName;
  final String status;
  final int timestampMs;
  final bool delivered;
  final String attendanceDate;
  const NotificationEventsTableData({
    required this.rowId,
    required this.attendanceId,
    required this.subjectName,
    required this.status,
    required this.timestampMs,
    required this.delivered,
    required this.attendanceDate,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['row_id'] = Variable<int>(rowId);
    map['attendance_id'] = Variable<int>(attendanceId);
    map['subject_name'] = Variable<String>(subjectName);
    map['status'] = Variable<String>(status);
    map['timestamp_ms'] = Variable<int>(timestampMs);
    map['delivered'] = Variable<bool>(delivered);
    map['attendance_date'] = Variable<String>(attendanceDate);
    return map;
  }

  NotificationEventsTableCompanion toCompanion(bool nullToAbsent) {
    return NotificationEventsTableCompanion(
      rowId: Value(rowId),
      attendanceId: Value(attendanceId),
      subjectName: Value(subjectName),
      status: Value(status),
      timestampMs: Value(timestampMs),
      delivered: Value(delivered),
      attendanceDate: Value(attendanceDate),
    );
  }

  factory NotificationEventsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NotificationEventsTableData(
      rowId: serializer.fromJson<int>(json['rowId']),
      attendanceId: serializer.fromJson<int>(json['attendanceId']),
      subjectName: serializer.fromJson<String>(json['subjectName']),
      status: serializer.fromJson<String>(json['status']),
      timestampMs: serializer.fromJson<int>(json['timestampMs']),
      delivered: serializer.fromJson<bool>(json['delivered']),
      attendanceDate: serializer.fromJson<String>(json['attendanceDate']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'rowId': serializer.toJson<int>(rowId),
      'attendanceId': serializer.toJson<int>(attendanceId),
      'subjectName': serializer.toJson<String>(subjectName),
      'status': serializer.toJson<String>(status),
      'timestampMs': serializer.toJson<int>(timestampMs),
      'delivered': serializer.toJson<bool>(delivered),
      'attendanceDate': serializer.toJson<String>(attendanceDate),
    };
  }

  NotificationEventsTableData copyWith({
    int? rowId,
    int? attendanceId,
    String? subjectName,
    String? status,
    int? timestampMs,
    bool? delivered,
    String? attendanceDate,
  }) => NotificationEventsTableData(
    rowId: rowId ?? this.rowId,
    attendanceId: attendanceId ?? this.attendanceId,
    subjectName: subjectName ?? this.subjectName,
    status: status ?? this.status,
    timestampMs: timestampMs ?? this.timestampMs,
    delivered: delivered ?? this.delivered,
    attendanceDate: attendanceDate ?? this.attendanceDate,
  );
  NotificationEventsTableData copyWithCompanion(
    NotificationEventsTableCompanion data,
  ) {
    return NotificationEventsTableData(
      rowId: data.rowId.present ? data.rowId.value : this.rowId,
      attendanceId: data.attendanceId.present
          ? data.attendanceId.value
          : this.attendanceId,
      subjectName: data.subjectName.present
          ? data.subjectName.value
          : this.subjectName,
      status: data.status.present ? data.status.value : this.status,
      timestampMs: data.timestampMs.present
          ? data.timestampMs.value
          : this.timestampMs,
      delivered: data.delivered.present ? data.delivered.value : this.delivered,
      attendanceDate: data.attendanceDate.present
          ? data.attendanceDate.value
          : this.attendanceDate,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NotificationEventsTableData(')
          ..write('rowId: $rowId, ')
          ..write('attendanceId: $attendanceId, ')
          ..write('subjectName: $subjectName, ')
          ..write('status: $status, ')
          ..write('timestampMs: $timestampMs, ')
          ..write('delivered: $delivered, ')
          ..write('attendanceDate: $attendanceDate')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    rowId,
    attendanceId,
    subjectName,
    status,
    timestampMs,
    delivered,
    attendanceDate,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NotificationEventsTableData &&
          other.rowId == this.rowId &&
          other.attendanceId == this.attendanceId &&
          other.subjectName == this.subjectName &&
          other.status == this.status &&
          other.timestampMs == this.timestampMs &&
          other.delivered == this.delivered &&
          other.attendanceDate == this.attendanceDate);
}

class NotificationEventsTableCompanion
    extends UpdateCompanion<NotificationEventsTableData> {
  final Value<int> rowId;
  final Value<int> attendanceId;
  final Value<String> subjectName;
  final Value<String> status;
  final Value<int> timestampMs;
  final Value<bool> delivered;
  final Value<String> attendanceDate;
  const NotificationEventsTableCompanion({
    this.rowId = const Value.absent(),
    this.attendanceId = const Value.absent(),
    this.subjectName = const Value.absent(),
    this.status = const Value.absent(),
    this.timestampMs = const Value.absent(),
    this.delivered = const Value.absent(),
    this.attendanceDate = const Value.absent(),
  });
  NotificationEventsTableCompanion.insert({
    this.rowId = const Value.absent(),
    required int attendanceId,
    required String subjectName,
    required String status,
    required int timestampMs,
    required bool delivered,
    required String attendanceDate,
  }) : attendanceId = Value(attendanceId),
       subjectName = Value(subjectName),
       status = Value(status),
       timestampMs = Value(timestampMs),
       delivered = Value(delivered),
       attendanceDate = Value(attendanceDate);
  static Insertable<NotificationEventsTableData> custom({
    Expression<int>? rowId,
    Expression<int>? attendanceId,
    Expression<String>? subjectName,
    Expression<String>? status,
    Expression<int>? timestampMs,
    Expression<bool>? delivered,
    Expression<String>? attendanceDate,
  }) {
    return RawValuesInsertable({
      if (rowId != null) 'row_id': rowId,
      if (attendanceId != null) 'attendance_id': attendanceId,
      if (subjectName != null) 'subject_name': subjectName,
      if (status != null) 'status': status,
      if (timestampMs != null) 'timestamp_ms': timestampMs,
      if (delivered != null) 'delivered': delivered,
      if (attendanceDate != null) 'attendance_date': attendanceDate,
    });
  }

  NotificationEventsTableCompanion copyWith({
    Value<int>? rowId,
    Value<int>? attendanceId,
    Value<String>? subjectName,
    Value<String>? status,
    Value<int>? timestampMs,
    Value<bool>? delivered,
    Value<String>? attendanceDate,
  }) {
    return NotificationEventsTableCompanion(
      rowId: rowId ?? this.rowId,
      attendanceId: attendanceId ?? this.attendanceId,
      subjectName: subjectName ?? this.subjectName,
      status: status ?? this.status,
      timestampMs: timestampMs ?? this.timestampMs,
      delivered: delivered ?? this.delivered,
      attendanceDate: attendanceDate ?? this.attendanceDate,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (rowId.present) {
      map['row_id'] = Variable<int>(rowId.value);
    }
    if (attendanceId.present) {
      map['attendance_id'] = Variable<int>(attendanceId.value);
    }
    if (subjectName.present) {
      map['subject_name'] = Variable<String>(subjectName.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (timestampMs.present) {
      map['timestamp_ms'] = Variable<int>(timestampMs.value);
    }
    if (delivered.present) {
      map['delivered'] = Variable<bool>(delivered.value);
    }
    if (attendanceDate.present) {
      map['attendance_date'] = Variable<String>(attendanceDate.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NotificationEventsTableCompanion(')
          ..write('rowId: $rowId, ')
          ..write('attendanceId: $attendanceId, ')
          ..write('subjectName: $subjectName, ')
          ..write('status: $status, ')
          ..write('timestampMs: $timestampMs, ')
          ..write('delivered: $delivered, ')
          ..write('attendanceDate: $attendanceDate')
          ..write(')'))
        .toString();
  }
}

class $AppMetadataTableTable extends AppMetadataTable
    with TableInfo<$AppMetadataTableTable, AppMetadataTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppMetadataTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_metadata';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppMetadataTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AppMetadataTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppMetadataTableData(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppMetadataTableTable createAlias(String alias) {
    return $AppMetadataTableTable(attachedDatabase, alias);
  }
}

class AppMetadataTableData extends DataClass
    implements Insertable<AppMetadataTableData> {
  final String key;
  final String value;
  const AppMetadataTableData({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppMetadataTableCompanion toCompanion(bool nullToAbsent) {
    return AppMetadataTableCompanion(key: Value(key), value: Value(value));
  }

  factory AppMetadataTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppMetadataTableData(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  AppMetadataTableData copyWith({String? key, String? value}) =>
      AppMetadataTableData(key: key ?? this.key, value: value ?? this.value);
  AppMetadataTableData copyWithCompanion(AppMetadataTableCompanion data) {
    return AppMetadataTableData(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppMetadataTableData(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppMetadataTableData &&
          other.key == this.key &&
          other.value == this.value);
}

class AppMetadataTableCompanion extends UpdateCompanion<AppMetadataTableData> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppMetadataTableCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppMetadataTableCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppMetadataTableData> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppMetadataTableCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppMetadataTableCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppMetadataTableCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $AttendanceLogsTableTable attendanceLogsTable =
      $AttendanceLogsTableTable(this);
  late final $MonthlyStatsTableTable monthlyStatsTable =
      $MonthlyStatsTableTable(this);
  late final $WeeklyPeriodsTableTable weeklyPeriodsTable =
      $WeeklyPeriodsTableTable(this);
  late final $SeenAttendanceIdsTableTable seenAttendanceIdsTable =
      $SeenAttendanceIdsTableTable(this);
  late final $NotificationEventsTableTable notificationEventsTable =
      $NotificationEventsTableTable(this);
  late final $AppMetadataTableTable appMetadataTable = $AppMetadataTableTable(
    this,
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    attendanceLogsTable,
    monthlyStatsTable,
    weeklyPeriodsTable,
    seenAttendanceIdsTable,
    notificationEventsTable,
    appMetadataTable,
  ];
}

typedef $$AttendanceLogsTableTableCreateCompanionBuilder =
    AttendanceLogsTableCompanion Function({
      Value<int> id,
      Value<int?> subjectId,
      required String subjectName,
      required String facultyName,
      Value<String?> lectureNo,
      required String status,
      required String attendanceDate,
      Value<String?> createdAt,
      Value<String?> rollNo,
    });
typedef $$AttendanceLogsTableTableUpdateCompanionBuilder =
    AttendanceLogsTableCompanion Function({
      Value<int> id,
      Value<int?> subjectId,
      Value<String> subjectName,
      Value<String> facultyName,
      Value<String?> lectureNo,
      Value<String> status,
      Value<String> attendanceDate,
      Value<String?> createdAt,
      Value<String?> rollNo,
    });

class $$AttendanceLogsTableTableFilterComposer
    extends Composer<_$AppDatabase, $AttendanceLogsTableTable> {
  $$AttendanceLogsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get subjectId => $composableBuilder(
    column: $table.subjectId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subjectName => $composableBuilder(
    column: $table.subjectName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get facultyName => $composableBuilder(
    column: $table.facultyName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lectureNo => $composableBuilder(
    column: $table.lectureNo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get attendanceDate => $composableBuilder(
    column: $table.attendanceDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rollNo => $composableBuilder(
    column: $table.rollNo,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AttendanceLogsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $AttendanceLogsTableTable> {
  $$AttendanceLogsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get subjectId => $composableBuilder(
    column: $table.subjectId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subjectName => $composableBuilder(
    column: $table.subjectName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get facultyName => $composableBuilder(
    column: $table.facultyName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lectureNo => $composableBuilder(
    column: $table.lectureNo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get attendanceDate => $composableBuilder(
    column: $table.attendanceDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rollNo => $composableBuilder(
    column: $table.rollNo,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AttendanceLogsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $AttendanceLogsTableTable> {
  $$AttendanceLogsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get subjectId =>
      $composableBuilder(column: $table.subjectId, builder: (column) => column);

  GeneratedColumn<String> get subjectName => $composableBuilder(
    column: $table.subjectName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get facultyName => $composableBuilder(
    column: $table.facultyName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lectureNo =>
      $composableBuilder(column: $table.lectureNo, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get attendanceDate => $composableBuilder(
    column: $table.attendanceDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get rollNo =>
      $composableBuilder(column: $table.rollNo, builder: (column) => column);
}

class $$AttendanceLogsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AttendanceLogsTableTable,
          AttendanceLogsTableData,
          $$AttendanceLogsTableTableFilterComposer,
          $$AttendanceLogsTableTableOrderingComposer,
          $$AttendanceLogsTableTableAnnotationComposer,
          $$AttendanceLogsTableTableCreateCompanionBuilder,
          $$AttendanceLogsTableTableUpdateCompanionBuilder,
          (
            AttendanceLogsTableData,
            BaseReferences<
              _$AppDatabase,
              $AttendanceLogsTableTable,
              AttendanceLogsTableData
            >,
          ),
          AttendanceLogsTableData,
          PrefetchHooks Function()
        > {
  $$AttendanceLogsTableTableTableManager(
    _$AppDatabase db,
    $AttendanceLogsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AttendanceLogsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AttendanceLogsTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$AttendanceLogsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> subjectId = const Value.absent(),
                Value<String> subjectName = const Value.absent(),
                Value<String> facultyName = const Value.absent(),
                Value<String?> lectureNo = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> attendanceDate = const Value.absent(),
                Value<String?> createdAt = const Value.absent(),
                Value<String?> rollNo = const Value.absent(),
              }) => AttendanceLogsTableCompanion(
                id: id,
                subjectId: subjectId,
                subjectName: subjectName,
                facultyName: facultyName,
                lectureNo: lectureNo,
                status: status,
                attendanceDate: attendanceDate,
                createdAt: createdAt,
                rollNo: rollNo,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> subjectId = const Value.absent(),
                required String subjectName,
                required String facultyName,
                Value<String?> lectureNo = const Value.absent(),
                required String status,
                required String attendanceDate,
                Value<String?> createdAt = const Value.absent(),
                Value<String?> rollNo = const Value.absent(),
              }) => AttendanceLogsTableCompanion.insert(
                id: id,
                subjectId: subjectId,
                subjectName: subjectName,
                facultyName: facultyName,
                lectureNo: lectureNo,
                status: status,
                attendanceDate: attendanceDate,
                createdAt: createdAt,
                rollNo: rollNo,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $AttendanceLogsTableTable,
                    AttendanceLogsTableData
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AttendanceLogsTableTable,
                    AttendanceLogsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AttendanceLogsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AttendanceLogsTableTable,
      AttendanceLogsTableData,
      $$AttendanceLogsTableTableFilterComposer,
      $$AttendanceLogsTableTableOrderingComposer,
      $$AttendanceLogsTableTableAnnotationComposer,
      $$AttendanceLogsTableTableCreateCompanionBuilder,
      $$AttendanceLogsTableTableUpdateCompanionBuilder,
      (
        AttendanceLogsTableData,
        BaseReferences<
          _$AppDatabase,
          $AttendanceLogsTableTable,
          AttendanceLogsTableData
        >,
      ),
      AttendanceLogsTableData,
      PrefetchHooks Function()
    >;
typedef $$MonthlyStatsTableTableCreateCompanionBuilder =
    MonthlyStatsTableCompanion Function({
      required int year,
      required int monthNumber,
      required String monthLabel,
      required int present,
      required int total,
      required double percentage,
      Value<int> rowid,
    });
typedef $$MonthlyStatsTableTableUpdateCompanionBuilder =
    MonthlyStatsTableCompanion Function({
      Value<int> year,
      Value<int> monthNumber,
      Value<String> monthLabel,
      Value<int> present,
      Value<int> total,
      Value<double> percentage,
      Value<int> rowid,
    });

class $$MonthlyStatsTableTableFilterComposer
    extends Composer<_$AppDatabase, $MonthlyStatsTableTable> {
  $$MonthlyStatsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get monthNumber => $composableBuilder(
    column: $table.monthNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get monthLabel => $composableBuilder(
    column: $table.monthLabel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get present => $composableBuilder(
    column: $table.present,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get total => $composableBuilder(
    column: $table.total,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get percentage => $composableBuilder(
    column: $table.percentage,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MonthlyStatsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $MonthlyStatsTableTable> {
  $$MonthlyStatsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get monthNumber => $composableBuilder(
    column: $table.monthNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get monthLabel => $composableBuilder(
    column: $table.monthLabel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get present => $composableBuilder(
    column: $table.present,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get total => $composableBuilder(
    column: $table.total,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get percentage => $composableBuilder(
    column: $table.percentage,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MonthlyStatsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $MonthlyStatsTableTable> {
  $$MonthlyStatsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<int> get monthNumber => $composableBuilder(
    column: $table.monthNumber,
    builder: (column) => column,
  );

  GeneratedColumn<String> get monthLabel => $composableBuilder(
    column: $table.monthLabel,
    builder: (column) => column,
  );

  GeneratedColumn<int> get present =>
      $composableBuilder(column: $table.present, builder: (column) => column);

  GeneratedColumn<int> get total =>
      $composableBuilder(column: $table.total, builder: (column) => column);

  GeneratedColumn<double> get percentage => $composableBuilder(
    column: $table.percentage,
    builder: (column) => column,
  );
}

class $$MonthlyStatsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MonthlyStatsTableTable,
          MonthlyStatsTableData,
          $$MonthlyStatsTableTableFilterComposer,
          $$MonthlyStatsTableTableOrderingComposer,
          $$MonthlyStatsTableTableAnnotationComposer,
          $$MonthlyStatsTableTableCreateCompanionBuilder,
          $$MonthlyStatsTableTableUpdateCompanionBuilder,
          (
            MonthlyStatsTableData,
            BaseReferences<
              _$AppDatabase,
              $MonthlyStatsTableTable,
              MonthlyStatsTableData
            >,
          ),
          MonthlyStatsTableData,
          PrefetchHooks Function()
        > {
  $$MonthlyStatsTableTableTableManager(
    _$AppDatabase db,
    $MonthlyStatsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MonthlyStatsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MonthlyStatsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MonthlyStatsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> year = const Value.absent(),
                Value<int> monthNumber = const Value.absent(),
                Value<String> monthLabel = const Value.absent(),
                Value<int> present = const Value.absent(),
                Value<int> total = const Value.absent(),
                Value<double> percentage = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MonthlyStatsTableCompanion(
                year: year,
                monthNumber: monthNumber,
                monthLabel: monthLabel,
                present: present,
                total: total,
                percentage: percentage,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int year,
                required int monthNumber,
                required String monthLabel,
                required int present,
                required int total,
                required double percentage,
                Value<int> rowid = const Value.absent(),
              }) => MonthlyStatsTableCompanion.insert(
                year: year,
                monthNumber: monthNumber,
                monthLabel: monthLabel,
                present: present,
                total: total,
                percentage: percentage,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MonthlyStatsTableTable, MonthlyStatsTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $MonthlyStatsTableTable,
                    MonthlyStatsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MonthlyStatsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MonthlyStatsTableTable,
      MonthlyStatsTableData,
      $$MonthlyStatsTableTableFilterComposer,
      $$MonthlyStatsTableTableOrderingComposer,
      $$MonthlyStatsTableTableAnnotationComposer,
      $$MonthlyStatsTableTableCreateCompanionBuilder,
      $$MonthlyStatsTableTableUpdateCompanionBuilder,
      (
        MonthlyStatsTableData,
        BaseReferences<
          _$AppDatabase,
          $MonthlyStatsTableTable,
          MonthlyStatsTableData
        >,
      ),
      MonthlyStatsTableData,
      PrefetchHooks Function()
    >;
typedef $$WeeklyPeriodsTableTableCreateCompanionBuilder =
    WeeklyPeriodsTableCompanion Function({
      required int routineId,
      required String periodDate,
      required String dayName,
      Value<int?> subjectId,
      required String subjectName,
      required String startTime,
      required String endTime,
      required String roomNo,
      required String status,
      required String teacherName,
      Value<int> rowid,
    });
typedef $$WeeklyPeriodsTableTableUpdateCompanionBuilder =
    WeeklyPeriodsTableCompanion Function({
      Value<int> routineId,
      Value<String> periodDate,
      Value<String> dayName,
      Value<int?> subjectId,
      Value<String> subjectName,
      Value<String> startTime,
      Value<String> endTime,
      Value<String> roomNo,
      Value<String> status,
      Value<String> teacherName,
      Value<int> rowid,
    });

class $$WeeklyPeriodsTableTableFilterComposer
    extends Composer<_$AppDatabase, $WeeklyPeriodsTableTable> {
  $$WeeklyPeriodsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get routineId => $composableBuilder(
    column: $table.routineId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get periodDate => $composableBuilder(
    column: $table.periodDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dayName => $composableBuilder(
    column: $table.dayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get subjectId => $composableBuilder(
    column: $table.subjectId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subjectName => $composableBuilder(
    column: $table.subjectName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get roomNo => $composableBuilder(
    column: $table.roomNo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get teacherName => $composableBuilder(
    column: $table.teacherName,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WeeklyPeriodsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $WeeklyPeriodsTableTable> {
  $$WeeklyPeriodsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get routineId => $composableBuilder(
    column: $table.routineId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get periodDate => $composableBuilder(
    column: $table.periodDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dayName => $composableBuilder(
    column: $table.dayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get subjectId => $composableBuilder(
    column: $table.subjectId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subjectName => $composableBuilder(
    column: $table.subjectName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get roomNo => $composableBuilder(
    column: $table.roomNo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get teacherName => $composableBuilder(
    column: $table.teacherName,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WeeklyPeriodsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $WeeklyPeriodsTableTable> {
  $$WeeklyPeriodsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get routineId =>
      $composableBuilder(column: $table.routineId, builder: (column) => column);

  GeneratedColumn<String> get periodDate => $composableBuilder(
    column: $table.periodDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dayName =>
      $composableBuilder(column: $table.dayName, builder: (column) => column);

  GeneratedColumn<int> get subjectId =>
      $composableBuilder(column: $table.subjectId, builder: (column) => column);

  GeneratedColumn<String> get subjectName => $composableBuilder(
    column: $table.subjectName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<String> get endTime =>
      $composableBuilder(column: $table.endTime, builder: (column) => column);

  GeneratedColumn<String> get roomNo =>
      $composableBuilder(column: $table.roomNo, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get teacherName => $composableBuilder(
    column: $table.teacherName,
    builder: (column) => column,
  );
}

class $$WeeklyPeriodsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WeeklyPeriodsTableTable,
          WeeklyPeriodsTableData,
          $$WeeklyPeriodsTableTableFilterComposer,
          $$WeeklyPeriodsTableTableOrderingComposer,
          $$WeeklyPeriodsTableTableAnnotationComposer,
          $$WeeklyPeriodsTableTableCreateCompanionBuilder,
          $$WeeklyPeriodsTableTableUpdateCompanionBuilder,
          (
            WeeklyPeriodsTableData,
            BaseReferences<
              _$AppDatabase,
              $WeeklyPeriodsTableTable,
              WeeklyPeriodsTableData
            >,
          ),
          WeeklyPeriodsTableData,
          PrefetchHooks Function()
        > {
  $$WeeklyPeriodsTableTableTableManager(
    _$AppDatabase db,
    $WeeklyPeriodsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WeeklyPeriodsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WeeklyPeriodsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WeeklyPeriodsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> routineId = const Value.absent(),
                Value<String> periodDate = const Value.absent(),
                Value<String> dayName = const Value.absent(),
                Value<int?> subjectId = const Value.absent(),
                Value<String> subjectName = const Value.absent(),
                Value<String> startTime = const Value.absent(),
                Value<String> endTime = const Value.absent(),
                Value<String> roomNo = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> teacherName = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WeeklyPeriodsTableCompanion(
                routineId: routineId,
                periodDate: periodDate,
                dayName: dayName,
                subjectId: subjectId,
                subjectName: subjectName,
                startTime: startTime,
                endTime: endTime,
                roomNo: roomNo,
                status: status,
                teacherName: teacherName,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int routineId,
                required String periodDate,
                required String dayName,
                Value<int?> subjectId = const Value.absent(),
                required String subjectName,
                required String startTime,
                required String endTime,
                required String roomNo,
                required String status,
                required String teacherName,
                Value<int> rowid = const Value.absent(),
              }) => WeeklyPeriodsTableCompanion.insert(
                routineId: routineId,
                periodDate: periodDate,
                dayName: dayName,
                subjectId: subjectId,
                subjectName: subjectName,
                startTime: startTime,
                endTime: endTime,
                roomNo: roomNo,
                status: status,
                teacherName: teacherName,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WeeklyPeriodsTableTable, WeeklyPeriodsTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $WeeklyPeriodsTableTable,
                    WeeklyPeriodsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WeeklyPeriodsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WeeklyPeriodsTableTable,
      WeeklyPeriodsTableData,
      $$WeeklyPeriodsTableTableFilterComposer,
      $$WeeklyPeriodsTableTableOrderingComposer,
      $$WeeklyPeriodsTableTableAnnotationComposer,
      $$WeeklyPeriodsTableTableCreateCompanionBuilder,
      $$WeeklyPeriodsTableTableUpdateCompanionBuilder,
      (
        WeeklyPeriodsTableData,
        BaseReferences<
          _$AppDatabase,
          $WeeklyPeriodsTableTable,
          WeeklyPeriodsTableData
        >,
      ),
      WeeklyPeriodsTableData,
      PrefetchHooks Function()
    >;
typedef $$SeenAttendanceIdsTableTableCreateCompanionBuilder =
    SeenAttendanceIdsTableCompanion Function({
      required String keyId,
      required int recordedAtMs,
      Value<bool> isDelivered,
      Value<int> rowid,
    });
typedef $$SeenAttendanceIdsTableTableUpdateCompanionBuilder =
    SeenAttendanceIdsTableCompanion Function({
      Value<String> keyId,
      Value<int> recordedAtMs,
      Value<bool> isDelivered,
      Value<int> rowid,
    });

class $$SeenAttendanceIdsTableTableFilterComposer
    extends Composer<_$AppDatabase, $SeenAttendanceIdsTableTable> {
  $$SeenAttendanceIdsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get keyId => $composableBuilder(
    column: $table.keyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get recordedAtMs => $composableBuilder(
    column: $table.recordedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDelivered => $composableBuilder(
    column: $table.isDelivered,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SeenAttendanceIdsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $SeenAttendanceIdsTableTable> {
  $$SeenAttendanceIdsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get keyId => $composableBuilder(
    column: $table.keyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get recordedAtMs => $composableBuilder(
    column: $table.recordedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDelivered => $composableBuilder(
    column: $table.isDelivered,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SeenAttendanceIdsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $SeenAttendanceIdsTableTable> {
  $$SeenAttendanceIdsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get keyId =>
      $composableBuilder(column: $table.keyId, builder: (column) => column);

  GeneratedColumn<int> get recordedAtMs => $composableBuilder(
    column: $table.recordedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isDelivered => $composableBuilder(
    column: $table.isDelivered,
    builder: (column) => column,
  );
}

class $$SeenAttendanceIdsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SeenAttendanceIdsTableTable,
          SeenAttendanceIdsTableData,
          $$SeenAttendanceIdsTableTableFilterComposer,
          $$SeenAttendanceIdsTableTableOrderingComposer,
          $$SeenAttendanceIdsTableTableAnnotationComposer,
          $$SeenAttendanceIdsTableTableCreateCompanionBuilder,
          $$SeenAttendanceIdsTableTableUpdateCompanionBuilder,
          (
            SeenAttendanceIdsTableData,
            BaseReferences<
              _$AppDatabase,
              $SeenAttendanceIdsTableTable,
              SeenAttendanceIdsTableData
            >,
          ),
          SeenAttendanceIdsTableData,
          PrefetchHooks Function()
        > {
  $$SeenAttendanceIdsTableTableTableManager(
    _$AppDatabase db,
    $SeenAttendanceIdsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SeenAttendanceIdsTableTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$SeenAttendanceIdsTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$SeenAttendanceIdsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> keyId = const Value.absent(),
                Value<int> recordedAtMs = const Value.absent(),
                Value<bool> isDelivered = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SeenAttendanceIdsTableCompanion(
                keyId: keyId,
                recordedAtMs: recordedAtMs,
                isDelivered: isDelivered,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String keyId,
                required int recordedAtMs,
                Value<bool> isDelivered = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SeenAttendanceIdsTableCompanion.insert(
                keyId: keyId,
                recordedAtMs: recordedAtMs,
                isDelivered: isDelivered,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $SeenAttendanceIdsTableTable,
                    SeenAttendanceIdsTableData
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SeenAttendanceIdsTableTable,
                    SeenAttendanceIdsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SeenAttendanceIdsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SeenAttendanceIdsTableTable,
      SeenAttendanceIdsTableData,
      $$SeenAttendanceIdsTableTableFilterComposer,
      $$SeenAttendanceIdsTableTableOrderingComposer,
      $$SeenAttendanceIdsTableTableAnnotationComposer,
      $$SeenAttendanceIdsTableTableCreateCompanionBuilder,
      $$SeenAttendanceIdsTableTableUpdateCompanionBuilder,
      (
        SeenAttendanceIdsTableData,
        BaseReferences<
          _$AppDatabase,
          $SeenAttendanceIdsTableTable,
          SeenAttendanceIdsTableData
        >,
      ),
      SeenAttendanceIdsTableData,
      PrefetchHooks Function()
    >;
typedef $$NotificationEventsTableTableCreateCompanionBuilder =
    NotificationEventsTableCompanion Function({
      Value<int> rowId,
      required int attendanceId,
      required String subjectName,
      required String status,
      required int timestampMs,
      required bool delivered,
      required String attendanceDate,
    });
typedef $$NotificationEventsTableTableUpdateCompanionBuilder =
    NotificationEventsTableCompanion Function({
      Value<int> rowId,
      Value<int> attendanceId,
      Value<String> subjectName,
      Value<String> status,
      Value<int> timestampMs,
      Value<bool> delivered,
      Value<String> attendanceDate,
    });

class $$NotificationEventsTableTableFilterComposer
    extends Composer<_$AppDatabase, $NotificationEventsTableTable> {
  $$NotificationEventsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get rowId => $composableBuilder(
    column: $table.rowId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attendanceId => $composableBuilder(
    column: $table.attendanceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subjectName => $composableBuilder(
    column: $table.subjectName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timestampMs => $composableBuilder(
    column: $table.timestampMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get delivered => $composableBuilder(
    column: $table.delivered,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get attendanceDate => $composableBuilder(
    column: $table.attendanceDate,
    builder: (column) => ColumnFilters(column),
  );
}

class $$NotificationEventsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $NotificationEventsTableTable> {
  $$NotificationEventsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get rowId => $composableBuilder(
    column: $table.rowId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attendanceId => $composableBuilder(
    column: $table.attendanceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subjectName => $composableBuilder(
    column: $table.subjectName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timestampMs => $composableBuilder(
    column: $table.timestampMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get delivered => $composableBuilder(
    column: $table.delivered,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get attendanceDate => $composableBuilder(
    column: $table.attendanceDate,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NotificationEventsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $NotificationEventsTableTable> {
  $$NotificationEventsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get rowId =>
      $composableBuilder(column: $table.rowId, builder: (column) => column);

  GeneratedColumn<int> get attendanceId => $composableBuilder(
    column: $table.attendanceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get subjectName => $composableBuilder(
    column: $table.subjectName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get timestampMs => $composableBuilder(
    column: $table.timestampMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get delivered =>
      $composableBuilder(column: $table.delivered, builder: (column) => column);

  GeneratedColumn<String> get attendanceDate => $composableBuilder(
    column: $table.attendanceDate,
    builder: (column) => column,
  );
}

class $$NotificationEventsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NotificationEventsTableTable,
          NotificationEventsTableData,
          $$NotificationEventsTableTableFilterComposer,
          $$NotificationEventsTableTableOrderingComposer,
          $$NotificationEventsTableTableAnnotationComposer,
          $$NotificationEventsTableTableCreateCompanionBuilder,
          $$NotificationEventsTableTableUpdateCompanionBuilder,
          (
            NotificationEventsTableData,
            BaseReferences<
              _$AppDatabase,
              $NotificationEventsTableTable,
              NotificationEventsTableData
            >,
          ),
          NotificationEventsTableData,
          PrefetchHooks Function()
        > {
  $$NotificationEventsTableTableTableManager(
    _$AppDatabase db,
    $NotificationEventsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NotificationEventsTableTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$NotificationEventsTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$NotificationEventsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> rowId = const Value.absent(),
                Value<int> attendanceId = const Value.absent(),
                Value<String> subjectName = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> timestampMs = const Value.absent(),
                Value<bool> delivered = const Value.absent(),
                Value<String> attendanceDate = const Value.absent(),
              }) => NotificationEventsTableCompanion(
                rowId: rowId,
                attendanceId: attendanceId,
                subjectName: subjectName,
                status: status,
                timestampMs: timestampMs,
                delivered: delivered,
                attendanceDate: attendanceDate,
              ),
          createCompanionCallback:
              ({
                Value<int> rowId = const Value.absent(),
                required int attendanceId,
                required String subjectName,
                required String status,
                required int timestampMs,
                required bool delivered,
                required String attendanceDate,
              }) => NotificationEventsTableCompanion.insert(
                rowId: rowId,
                attendanceId: attendanceId,
                subjectName: subjectName,
                status: status,
                timestampMs: timestampMs,
                delivered: delivered,
                attendanceDate: attendanceDate,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $NotificationEventsTableTable,
                    NotificationEventsTableData
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $NotificationEventsTableTable,
                    NotificationEventsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$NotificationEventsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NotificationEventsTableTable,
      NotificationEventsTableData,
      $$NotificationEventsTableTableFilterComposer,
      $$NotificationEventsTableTableOrderingComposer,
      $$NotificationEventsTableTableAnnotationComposer,
      $$NotificationEventsTableTableCreateCompanionBuilder,
      $$NotificationEventsTableTableUpdateCompanionBuilder,
      (
        NotificationEventsTableData,
        BaseReferences<
          _$AppDatabase,
          $NotificationEventsTableTable,
          NotificationEventsTableData
        >,
      ),
      NotificationEventsTableData,
      PrefetchHooks Function()
    >;
typedef $$AppMetadataTableTableCreateCompanionBuilder =
    AppMetadataTableCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppMetadataTableTableUpdateCompanionBuilder =
    AppMetadataTableCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppMetadataTableTableFilterComposer
    extends Composer<_$AppDatabase, $AppMetadataTableTable> {
  $$AppMetadataTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppMetadataTableTableOrderingComposer
    extends Composer<_$AppDatabase, $AppMetadataTableTable> {
  $$AppMetadataTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppMetadataTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppMetadataTableTable> {
  $$AppMetadataTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$AppMetadataTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppMetadataTableTable,
          AppMetadataTableData,
          $$AppMetadataTableTableFilterComposer,
          $$AppMetadataTableTableOrderingComposer,
          $$AppMetadataTableTableAnnotationComposer,
          $$AppMetadataTableTableCreateCompanionBuilder,
          $$AppMetadataTableTableUpdateCompanionBuilder,
          (
            AppMetadataTableData,
            BaseReferences<
              _$AppDatabase,
              $AppMetadataTableTable,
              AppMetadataTableData
            >,
          ),
          AppMetadataTableData,
          PrefetchHooks Function()
        > {
  $$AppMetadataTableTableTableManager(
    _$AppDatabase db,
    $AppMetadataTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppMetadataTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppMetadataTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppMetadataTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => AppMetadataTableCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppMetadataTableCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppMetadataTableTable, AppMetadataTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $AppMetadataTableTable,
                    AppMetadataTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppMetadataTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppMetadataTableTable,
      AppMetadataTableData,
      $$AppMetadataTableTableFilterComposer,
      $$AppMetadataTableTableOrderingComposer,
      $$AppMetadataTableTableAnnotationComposer,
      $$AppMetadataTableTableCreateCompanionBuilder,
      $$AppMetadataTableTableUpdateCompanionBuilder,
      (
        AppMetadataTableData,
        BaseReferences<
          _$AppDatabase,
          $AppMetadataTableTable,
          AppMetadataTableData
        >,
      ),
      AppMetadataTableData,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$AttendanceLogsTableTableTableManager get attendanceLogsTable =>
      $$AttendanceLogsTableTableTableManager(_db, _db.attendanceLogsTable);
  $$MonthlyStatsTableTableTableManager get monthlyStatsTable =>
      $$MonthlyStatsTableTableTableManager(_db, _db.monthlyStatsTable);
  $$WeeklyPeriodsTableTableTableManager get weeklyPeriodsTable =>
      $$WeeklyPeriodsTableTableTableManager(_db, _db.weeklyPeriodsTable);
  $$SeenAttendanceIdsTableTableTableManager get seenAttendanceIdsTable =>
      $$SeenAttendanceIdsTableTableTableManager(
        _db,
        _db.seenAttendanceIdsTable,
      );
  $$NotificationEventsTableTableTableManager get notificationEventsTable =>
      $$NotificationEventsTableTableTableManager(
        _db,
        _db.notificationEventsTable,
      );
  $$AppMetadataTableTableTableManager get appMetadataTable =>
      $$AppMetadataTableTableTableManager(_db, _db.appMetadataTable);
}
