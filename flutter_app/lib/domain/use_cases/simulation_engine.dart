import '../models/attendance_models.dart';
import 'attendance_calculator.dart';

class SimulationResult {
  const SimulationResult({
    required this.baselinePresent,
    required this.baselineTotal,
    required this.baselinePercentage,
    required this.addedPresent,
    required this.addedAbsent,
    required this.projectedPresent,
    required this.projectedTotal,
    required this.projectedPercentage,
    required this.projectedHealth,
    required this.percentageDelta,
    required this.updatedThresholds,
  });

  final int baselinePresent;
  final int baselineTotal;
  final AttendancePercentage baselinePercentage;
  final int addedPresent;
  final int addedAbsent;
  final int projectedPresent;
  final int projectedTotal;
  final AttendancePercentage projectedPercentage;
  final AttendanceHealth projectedHealth;
  final double percentageDelta;
  final Map<int, TargetThreshold> updatedThresholds;
}

abstract final class SimulationEngine {
  static const double defaultBorderlineThreshold = 70.0;

  static SimulationResult simulate({
    required int present,
    required int total,
    required int additionalPresent,
    required int additionalAbsent,
    double borderlineThreshold = defaultBorderlineThreshold,
    double healthyThreshold = 75.0,
    List<int>? targets,
  }) {
    final safeTotal = total < 0 ? 0 : total;
    final safePresent = present.clamp(0, safeTotal);
    final safeAddPresent = additionalPresent < 0 ? 0 : additionalPresent;
    final safeAddAbsent = additionalAbsent < 0 ? 0 : additionalAbsent;
    final goalTarget = healthyThreshold.round().clamp(0, 100);

    final baselinePct = AttendancePercentage.of(safePresent, safeTotal);
    final newPresent = safePresent + safeAddPresent;
    final newTotal = safeTotal + safeAddPresent + safeAddAbsent;
    final projectedPct = AttendancePercentage.of(newPresent, newTotal);
    final projectedHealth = AttendanceHealth.fromPercentage(
      projectedPct,
      borderlineThreshold: borderlineThreshold,
      healthyThreshold: healthyThreshold,
    );

    final delta = (projectedPct.numericValue ?? 0.0) - (baselinePct.numericValue ?? 0.0);
    final resolvedTargets = <int>{
      ...(targets ?? AttendanceCalculator.defaultTargets),
      goalTarget,
    }.where((t) => t >= 0 && t <= 100).toList()
      ..sort();
    final updatedThresholds = AttendanceCalculator.calculateAllThresholds(
      newPresent,
      newTotal,
      targets: resolvedTargets,
    );

    return SimulationResult(
      baselinePresent: safePresent,
      baselineTotal: safeTotal,
      baselinePercentage: baselinePct,
      addedPresent: safeAddPresent,
      addedAbsent: safeAddAbsent,
      projectedPresent: newPresent,
      projectedTotal: newTotal,
      projectedPercentage: projectedPct,
      projectedHealth: projectedHealth,
      percentageDelta: delta,
      updatedThresholds: updatedThresholds,
    );
  }
}
