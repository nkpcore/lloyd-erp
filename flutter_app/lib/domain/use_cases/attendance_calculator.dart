import '../models/attendance_models.dart';

/// Pure integer arithmetic attendance threshold optimizer.
abstract final class AttendanceCalculator {
  static const List<int> defaultTargets = [75, 80, 85, 90];

  static int calculateClassesNeeded(int present, int total, int targetPercentage) {
    if (total <= 0 || targetPercentage <= 0 || targetPercentage >= 100) return 0;
    final clampedPresent = present.clamp(0, total);
    final numerator = targetPercentage * total - 100 * clampedPresent;
    if (numerator <= 0) return 0;
    final denominator = 100 - targetPercentage;
    return (numerator + denominator - 1) ~/ denominator;
  }

  static int calculateCanBunk(int present, int total, int targetPercentage) {
    if (total <= 0 || targetPercentage <= 0 || targetPercentage >= 100) return 0;
    final clampedPresent = present.clamp(0, total);
    final margin = 100 * clampedPresent - targetPercentage * total;
    if (margin < 0) return 0;
    return margin ~/ targetPercentage;
  }

  static TargetThreshold calculateThreshold(int present, int total, int targetPercentage) {
    return TargetThreshold(
      targetPercentage: targetPercentage,
      classesNeededToReach: calculateClassesNeeded(present, total, targetPercentage),
      canBunkWhileMaintaining: calculateCanBunk(present, total, targetPercentage),
    );
  }

  static Map<int, TargetThreshold> calculateAllThresholds(
    int present,
    int total, {
    List<int> targets = defaultTargets,
  }) {
    return {
      for (final target in targets) target: calculateThreshold(present, total, target),
    };
  }
}
