import '../models/attendance_models.dart';

/// Pure attendance change detector enforcing same-day IST checks, monotonic ID guard,
/// and composite signature deduplication.
abstract final class AttendanceChangeDetector {
  static const Duration istOffset = Duration(hours: 5, minutes: 30);

  static String toIstDateString(DateTime utcTime) {
    final ist = utcTime.toUtc().add(istOffset);
    final y = ist.year.toString().padLeft(4, '0');
    final m = ist.month.toString().padLeft(2, '0');
    final d = ist.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static bool isTodayRecord(String? dateStr, {DateTime? referenceUtc}) {
    if (dateStr == null || dateStr.trim().isEmpty) return false;
    final clean = dateStr.trim();
    final todayIst = toIstDateString(referenceUtc ?? DateTime.now().toUtc());

    // Handle full ISO-8601 timestamps with explicit timezone (Z or +/-HH:MM) via UTC -> IST conversion.
    if (clean.contains('T') && RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false).hasMatch(clean)) {
      final parsed = DateTime.tryParse(clean);
      if (parsed != null) {
        return toIstDateString(parsed.toUtc()) == todayIst;
      }
    }

    // Handle DD/MM/YYYY or DD-MM-YYYY formats defensively.
    final dmy = RegExp(r'^(\d{2})[/-](\d{2})[/-](\d{4})$').firstMatch(clean);
    if (dmy != null) {
      return '${dmy.group(3)}-${dmy.group(2)}-${dmy.group(1)}' == todayIst;
    }

    if (clean.length < 10) return false;
    final datePart = clean.substring(0, 10);
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(datePart)) return false;
    return datePart == todayIst;
  }

  static bool isEligibleRecord(AttendanceRecord item, {DateTime? referenceUtc}) {
    final dateBlank = item.attendanceDate.trim().isEmpty;
    final createdBlank = (item.createdAt ?? '').trim().isEmpty;
    if (dateBlank && createdBlank) return true;
    return isTodayRecord(item.attendanceDate, referenceUtc: referenceUtc) ||
        isTodayRecord(item.createdAt, referenceUtc: referenceUtc);
  }

  static List<MarkedAttendanceEvent> detectNewMarks({
    required List<AttendanceRecord> logs,
    required Set<String> seenIds,
    required bool isFirstBootstrap,
    int lastSeenId = 0,
    bool enforceDateFilter = true,
    DateTime? referenceUtc,
  }) {
    if (logs.isEmpty || isFirstBootstrap) return const [];

    final events = <MarkedAttendanceEvent>[];
    final batchSeen = <String>{};
    for (final item in logs) {
      if (item.id <= 0) continue;
      if (enforceDateFilter && !isEligibleRecord(item, referenceUtc: referenceUtc)) continue;
      if (lastSeenId > 0 && item.id <= lastSeenId) continue;

      final idKey = item.id.toString();
      if (seenIds.contains(idKey) ||
          seenIds.contains(item.signature) ||
          batchSeen.contains(idKey) ||
          batchSeen.contains(item.signature)) {
        continue;
      }
      if (!item.isPresent && !item.isAbsent) continue;

      batchSeen.add(idKey);
      batchSeen.add(item.signature);
      final lecture = (item.lectureNo ?? '').trim();
      events.add(
        MarkedAttendanceEvent(
          attendanceId: item.id,
          subjectName: item.subjectName.isNotEmpty ? item.subjectName : 'Unknown subject',
          facultyName: item.facultyName,
          lectureDetails: lecture.isNotEmpty ? 'Lecture #$lecture' : '',
          isPresent: item.isPresent,
          attendanceDate: item.attendanceDate,
          subjectId: item.subjectId,
        ),
      );
    }

    events.sort((a, b) => a.attendanceId.compareTo(b.attendanceId));
    return events;
  }
}
