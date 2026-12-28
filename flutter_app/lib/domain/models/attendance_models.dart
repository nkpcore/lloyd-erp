enum AttendanceHealth {
  healthy,
  borderline,
  critical,
  unrecorded;

  static AttendanceHealth fromPercentage(
    AttendancePercentage percentage, {
    double borderlineThreshold = 70.0,
    double healthyThreshold = 75.0,
  }) {
    final value = percentage.numericValue;
    if (value == null) return AttendanceHealth.unrecorded;
    if (value >= healthyThreshold) return AttendanceHealth.healthy;
    if (value >= borderlineThreshold) return AttendanceHealth.borderline;
    return AttendanceHealth.critical;
  }
}

sealed class AttendancePercentage {
  const AttendancePercentage();

  double? get numericValue;
  String get displayValue;

  static AttendancePercentage of(int present, int total) {
    if (total <= 0) return const NoAttendanceData();
    final clampedPresent = present.clamp(0, total);
    return AttendancePercentageValue((clampedPresent * 100.0) / total);
  }
}

final class AttendancePercentageValue extends AttendancePercentage {
  const AttendancePercentageValue(this.percentage);

  final double percentage;

  @override
  double get numericValue => percentage;

  @override
  String get displayValue => '${percentage.toStringAsFixed(1)}%';

  @override
  bool operator ==(Object other) =>
      other is AttendancePercentageValue && (other.percentage - percentage).abs() < 1e-9;

  @override
  int get hashCode => percentage.hashCode;
}

final class NoAttendanceData extends AttendancePercentage {
  const NoAttendanceData();

  @override
  double? get numericValue => null;

  @override
  String get displayValue => '--.-%';

  @override
  bool operator ==(Object other) => other is NoAttendanceData;

  @override
  int get hashCode => 0;
}

class TargetThreshold {
  const TargetThreshold({
    required this.targetPercentage,
    required this.classesNeededToReach,
    required this.canBunkWhileMaintaining,
  });

  final int targetPercentage;
  final int classesNeededToReach;
  final int canBunkWhileMaintaining;
}

class AttendanceRecord {
  const AttendanceRecord({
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

  final int id;
  final int? subjectId;
  final String subjectName;
  final String facultyName;
  final String? lectureNo;
  final String status;
  final String attendanceDate;
  final String? createdAt;
  final String? rollNo;

  bool get isPresent => status.trim().toLowerCase() == 'present';
  bool get isAbsent => status.trim().toLowerCase() == 'absent';
  bool get isExcusedOrOther => !isPresent && !isAbsent && status.trim().isNotEmpty;

  String get normalizedStatusLabel {
    final s = status.trim().toLowerCase();
    return switch (s) {
      'present' || 'p' => 'Present',
      'absent' || 'a' => 'Absent',
      'od' || 'on duty' || 'duty' => 'On duty',
      'ml' || 'medical' || 'medical leave' => 'Medical',
      'leave' || 'l' || 'cl' => 'Leave',
      'late' => 'Late',
      'excused' => 'Excused',
      'cancelled' || 'canceled' => 'Cancelled',
      '' => 'Unknown',
      _ => '${status.trim()[0].toUpperCase()}${status.trim().substring(1)}',
    };
  }

  String get signature =>
      '${id}_${attendanceDate.trim()}_${(lectureNo ?? '').trim()}_${status.trim()}';
}

class MonthlySummary {
  const MonthlySummary({
    required this.year,
    required this.monthNumber,
    required this.monthLabel,
    required this.present,
    required this.total,
    required this.percentage,
  });

  final int year;
  final int monthNumber;
  final String monthLabel;
  final int present;
  final int total;
  final double percentage;
}

class WeeklyPeriod {
  const WeeklyPeriod({
    required this.routineId,
    this.subjectId,
    required this.subjectName,
    required this.startTime,
    required this.endTime,
    required this.roomNo,
    required this.status,
    required this.teacherName,
    required this.date,
    required this.day,
    this.teacherId,
    this.teacherPhotoUrl = '',
  });

  final int routineId;
  final int? subjectId;
  final String subjectName;
  final String startTime;
  final String endTime;
  final String roomNo;
  final String status;
  final String teacherName;
  final String date;
  final String day;
  final int? teacherId;
  final String teacherPhotoUrl;
}

class SubjectAttendance {
  const SubjectAttendance({
    required this.subjectCode,
    required this.subjectName,
    required this.presentCount,
    required this.totalClasses,
    required this.absentCount,
    required this.percentage,
    required this.health,
    this.teacherName = '',
    this.thresholds = const {},
  });

  final int subjectCode;
  final String subjectName;
  final int presentCount;
  final int totalClasses;
  final int absentCount;
  final AttendancePercentage percentage;
  final AttendanceHealth health;
  final String teacherName;
  final Map<int, TargetThreshold> thresholds;
}

class OverallAttendance {
  const OverallAttendance({
    required this.studentName,
    required this.rollNumber,
    required this.studentId,
    required this.section,
    required this.totalPresent,
    required this.totalClasses,
    required this.totalAbsent,
    required this.percentage,
    required this.health,
    required this.subjects,
    required this.thresholds,
    required this.lastUpdatedMillis,
    this.isHistoryComplete = true,
    this.totalItemsFromServer,
  });

  final String studentName;
  final String rollNumber;
  final int studentId;
  final String section;
  final int totalPresent;
  final int totalClasses;
  final int totalAbsent;
  final AttendancePercentage percentage;
  final AttendanceHealth health;
  final List<SubjectAttendance> subjects;
  final Map<int, TargetThreshold> thresholds;
  final int lastUpdatedMillis;
  final bool isHistoryComplete;
  final int? totalItemsFromServer;

  List<SubjectAttendance> atRiskSubjects(int targetGoal) {
    final g = targetGoal.clamp(0, 100).toDouble();
    return subjects.where((s) {
      final v = s.percentage.numericValue;
      return v != null && v < g;
    }).toList();
  }

  List<SubjectAttendance> safeSubjects(int targetGoal) {
    final g = targetGoal.clamp(0, 100).toDouble();
    return subjects.where((s) {
      final v = s.percentage.numericValue;
      return v != null && v >= g;
    }).toList();
  }

  static const OverallAttendance empty = OverallAttendance(
    studentName: '',
    rollNumber: '',
    studentId: 0,
    section: '',
    totalPresent: 0,
    totalClasses: 0,
    totalAbsent: 0,
    percentage: NoAttendanceData(),
    health: AttendanceHealth.unrecorded,
    subjects: [],
    thresholds: {},
    lastUpdatedMillis: 0,
  );
}

enum DayAttendanceStatus { present, absent, mixed, noLectures }

class DayCalendarSummary {
  const DayCalendarSummary({
    required this.dateKey,
    required this.presentCount,
    required this.absentCount,
    required this.totalCount,
  });

  final String dateKey;
  final int presentCount;
  final int absentCount;
  final int totalCount;

  DayAttendanceStatus get status {
    if (totalCount <= 0) return DayAttendanceStatus.noLectures;
    if (presentCount > 0 && absentCount == 0) return DayAttendanceStatus.present;
    if (absentCount > 0 && presentCount == 0) return DayAttendanceStatus.absent;
    return DayAttendanceStatus.mixed;
  }

  double? get attendanceRate {
    final counted = presentCount + absentCount;
    if (counted <= 0) return null;
    return (presentCount * 100.0) / counted;
  }
}

class MarkedAttendanceEvent {
  const MarkedAttendanceEvent({
    required this.attendanceId,
    required this.subjectName,
    required this.facultyName,
    required this.lectureDetails,
    required this.isPresent,
    required this.attendanceDate,
    this.subjectId,
  });

  final int attendanceId;
  final String subjectName;
  final String facultyName;
  final String lectureDetails;
  final bool isPresent;
  final String attendanceDate;
  final int? subjectId;
}

class ReconciliationReport {
  const ReconciliationReport({
    required this.monthlyPresent,
    required this.monthlyTotal,
    required this.logsPresent,
    required this.logsTotal,
    this.otherStatusCount = 0,
    this.duplicateIdsIgnored = 0,
  });

  final int monthlyPresent;
  final int monthlyTotal;
  final int logsPresent;
  final int logsTotal;
  final int otherStatusCount;
  final int duplicateIdsIgnored;

  int get presentDelta => monthlyPresent - logsPresent;
  int get totalDelta => monthlyTotal - logsTotal;
  bool get hasDiscrepancy => presentDelta != 0 || totalDelta != 0;
  bool get isExactMatch => !hasDiscrepancy && duplicateIdsIgnored == 0;
  bool get isUnrecorded => monthlyTotal == 0 && logsTotal == 0;

  String get summary {
    if (isUnrecorded) return 'No attendance records synced yet.';
    if (isExactMatch && otherStatusCount == 0) {
      return 'Monthly summary matches daily logs ($logsPresent/$logsTotal).';
    }
    final parts = <String>[];
    if (hasDiscrepancy) {
      parts.add('Monthly ($monthlyPresent/$monthlyTotal) differs from logs ($logsPresent/$logsTotal)');
    } else {
      parts.add('Totals match ($logsPresent/$logsTotal)');
    }
    if (otherStatusCount > 0) parts.add('$otherStatusCount non-standard mark(s)');
    if (duplicateIdsIgnored > 0) parts.add('$duplicateIdsIgnored duplicate row(s) ignored');
    return '${parts.join(' · ')}.';
  }
}

class UserProfileInfo {
  const UserProfileInfo({
    this.studentId = 0,
    this.name = '',
    this.admissionNo = '',
    this.registrationNo = '',
    this.email = '',
    this.course = '',
    this.branch = '',
    this.semester = '',
    this.section = '',
    this.rollNo = '',
    this.phone = '',
    this.gender = '',
    this.bloodGroup = '',
    this.dob = '',
    this.role = '',
    this.classId,
    this.sectionId,
    this.photoUrl = '',
  });

  final int studentId;
  final String name;
  final String admissionNo;
  final String registrationNo;
  final String email;
  final String course;
  final String branch;
  final String semester;
  final String section;
  final String rollNo;
  final String phone;
  final String gender;
  final String bloodGroup;
  final String dob;
  final String role;
  final int? classId;
  final int? sectionId;
  final String photoUrl;

  UserProfileInfo mergeFallback(UserProfileInfo fallback) {
    String pick(String a, String b) => a.trim().isNotEmpty ? a.trim() : b.trim();
    return UserProfileInfo(
      studentId: studentId > 0 ? studentId : fallback.studentId,
      name: pick(name, fallback.name),
      admissionNo: pick(admissionNo, fallback.admissionNo),
      registrationNo: pick(registrationNo, fallback.registrationNo),
      email: pick(email, fallback.email),
      course: pick(course, fallback.course),
      branch: pick(branch, fallback.branch),
      semester: pick(semester, fallback.semester),
      section: pick(section, fallback.section),
      rollNo: pick(rollNo, fallback.rollNo),
      phone: pick(phone, fallback.phone),
      gender: pick(gender, fallback.gender),
      bloodGroup: pick(bloodGroup, fallback.bloodGroup),
      dob: pick(dob, fallback.dob),
      role: pick(role, fallback.role),
      classId: classId ?? fallback.classId,
      sectionId: sectionId ?? fallback.sectionId,
      photoUrl: pick(photoUrl, fallback.photoUrl),
    );
  }
}

class InternetCredentials {
  const InternetCredentials({
    required this.username,
    required this.password,
    this.studentId,
    this.admissionNo,
  });

  final String username;
  final String password;
  final int? studentId;
  final String? admissionNo;
}
