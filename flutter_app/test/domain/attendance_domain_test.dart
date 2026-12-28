import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lloyd_attendance/domain/models/attendance_models.dart';
import 'package:lloyd_attendance/domain/use_cases/attendance_calculator.dart';
import 'package:lloyd_attendance/domain/use_cases/attendance_change_detector.dart';
import 'package:lloyd_attendance/domain/use_cases/attendance_reconciler.dart';
import 'package:lloyd_attendance/domain/use_cases/bunk_advisor.dart';
import 'package:lloyd_attendance/domain/use_cases/simulation_engine.dart';

void main() {
  final vectorsFile = File('../tests/golden/attendance_math_vectors.json');
  final vectors = jsonDecode(vectorsFile.readAsStringSync()) as Map<String, dynamic>;

  group('Golden AttendanceCalculator & AttendancePercentage vectors', () {
    final thresholds = (vectors['thresholds'] as List<dynamic>).cast<Map<String, dynamic>>();
    for (final v in thresholds) {
      test('present=${v['present']} total=${v['total']} target=${v['target']}', () {
        final present = v['present'] as int;
        final total = v['total'] as int;
        final target = v['target'] as int;

        final pct = AttendancePercentage.of(present, total);
        final wantPct = (v['percentage'] as num?)?.toDouble();
        if (wantPct == null) {
          expect(pct, isA<NoAttendanceData>());
          expect(pct.displayValue, '--.-%');
        } else {
          expect(pct.numericValue, closeTo(wantPct, 1e-6));
        }

        final health = AttendanceHealth.fromPercentage(pct);
        expect(health.name, v['health']);

        expect(
          AttendanceCalculator.calculateClassesNeeded(present, total, target),
          equals(v['classesNeeded'] as int),
        );
        expect(
          AttendanceCalculator.calculateCanBunk(present, total, target),
          equals(v['canBunk'] as int),
        );
      });
    }
  });

  group('Golden SimulationEngine vectors', () {
    final sims = (vectors['simulations'] as List<dynamic>).cast<Map<String, dynamic>>();
    for (final v in sims) {
      test('sim ${v['present']}/${v['total']} +${v['addPresent']}p +${v['addAbsent']}a', () {
        final result = SimulationEngine.simulate(
          present: v['present'] as int,
          total: v['total'] as int,
          additionalPresent: v['addPresent'] as int,
          additionalAbsent: v['addAbsent'] as int,
          borderlineThreshold: (v['borderlineThreshold'] as num?)?.toDouble() ?? 70.0,
        );
        expect(result.projectedPresent, equals(v['projPresent'] as int));
        expect(result.projectedTotal, equals(v['projTotal'] as int));
        expect(result.projectedPercentage.numericValue, closeTo((v['projPct'] as num).toDouble(), 1e-5));
        expect(result.percentageDelta, closeTo((v['delta'] as num).toDouble(), 1e-5));
        expect(result.projectedHealth.name, v['health']);
      });
    }
  });

  group('Golden BunkAdvisor vectors', () {
    final adviceCases = (vectors['advice'] as List<dynamic>).cast<Map<String, dynamic>>();
    for (final v in adviceCases) {
      test('advice ${v['present']}/${v['total']}', () {
        final advice = BunkAdvisor.getAdvice(v['present'] as int, v['total'] as int);
        expect(advice.isSafe, equals(v['isSafe'] as bool));
        expect(advice.canBunk75, equals(v['canBunk75'] as int));
        expect(advice.needed75, equals(v['needed75'] as int));
      });
    }

    test('honors custom target goals (65% safe vs 85% shortage)', () {
      final safe65 = BunkAdvisor.getAdvice(14, 20, targetPercentage: 65);
      expect(safe65.isSafe, isTrue);
      expect(safe65.headline, contains('Safe to skip'));
      expect(safe65.detail, contains('65%'));

      final short85 = BunkAdvisor.getAdvice(14, 20, targetPercentage: 85);
      expect(short85.isSafe, isFalse);
      expect(short85.headline, contains('Attend next'));
      expect(short85.detail, contains('85%'));

      final zero = BunkAdvisor.getAdvice(14, 20, targetPercentage: 0);
      expect(zero.isSafe, isTrue);
      expect(BunkAdvisor.vibeForGoal(0).tag, equals('Ghost mode'));

      final hundredLocked = BunkAdvisor.getAdvice(19, 20, targetPercentage: 100);
      expect(hundredLocked.isSafe, isFalse);
      expect(hundredLocked.headline, contains('100%'));
      expect(BunkAdvisor.vibeForGoal(100).tag, equals('Time machine needed'));

      final hundredPerfect = BunkAdvisor.getAdvice(20, 20, targetPercentage: 100);
      expect(hundredPerfect.isSafe, isTrue);
    });

    test('covers every goal bucket 0..100, meme shuffle rotation, clamping, and singular grammar', () {
      final bucketGoals = [0, 1, 24, 25, 49, 50, 64, 65, 74, 75, 76, 84, 85, 94, 95, 99, 100];
      for (final g in bucketGoals) {
        final count = BunkAdvisor.memeCountForGoal(g);
        expect(count, greaterThanOrEqualTo(2), reason: 'goal=$g should offer shuffleable memes');
        final first = BunkAdvisor.vibeForGoal(g, seed: 0);
        final second = BunkAdvisor.vibeForGoal(g, seed: 1);
        expect(first.title, isNot(equals(second.title)), reason: 'goal=$g seed rotation should change meme');
        expect(BunkAdvisor.vibeForGoal(g, seed: count).title, equals(first.title));
      }

      // Out-of-range goals clamp cleanly.
      expect(BunkAdvisor.vibeForGoal(-50).tag, equals('Ghost mode'));
      expect(BunkAdvisor.vibeForGoal(150).tag, equals('Time machine needed'));

      // Singular vs plural grammar.
      final skipOne = BunkAdvisor.getAdvice(16, 20, targetPercentage: 75);
      expect(skipOne.headline, equals('Safe to skip 1 class'));
      final needOne = BunkAdvisor.getAdvice(2, 3, targetPercentage: 75);
      expect(needOne.headline, equals('Attend next 1 class'));
      final exact = BunkAdvisor.getAdvice(3, 4, targetPercentage: 75);
      expect(exact.headline, equals('Right on the 75% line'));
    });

    test('calculateRecoveryPlan returns ascending milestones and skips impossible goals', () {
      final plan = BunkAdvisor.calculateRecoveryPlan(10, 30, targetPercentage: 75);
      expect(plan.isNotEmpty, isTrue);
      expect(plan.first.targetPercentage, equals(50));
      expect(plan.last.targetPercentage, equals(75));
      for (var i = 1; i < plan.length; i++) {
        expect(plan[i].targetPercentage, greaterThan(plan[i - 1].targetPercentage));
        expect(plan[i].classesNeeded, greaterThanOrEqualTo(plan[i - 1].classesNeeded));
      }
      expect(BunkAdvisor.calculateRecoveryPlan(30, 40, targetPercentage: 75), isEmpty);
      expect(BunkAdvisor.calculateRecoveryPlan(10, 20, targetPercentage: 0), isEmpty);
      expect(BunkAdvisor.calculateRecoveryPlan(10, 20, targetPercentage: 100), isEmpty);
      expect(BunkAdvisor.calculateRecoveryPlan(0, 0, targetPercentage: 75), isEmpty);
    });
  });

  group('SimulationEngine custom goals & boundary cases', () {
    test('always includes custom healthyThreshold in updatedThresholds and handles 0/0', () {
      final zeroZero = SimulationEngine.simulate(
        present: 0,
        total: 0,
        additionalPresent: 0,
        additionalAbsent: 0,
        healthyThreshold: 60,
      );
      expect(zeroZero.projectedPercentage, isA<NoAttendanceData>());
      expect(zeroZero.percentageDelta, equals(0.0));
      expect(zeroZero.updatedThresholds.containsKey(60), isTrue);

      final extreme = SimulationEngine.simulate(
        present: 15,
        total: 20,
        additionalPresent: 5,
        additionalAbsent: 0,
        healthyThreshold: 100,
      );
      expect(extreme.updatedThresholds.containsKey(100), isTrue);
      expect(extreme.projectedPercentage.numericValue, closeTo(80.0, 1e-6));
    });
  });

  group('AttendanceRecord status labels & DayCalendarSummary rate', () {
    test('normalizes standard and non-standard ERP statuses cleanly', () {
      const cases = [
        ('present', 'Present', false),
        ('Absent', 'Absent', false),
        ('OD', 'On duty', true),
        ('medical leave', 'Medical', true),
        ('cl', 'Leave', true),
        ('late', 'Late', true),
        ('cancelled', 'Cancelled', true),
        ('', 'Unknown', false),
      ];
      for (final (raw, label, isOther) in cases) {
        final rec = AttendanceRecord(
          id: 1,
          subjectName: 'Chem',
          facultyName: '',
          status: raw,
          attendanceDate: '2026-12-01',
        );
        expect(rec.normalizedStatusLabel, equals(label));
        expect(rec.isExcusedOrOther, equals(isOther));
      }
    });

    test('computes DayCalendarSummary attendanceRate and handles empty days', () {
      const empty = DayCalendarSummary(dateKey: '2026-12-01', presentCount: 0, absentCount: 0, totalCount: 0);
      expect(empty.attendanceRate, isNull);
      const mixed = DayCalendarSummary(dateKey: '2026-12-02', presentCount: 3, absentCount: 1, totalCount: 4);
      expect(mixed.attendanceRate, closeTo(75.0, 1e-6));
      expect(mixed.status, equals(DayAttendanceStatus.mixed));
    });
  });

  group('Golden AttendanceChangeDetector vectors', () {
    final cd = vectors['changeDetection'] as Map<String, dynamic>;
    final refUtc = DateTime.parse(cd['referenceUtc'] as String);

    test('converts UTC timestamp crossing IST midnight accurately', () {
      final istBoundary = DateTime.parse(cd['istBoundaryUtc'] as String);
      expect(
        AttendanceChangeDetector.toIstDateString(istBoundary),
        equals(cd['expectedIstBoundaryDate'] as String),
      );
    });

    final cases = (cd['cases'] as List<dynamic>).cast<Map<String, dynamic>>();
    for (final c in cases) {
      test(c['name'] as String, () {
        final logs = (c['logs'] as List<dynamic>).cast<Map<String, dynamic>>().map((raw) {
          return AttendanceRecord(
            id: raw['id'] as int,
            subjectId: raw['subjectId'] as int?,
            subjectName: raw['subjectName'] as String,
            facultyName: raw['facultyName'] as String,
            lectureNo: raw['classLecture'] as String?,
            status: raw['status'] as String,
            attendanceDate: raw['attendanceDate'] as String,
            createdAt: raw['createdAt'] as String?,
          );
        }).toList();

        final events = AttendanceChangeDetector.detectNewMarks(
          logs: logs,
          seenIds: (c['seenIds'] as List<dynamic>).cast<String>().toSet(),
          isFirstBootstrap: c['isFirstBootstrap'] as bool,
          lastSeenId: c['lastSeenId'] as int,
          enforceDateFilter: c['enforceDateFilter'] as bool,
          referenceUtc: refUtc,
        );

        expect(events.map((e) => e.attendanceId).toList(), equals(c['expectedIds']));
      });
    }
  });

  group('AttendanceReconciler', () {
    test('detects exact match and reports discrepancy when monthly differs from daily logs', () {
      final match = AttendanceReconciler.reconcile(
        monthlyPresent: 30,
        monthlyTotal: 40,
        logs: const [
          AttendanceRecord(
            id: 1,
            subjectName: 'Physics',
            facultyName: 'Dr. A',
            status: 'Present',
            attendanceDate: '2026-12-01',
          ),
          AttendanceRecord(
            id: 2,
            subjectName: 'Physics',
            facultyName: 'Dr. A',
            status: 'Absent',
            attendanceDate: '2026-12-02',
          ),
        ],
      );
      expect(match.hasDiscrepancy, isTrue);
      expect(match.presentDelta, equals(29));
      expect(match.totalDelta, equals(38));

      final exact = AttendanceReconciler.reconcile(
        monthlyPresent: 1,
        monthlyTotal: 2,
        logs: const [
          AttendanceRecord(
            id: 1,
            subjectName: 'Physics',
            facultyName: 'Dr. A',
            status: 'Present',
            attendanceDate: '2026-12-01',
          ),
          AttendanceRecord(
            id: 2,
            subjectName: 'Physics',
            facultyName: 'Dr. A',
            status: 'Absent',
            attendanceDate: '2026-12-02',
          ),
        ],
      );
      expect(exact.hasDiscrepancy, isFalse);
      expect(exact.presentDelta, equals(0));
      expect(exact.totalDelta, equals(0));
      expect(exact.isExactMatch, isTrue);
    });

    test('deduplicates repeated log IDs, tracks non-standard marks, and clamps negatives', () {
      final report = AttendanceReconciler.reconcile(
        monthlyPresent: -5,
        monthlyTotal: 2,
        logs: const [
          AttendanceRecord(
            id: 10,
            subjectName: 'Math',
            facultyName: 'Dr. B',
            status: 'Present',
            attendanceDate: '2026-12-01',
          ),
          AttendanceRecord(
            id: 10,
            subjectName: 'Math',
            facultyName: 'Dr. B',
            status: 'Present',
            attendanceDate: '2026-12-01',
          ),
          AttendanceRecord(
            id: 11,
            subjectName: 'Math',
            facultyName: 'Dr. B',
            status: 'OD',
            attendanceDate: '2026-12-02',
          ),
          AttendanceRecord(
            id: 12,
            subjectName: 'Math',
            facultyName: 'Dr. B',
            status: 'Absent',
            attendanceDate: '2026-12-03',
          ),
        ],
      );
      expect(report.monthlyPresent, equals(0));
      expect(report.logsPresent, equals(1));
      expect(report.logsTotal, equals(2));
      expect(report.duplicateIdsIgnored, equals(1));
      expect(report.otherStatusCount, equals(1));
      expect(report.isExactMatch, isFalse);
      expect(report.summary, contains('non-standard'));
      expect(report.summary, contains('duplicate'));
    });

    test('isTodayRecord parses UTC ISO timestamps across IST midnight and DD/MM/YYYY', () {
      final refUtc = DateTime.parse('2026-12-26T00:10:00Z'); // 2026-12-26 05:40 IST
      // 2026-12-25T20:00:00Z == 2026-12-26 01:30 IST (SAME DAY IN IST)
      expect(
        AttendanceChangeDetector.isTodayRecord('2026-12-25T20:00:00Z', referenceUtc: refUtc),
        isTrue,
      );
      // 2026-12-26T20:00:00Z == 2026-12-27 01:30 IST (NEXT DAY IN IST)
      expect(
        AttendanceChangeDetector.isTodayRecord('2026-12-26T20:00:00Z', referenceUtc: refUtc),
        isFalse,
      );
      expect(
        AttendanceChangeDetector.isTodayRecord('26/12/2026', referenceUtc: refUtc),
        isTrue,
      );
      expect(
        AttendanceChangeDetector.isTodayRecord('not-a-date', referenceUtc: refUtc),
        isFalse,
      );
    });

    test('detectNewMarks suppresses duplicate rows within the same batch', () {
      final refUtc = DateTime.parse('2026-12-26T10:00:00Z');
      final events = AttendanceChangeDetector.detectNewMarks(
        logs: const [
          AttendanceRecord(
            id: 55,
            subjectName: 'Physics',
            facultyName: 'Dr. C',
            status: 'Present',
            attendanceDate: '2026-12-26',
          ),
          AttendanceRecord(
            id: 55,
            subjectName: 'Physics',
            facultyName: 'Dr. C',
            status: 'Present',
            attendanceDate: '2026-12-26',
          ),
          AttendanceRecord(
            id: 56,
            subjectName: 'Physics',
            facultyName: 'Dr. C',
            status: 'OD',
            attendanceDate: '2026-12-26',
          ),
        ],
        seenIds: const {},
        isFirstBootstrap: false,
        referenceUtc: refUtc,
      );
      expect(events.map((e) => e.attendanceId).toList(), equals([55]));
    });
  });
}
