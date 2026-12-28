import 'dart:io';

import 'package:share_plus/share_plus.dart';

import '../../domain/models/attendance_models.dart';
import '../../domain/use_cases/bunk_advisor.dart';

/// Academic report export — strictly zero developer branding (AGENTS.md §2).
abstract final class ReportExportService {
  /// Neutralizes spreadsheet formula injection (=, +, -, @, tab, CR) before CSV quoting.
  static String neutralizeCsvCell(String raw) {
    final trimmed = raw.replaceAll('\r', ' ').replaceAll('\n', ' ');
    final needsPrefix = raw.isNotEmpty &&
        RegExp(r'^[=+\-@\t\r]').hasMatch(raw);
    final safe = needsPrefix ? "'$trimmed" : trimmed;
    return '"${safe.replaceAll('"', '""')}"';
  }

  static String buildPlainTextReport(
    OverallAttendance overall, {
    int targetGoal = 75,
    ReconciliationReport? reconciliation,
  }) {
    final safeGoal = targetGoal.clamp(0, 100);
    final buf = StringBuffer();
    buf.writeln('Academic Attendance Report');
    if (overall.studentName.isNotEmpty) buf.writeln('Student: ${overall.studentName}');
    if (overall.rollNumber.isNotEmpty) buf.writeln('Roll No: ${overall.rollNumber}');
    if (overall.section.isNotEmpty) buf.writeln('Section: ${overall.section}');
    buf.writeln('');
    buf.writeln(
      'Overall: ${overall.percentage.displayValue} (${overall.totalPresent}/${overall.totalClasses} attended)',
    );
    buf.writeln('Goal: $safeGoal%');
    final advice = BunkAdvisor.getAdvice(
      overall.totalPresent,
      overall.totalClasses,
      targetPercentage: safeGoal,
    );
    buf.writeln('Projected Advisory (on-device calculation): ${advice.headline}');
    if (reconciliation != null && reconciliation.hasDiscrepancy) {
      buf.writeln('Note: ${reconciliation.summary}');
    }
    if (overall.subjects.isNotEmpty) {
      buf.writeln('');
      buf.writeln('Subject Breakdown:');
      for (final s in overall.subjects) {
        buf.writeln(
          '- ${s.subjectName}: ${s.percentage.displayValue} (${s.presentCount}/${s.totalClasses})',
        );
      }
    } else {
      buf.writeln('');
      buf.writeln('No subject breakdown available.');
    }
    return buf.toString().trim();
  }

  static String buildCsvReport(OverallAttendance overall, {int targetGoal = 75}) {
    final safeGoal = targetGoal.clamp(0, 100);
    String statusFor(AttendancePercentage pct) {
      final v = pct.numericValue;
      if (v == null) return 'No data';
      return v >= safeGoal ? 'On track' : 'Below $safeGoal%';
    }

    final buf = StringBuffer();
    buf.writeln('Subject,Present,Absent,Total,Percentage,GoalStatus');
    for (final s in overall.subjects) {
      buf.writeln(
        '${neutralizeCsvCell(s.subjectName)},${s.presentCount},${s.absentCount},${s.totalClasses},${neutralizeCsvCell(s.percentage.displayValue)},${neutralizeCsvCell(statusFor(s.percentage))}',
      );
    }
    buf.writeln(
      '"Overall",${overall.totalPresent},${overall.totalAbsent},${overall.totalClasses},${neutralizeCsvCell(overall.percentage.displayValue)},${neutralizeCsvCell(statusFor(overall.percentage))}',
    );
    return buf.toString();
  }

  static Future<void> shareTextReport(
    OverallAttendance overall, {
    int targetGoal = 75,
    ReconciliationReport? reconciliation,
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        subject: 'Academic Attendance Report',
        text: buildPlainTextReport(
          overall,
          targetGoal: targetGoal,
          reconciliation: reconciliation,
        ),
      ),
    );
  }

  static Future<void> shareCsvFile(
    OverallAttendance overall,
    Directory tempDir, {
    int targetGoal = 75,
  }) async {
    final file = File('${tempDir.path}/attendance_report.csv');
    await file.writeAsString(buildCsvReport(overall, targetGoal: targetGoal), flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        subject: 'Academic Attendance Report (CSV)',
      ),
    );
  }
}
