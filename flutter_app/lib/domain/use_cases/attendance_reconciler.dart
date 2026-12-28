import '../models/attendance_models.dart';

/// Compares official ERP monthly totals against deduplicated class-level daily logs.
abstract final class AttendanceReconciler {
  static ReconciliationReport reconcile({
    required int monthlyPresent,
    required int monthlyTotal,
    required List<AttendanceRecord> logs,
  }) {
    final safeMonthlyTotal = monthlyTotal < 0 ? 0 : monthlyTotal;
    final safeMonthlyPresent = monthlyPresent.clamp(0, safeMonthlyTotal);
    var logsPresent = 0;
    var logsTotal = 0;
    var otherStatusCount = 0;
    var duplicateIdsIgnored = 0;
    final seenIds = <int>{};

    for (final log in logs) {
      if (log.id > 0 && !seenIds.add(log.id)) {
        duplicateIdsIgnored++;
        continue;
      }
      if (log.isPresent) {
        logsPresent++;
        logsTotal++;
      } else if (log.isAbsent) {
        logsTotal++;
      } else if (log.isExcusedOrOther) {
        otherStatusCount++;
      }
    }

    return ReconciliationReport(
      monthlyPresent: safeMonthlyPresent,
      monthlyTotal: safeMonthlyTotal,
      logsPresent: logsPresent,
      logsTotal: logsTotal,
      otherStatusCount: otherStatusCount,
      duplicateIdsIgnored: duplicateIdsIgnored,
    );
  }
}
