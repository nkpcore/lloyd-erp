export type AttendanceHealth = 'healthy' | 'borderline' | 'critical' | 'unrecorded';

export interface AttendanceRecord {
  id: number;
  subjectId?: number;
  subjectName: string;
  facultyName: string;
  lectureNo?: string;
  status: string;
  attendanceDate: string;
  createdAt?: string;
}

export interface ThresholdResult {
  target: number;
  classesNeeded: number;
  canBunk: number;
}

export interface SimulationResult {
  projectedPresent: number;
  projectedTotal: number;
  projectedPercentage: number | null;
  delta: number;
  health: AttendanceHealth;
  thresholds: Record<number, ThresholdResult>;
}

export const DEFAULT_TARGETS = [75, 80, 85, 90] as const;

export function computePercentage(present: number, total: number): number | null {
  if (total <= 0) return null;
  const clamped = Math.max(0, Math.min(present, total));
  return (clamped * 100) / total;
}

export function formatPercentage(pct: number | null): string {
  return pct === null ? '--.-%' : `${pct.toFixed(1)}%`;
}

export function getHealth(
  pct: number | null,
  borderlineThreshold = 70,
  healthyThreshold = 75,
): AttendanceHealth {
  if (pct === null) return 'unrecorded';
  if (pct >= healthyThreshold) return 'healthy';
  if (pct >= borderlineThreshold) return 'borderline';
  return 'critical';
}

export function calculateClassesNeeded(present: number, total: number, target: number): number {
  if (total <= 0 || target <= 0 || target >= 100) return 0;
  const clamped = Math.max(0, Math.min(present, total));
  const numerator = target * total - 100 * clamped;
  if (numerator <= 0) return 0;
  const denom = 100 - target;
  return Math.floor((numerator + denom - 1) / denom);
}

export function calculateCanBunk(present: number, total: number, target: number): number {
  if (total <= 0 || target <= 0 || target >= 100) return 0;
  const clamped = Math.max(0, Math.min(present, total));
  const margin = 100 * clamped - target * total;
  if (margin < 0) return 0;
  return Math.floor(margin / target);
}

export function calculateAllThresholds(present: number, total: number): Record<number, ThresholdResult> {
  const out: Record<number, ThresholdResult> = {};
  for (const target of DEFAULT_TARGETS) {
    out[target] = {
      target,
      classesNeeded: calculateClassesNeeded(present, total, target),
      canBunk: calculateCanBunk(present, total, target),
    };
  }
  return out;
}

export function getAdvice(present: number, total: number): {
  headline: string;
  detail: string;
  isSafe: boolean;
  canBunk75: number;
  needed75: number;
} {
  if (total <= 0) {
    return {
      headline: 'No classes recorded yet',
      detail: 'Attendance advice appears once classes are marked.',
      isSafe: true,
      canBunk75: 0,
      needed75: 0,
    };
  }
  const clamped = Math.max(0, Math.min(present, total));
  const pct = computePercentage(clamped, total) ?? 0;
  const canBunk75 = calculateCanBunk(clamped, total, 75);
  const needed75 = calculateClassesNeeded(clamped, total, 75);
  if (pct >= 75) {
    if (canBunk75 > 0) {
      const unit = canBunk75 === 1 ? 'class' : 'classes';
      return {
        headline: `Safe to skip ${canBunk75} ${unit}`,
        detail: `You stay at or above 75% after missing ${canBunk75} ${unit}.`,
        isSafe: true,
        canBunk75,
        needed75: 0,
      };
    }
    return {
      headline: 'Right on the 75% line',
      detail: 'Attend the next class to keep your buffer safe.',
      isSafe: true,
      canBunk75: 0,
      needed75: 0,
    };
  }
  const unit = needed75 === 1 ? 'class' : 'classes';
  return {
    headline: `Attend next ${needed75} ${unit}`,
    detail: 'Consecutive attendance needed to reach 75%.',
    isSafe: false,
    canBunk75: 0,
    needed75,
  };
}

export function simulate(
  present: number,
  total: number,
  additionalPresent: number,
  additionalAbsent: number,
  borderlineThreshold = 70,
): SimulationResult {
  const safeTotal = Math.max(0, total);
  const safePresent = Math.max(0, Math.min(present, safeTotal));
  const safeAddP = Math.max(0, additionalPresent);
  const safeAddA = Math.max(0, additionalAbsent);

  const baseline = computePercentage(safePresent, safeTotal);
  const projectedPresent = safePresent + safeAddP;
  const projectedTotal = safeTotal + safeAddP + safeAddA;
  const projectedPercentage = computePercentage(projectedPresent, projectedTotal);
  const delta = (projectedPercentage ?? 0) - (baseline ?? 0);

  return {
    projectedPresent,
    projectedTotal,
    projectedPercentage,
    delta,
    health: getHealth(projectedPercentage, borderlineThreshold),
    thresholds: calculateAllThresholds(projectedPresent, projectedTotal),
  };
}

export function buildCsvReport(
  subjects: Array<{ name: string; present: number; absent: number; total: number }>,
  overallPresent: number,
  overallTotal: number,
): string {
  const sanitizeFormula = (v: string) => (/^[=+\-@\t\r]/.test(v) ? `'${v}` : v);
  const esc = (v: string) => `"${sanitizeFormula(v).replace(/"/g, '""')}"`;
  const lines = ['Subject,Present,Absent,Total,Percentage'];
  for (const s of subjects) {
    lines.push(`${esc(s.name)},${s.present},${s.absent},${s.total},${esc(formatPercentage(computePercentage(s.present, s.total)))}`);
  }
  const overallAbsent = Math.max(0, overallTotal - overallPresent);
  lines.push(`"Overall",${overallPresent},${overallAbsent},${overallTotal},${esc(formatPercentage(computePercentage(overallPresent, overallTotal)))}`);
  return lines.join('\n');
}
