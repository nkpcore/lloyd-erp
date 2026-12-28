import '../models/attendance_models.dart';
import 'attendance_calculator.dart';

class BunkAdvice {
  const BunkAdvice({
    required this.headline,
    required this.detail,
    required this.isSafe,
    required this.canBunk75,
    required this.needed75,
    required this.thresholds,
    this.targetPercentage = 75,
  });

  final String headline;
  final String detail;
  final bool isSafe;
  final int canBunk75;
  final int needed75;
  final Map<int, TargetThreshold> thresholds;
  final int targetPercentage;
}

class GoalMemeVibe {
  const GoalMemeVibe({
    required this.title,
    required this.caption,
    required this.tag,
    required this.tier,
  });

  final String title;
  final String caption;
  final String tag;
  final int tier; // 0=ghost, 1=danger, 2=risk, 3=sweetspot, 4=locked-in, 5=legend
}

class RecoveryMilestone {
  const RecoveryMilestone({
    required this.targetPercentage,
    required this.classesNeeded,
  });

  final int targetPercentage;
  final int classesNeeded;
}

abstract final class BunkAdvisor {
  static const Map<int, List<GoalMemeVibe>> _tierMemes = {
    0: [
      GoalMemeVibe(
        tag: 'Ghost mode',
        title: 'Enrollment: spiritually absent',
        caption: 'POV: You only pull up to campus for the farewell snacks.',
        tier: 0,
      ),
      GoalMemeVibe(
        tag: 'Ghost mode',
        title: 'Attendance is a social construct',
        caption: 'Your roll number echoes peacefully in an empty room.',
        tier: 0,
      ),
      GoalMemeVibe(
        tag: 'Ghost mode',
        title: 'Campus legend (unverified sighting)',
        caption: 'Classmates think you transferred three semesters ago.',
        tier: 0,
      ),
    ],
    1: [
      GoalMemeVibe(
        tag: 'Campus tourist',
        title: 'Watchman asks for your ID every time',
        caption: 'Walking into class like a surprise guest cameo this semester.',
        tier: 1,
      ),
      GoalMemeVibe(
        tag: 'Campus tourist',
        title: 'Wrong classroom? No problem.',
        caption: 'You accidentally attended a different branch for 20 minutes.',
        tier: 1,
      ),
    ],
    2: [
      GoalMemeVibe(
        tag: 'Living on prayers',
        title: 'One surprise test away from the Dean',
        caption: 'Bold strategy. Hope the proxy network stays undefeated.',
        tier: 1,
      ),
      GoalMemeVibe(
        tag: 'Living on prayers',
        title: 'Group chat: "Is sir taking attendance?"',
        caption: '84% of your college messages are literally just that question.',
        tier: 1,
      ),
    ],
    3: [
      GoalMemeVibe(
        tag: 'Condonation gambler',
        title: 'Medical certificate printer goes brrrr',
        caption: 'Coughing politely whenever attendance sheets come out.',
        tier: 2,
      ),
      GoalMemeVibe(
        tag: 'Condonation gambler',
        title: 'Calculator is your most opened app',
        caption: 'Checking "what if I skip Monday" at 2:14 AM every Sunday.',
        tier: 2,
      ),
    ],
    4: [
      GoalMemeVibe(
        tag: 'Certified risk taker',
        title: 'HOD side-eye intensity: rising',
        caption: 'Living dangerously below 75% and loving the adrenaline.',
        tier: 2,
      ),
      GoalMemeVibe(
        tag: 'Certified risk taker',
        title: 'Fine-tuning chaos to 1 decimal place',
        caption: 'Skipping today means attending the next four 9 AM lectures.',
        tier: 2,
      ),
    ],
    5: [
      GoalMemeVibe(
        tag: 'Classic survivalist',
        title: 'Not a single extra percent donated',
        caption: '75.0% exact — the ancient engineering equilibrium.',
        tier: 3,
      ),
      GoalMemeVibe(
        tag: 'Classic survivalist',
        title: 'Minimum viable student',
        caption: 'Balanced. Calculated. Zero wasted morning alarms.',
        tier: 3,
      ),
    ],
    6: [
      GoalMemeVibe(
        tag: 'Comfort zone',
        title: 'Skipping Friday without checking pulse',
        caption: 'Solid buffer. Enough room for rain, naps, and lab panic.',
        tier: 4,
      ),
      GoalMemeVibe(
        tag: 'Comfort zone',
        title: 'Peace of mind unlocked',
        caption: 'You actually sleep soundly when shortage lists come up.',
        tier: 4,
      ),
    ],
    7: [
      GoalMemeVibe(
        tag: 'Dean\'s list energy',
        title: 'Wait, you know where your room is?',
        caption: 'Rare species spotted sitting in the first three rows.',
        tier: 4,
      ),
      GoalMemeVibe(
        tag: 'Dean\'s list energy',
        title: 'Setting alarms for fun at this point',
        caption: 'Even your hostel roommate is suspicious of this discipline.',
        tier: 4,
      ),
    ],
    8: [
      GoalMemeVibe(
        tag: 'Front bench legend',
        title: 'Professor asks YOU for yesterday\'s notes',
        caption: 'Even the ceiling fan recognizes your exact seat now.',
        tier: 5,
      ),
      GoalMemeVibe(
        tag: 'Front bench legend',
        title: 'Class cancels when you take a day off',
        caption: 'Everyone assumes it\'s a holiday if you aren\'t there.',
        tier: 5,
      ),
    ],
    9: [
      GoalMemeVibe(
        tag: 'Time machine needed',
        title: 'Zero misses allowed. Literally.',
        caption: 'One absent mark and 100% vanishes forever. Good luck, legend.',
        tier: 5,
      ),
      GoalMemeVibe(
        tag: 'Time machine needed',
        title: 'Academic final boss energy',
        caption: 'Rain, fever, meteor strike — you are signing that register anyway.',
        tier: 5,
      ),
    ],
  };

  static int _bucketForGoal(int goal) {
    final g = goal.clamp(0, 100);
    if (g == 0) return 0;
    if (g <= 24) return 1;
    if (g <= 49) return 2;
    if (g <= 64) return 3;
    if (g <= 74) return 4;
    if (g == 75) return 5;
    if (g <= 84) return 6;
    if (g <= 94) return 7;
    if (g <= 99) return 8;
    return 9;
  }

  static int memeCountForGoal(int goal) => _tierMemes[_bucketForGoal(goal)]!.length;

  static GoalMemeVibe vibeForGoal(int goal, {int seed = 0}) {
    final list = _tierMemes[_bucketForGoal(goal)]!;
    final index = seed.abs() % list.length;
    return list[index];
  }

  /// Progressive milestone steps when far below the chosen attendance goal.
  static List<RecoveryMilestone> calculateRecoveryPlan(
    int present,
    int total, {
    int targetPercentage = 75,
  }) {
    final safeGoal = targetPercentage.clamp(0, 100);
    if (total <= 0 || safeGoal <= 0 || safeGoal >= 100) return const [];
    final clampedPresent = present.clamp(0, total);
    final currentPct = (clampedPresent * 100.0) / total;
    if (currentPct >= safeGoal) return const [];

    final candidateSteps = <int>{50, 60, 65, 70, 75, 80, 85, 90, 95, safeGoal}
        .where((m) => m > currentPct && m <= safeGoal)
        .toList()
      ..sort();

    final milestones = <RecoveryMilestone>[];
    for (final m in candidateSteps) {
      final needed = AttendanceCalculator.calculateClassesNeeded(clampedPresent, total, m);
      if (needed > 0) {
        milestones.add(RecoveryMilestone(targetPercentage: m, classesNeeded: needed));
      }
    }
    return milestones;
  }

  static BunkAdvice getAdvice(
    int present,
    int total, {
    int targetPercentage = 75,
  }) {
    final safeTarget = targetPercentage.clamp(0, 100);
    if (total <= 0) {
      return BunkAdvice(
        headline: 'No classes recorded yet',
        detail: 'Attendance advice appears once classes are marked.',
        isSafe: true,
        canBunk75: 0,
        needed75: 0,
        thresholds: const {},
        targetPercentage: safeTarget,
      );
    }

    final clampedPresent = present.clamp(0, total);
    if (safeTarget == 0) {
      return BunkAdvice(
        headline: 'Skip literally anything',
        detail: 'With a 0% goal, showing up is purely for the plot.',
        isSafe: true,
        canBunk75: 0,
        needed75: 0,
        thresholds: AttendanceCalculator.calculateAllThresholds(clampedPresent, total),
        targetPercentage: 0,
      );
    }

    if (safeTarget == 100) {
      if (clampedPresent == total) {
        return BunkAdvice(
          headline: 'Perfect streak intact',
          detail: 'Attend every single class to stay at 100%.',
          isSafe: true,
          canBunk75: 0,
          needed75: 0,
          thresholds: AttendanceCalculator.calculateAllThresholds(clampedPresent, total),
          targetPercentage: 100,
        );
      }
      return BunkAdvice(
        headline: '100% is mathematically locked out',
        detail: 'Already missed ${total - clampedPresent} — time machine required.',
        isSafe: false,
        canBunk75: 0,
        needed75: 0,
        thresholds: AttendanceCalculator.calculateAllThresholds(clampedPresent, total),
        targetPercentage: 100,
      );
    }

    final pct = AttendancePercentage.of(clampedPresent, total).numericValue ?? 0.0;
    final targets = <int>{...AttendanceCalculator.defaultTargets, safeTarget}.toList()..sort();
    final thresholds = AttendanceCalculator.calculateAllThresholds(
      clampedPresent,
      total,
      targets: targets,
    );
    final goalThreshold = thresholds[safeTarget]!;

    if (pct >= safeTarget.toDouble()) {
      if (goalThreshold.canBunkWhileMaintaining > 0) {
        final count = goalThreshold.canBunkWhileMaintaining;
        final unit = count == 1 ? 'class' : 'classes';
        return BunkAdvice(
          headline: 'Safe to skip $count $unit',
          detail: 'You stay at or above $safeTarget% even after missing $count upcoming $unit.',
          isSafe: true,
          canBunk75: count,
          needed75: 0,
          thresholds: thresholds,
          targetPercentage: safeTarget,
        );
      }
      return BunkAdvice(
        headline: 'Right on the $safeTarget% line',
        detail: 'Attend the next class to keep your buffer safe.',
        isSafe: true,
        canBunk75: 0,
        needed75: 0,
        thresholds: thresholds,
        targetPercentage: safeTarget,
      );
    }

    final needed = goalThreshold.classesNeededToReach;
    final unit = needed == 1 ? 'class' : 'classes';
    return BunkAdvice(
      headline: 'Attend next $needed $unit',
      detail: 'Consecutive attendance needed to reach $safeTarget%.',
      isSafe: false,
      canBunk75: 0,
      needed75: needed,
      thresholds: thresholds,
      targetPercentage: safeTarget,
    );
  }
}
