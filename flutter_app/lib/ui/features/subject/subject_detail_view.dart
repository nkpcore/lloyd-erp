import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/services/erp_api_service.dart';
import '../../../data/services/syllabus_asset_service.dart';
import '../../../domain/models/attendance_models.dart';
import '../../../domain/use_cases/attendance_calculator.dart';
import '../../../domain/use_cases/simulation_engine.dart';
import '../../core/haptics/lloyd_haptics.dart';
import '../../core/motion/lloyd_motion.dart';
import '../../core/providers.dart';
import '../../core/theme/lloyd_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/shared_widgets.dart';

final _subjectLogsProvider =
    StreamProvider.autoDispose.family<List<AttendanceRecord>, (int, String)>((ref, args) {
  return ref.watch(attendanceRepositoryProvider).watchLogsForSubject(args.$1, args.$2);
});

class SubjectDetailView extends ConsumerStatefulWidget {
  const SubjectDetailView({super.key, required this.subject});

  final SubjectAttendance subject;

  @override
  ConsumerState<SubjectDetailView> createState() => _SubjectDetailViewState();
}

class _SubjectDetailViewState extends ConsumerState<SubjectDetailView> {
  int _addPresent = 0;
  int _addAbsent = 0;

  @override
  Widget build(BuildContext context) {
    final s = widget.subject;
    final goal = ref.watch(targetGoalProvider);
    final borderline = (goal - 5).clamp(0, 99).toDouble();
    final logsAsync = ref.watch(_subjectLogsProvider((s.subjectCode, s.subjectName)));
    final sim = SimulationEngine.simulate(
      present: s.presentCount,
      total: s.totalClasses,
      additionalPresent: _addPresent,
      additionalAbsent: _addAbsent,
      borderlineThreshold: borderline,
      healthyThreshold: goal.toDouble(),
    );
    final displayTargets = (<int>[goal, ...AttendanceCalculator.defaultTargets.where((t) => t != goal)]
        .take(4)
        .toList()
      ..sort());
    final thresholds = AttendanceCalculator.calculateAllThresholds(
      s.presentCount,
      s.totalClasses,
      targets: displayTargets,
    );
    final pdfPage = SyllabusAssetService.getPdfPageForCourse(s.subjectCode.toString(), s.subjectName);
    final tokens = context.surfaceTokens;
    final colors = context.attendanceColors;
    final railColor = sim.projectedHealth == AttendanceHealth.critical
        ? colors.critical
        : tokens.railFillNeutral;

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        title: Text(s.subjectName.isNotEmpty ? s.subjectName : 'Subject'),
        actions: [
          IconButton(
            tooltip: 'Open syllabus PDF',
            onPressed: () {
              LloydHaptics.tap();
              context.push('/syllabus/pdf?page=$pdfPage');
            },
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
        ],
      ),
      body: Scrollbar(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            BottomPadding.of(context, extra: 40),
          ),
          children: [
            FadeSlideIn(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: tokens.plate,
                  borderRadius: BorderRadius.circular(LloydBrand.radiusExtraLarge),
                  border: Border.all(color: tokens.hairline),
                  boxShadow: context.pulseGradients.depthShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              StatusBadge(
                                label: sim.projectedHealth == AttendanceHealth.healthy
                                    ? 'On track'
                                    : (sim.projectedHealth == AttendanceHealth.borderline
                                        ? 'Near $goal%'
                                        : (sim.projectedHealth == AttendanceHealth.critical
                                            ? 'Below $goal%'
                                            : 'No data')),
                                health: sim.projectedHealth,
                                quiet: true,
                              ),
                              const SizedBox(height: 12),
                              sim.projectedPercentage.numericValue != null
                                  ? AnimatedNumberRoll(
                                      value: sim.projectedPercentage.numericValue!,
                                      formatter: (v) => '${v.toStringAsFixed(1)}%',
                                      tabular: false,
                                      style: Theme.of(context).textTheme.displayLarge?.copyWith(
                                            fontSize: 48,
                                            color: tokens.ink,
                                          ),
                                    )
                                  : Text(
                                      sim.projectedPercentage.displayValue,
                                      style: Theme.of(context).textTheme.displayLarge?.copyWith(
                                            fontSize: 48,
                                            color: tokens.ink,
                                          ),
                                    ),
                              const SizedBox(height: 6),
                              Text(
                                '${sim.projectedPresent} of ${sim.projectedTotal} classes attended',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: tokens.inkMuted,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ThresholdRail(
                      percentage: sim.projectedPercentage.numericValue,
                      goalPercentage: goal,
                      color: railColor,
                      height: 6,
                      showPinLabel: true,
                      showTicks: true,
                    ),
                    const SizedBox(height: 16),
                    Divider(color: tokens.hairline, height: 1),
                    const SizedBox(height: 14),
                    IntrinsicHeight(
                      child: Row(
                        children: [
                          for (var i = 0; i < thresholds.values.length; i++) ...[
                            Builder(builder: (_) {
                              final t = thresholds.values.elementAt(i);
                              final tp = t.targetPercentage;
                              final isGoal = tp == goal;
                              final isZero = tp == 0;
                              final isHundred = tp == 100;
                              final isNeed = isHundred ? s.presentCount < s.totalClasses : t.classesNeededToReach > 0;
                              final numColor = (isGoal && isNeed && !isZero) ? colors.critical : tokens.ink;
                              final statText = isZero
                                  ? '∞'
                                  : isHundred
                                      ? (s.presentCount == s.totalClasses ? '100%' : '×${s.absentCount}')
                                      : (isNeed ? '+${t.classesNeededToReach}' : '-${t.canBunkWhileMaintaining}');
                              final subText = isZero
                                  ? 'free'
                                  : isHundred
                                      ? (s.presentCount == s.totalClasses ? 'perfect' : 'missed')
                                      : (isNeed ? 'need' : 'skip');
                              return Expanded(
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '$tp%',
                                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                                color: isGoal ? tokens.ink : tokens.inkMuted,
                                                fontWeight: isGoal ? FontWeight.w800 : FontWeight.w600,
                                                fontFeatures: const [FontFeature.tabularFigures()],
                                              ),
                                        ),
                                        if (isGoal) ...[
                                          const SizedBox(width: 4),
                                          Container(
                                            width: 4.5,
                                            height: 4.5,
                                            decoration: BoxDecoration(
                                              color: Theme.of(context).colorScheme.primary,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      statText,
                                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                            color: numColor,
                                            fontWeight: FontWeight.w800,
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                          ),
                                    ),
                                    Text(
                                      subText,
                                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                            color: tokens.inkMuted,
                                            fontSize: 10.5,
                                          ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                            if (i < thresholds.values.length - 1)
                              VerticalDivider(color: tokens.hairline, width: 12),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const SectionLabel(title: 'Trajectory planner'),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
              decoration: BoxDecoration(
                color: tokens.plate,
                borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
                border: Border.all(color: tokens.hairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Live projection', style: Theme.of(context).textTheme.labelLarge),
                      if (_addPresent > 0 || _addAbsent > 0)
                        TextButton(
                          onPressed: () {
                            LloydHaptics.selection();
                            setState(() {
                              _addPresent = 0;
                              _addAbsent = 0;
                            });
                          },
                          child: const Text('Reset'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ProjectionCurveChart(
                    baselinePresent: s.presentCount,
                    baselineTotal: s.totalClasses,
                    addPresent: _addPresent,
                    addAbsent: _addAbsent,
                    goalPercentage: goal,
                    height: 126,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Attend next', style: Theme.of(context).textTheme.bodySmall),
                      Text(
                        '+$_addPresent',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: tokens.ink,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _addPresent.toDouble(),
                    max: 20,
                    divisions: 20,
                    onChanged: (v) => setState(() => _addPresent = v.round()),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Miss next', style: Theme.of(context).textTheme.bodySmall),
                      Text(
                        '+$_addAbsent',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: _addAbsent > 0 ? colors.critical : tokens.ink,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: colors.critical,
                      thumbColor: colors.critical,
                    ),
                    child: Slider(
                      value: _addAbsent.toDouble(),
                      max: 20,
                      divisions: 20,
                      onChanged: (v) => setState(() => _addAbsent = v.round()),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const SectionLabel(title: 'Class ledger'),
            logsAsync.when(
              loading: () => const Column(
                children: [
                  SkeletonBlock(height: 62, radius: 14),
                  SizedBox(height: 8),
                  SkeletonBlock(height: 62, radius: 14),
                  SizedBox(height: 8),
                  SkeletonBlock(height: 62, radius: 14),
                ],
              ),
              error: (_, _) => const Text('Unable to load subject ledger.'),
              data: (logs) {
                if (logs.isEmpty) {
                  return const EmptyStateCard(
                    icon: Icons.event_note_outlined,
                    title: 'No class entries yet',
                    subtitle: 'Sync to load recorded lectures for this subject.',
                  );
                }
                return Container(
                  decoration: BoxDecoration(
                    color: tokens.plate,
                    borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
                    border: Border.all(color: tokens.hairline),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < logs.length; i++) ...[
                        Builder(builder: (_) {
                          final r = logs[i];
                          final subtitle = (r.lectureNo ?? '').isNotEmpty ? 'Lecture #${r.lectureNo}' : '';
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        ErpApiService.formatToIndianDate(r.attendanceDate),
                                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              fontFeatures: const [FontFeature.tabularFigures()],
                                            ),
                                      ),
                                      if (subtitle.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          subtitle,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(color: tokens.inkMuted),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                StatusBadge(
                                  label: r.normalizedStatusLabel,
                                  health: r.isPresent
                                      ? AttendanceHealth.healthy
                                      : (r.isAbsent ? AttendanceHealth.critical : AttendanceHealth.unrecorded),
                                  quiet: true,
                                ),
                              ],
                            ),
                          );
                        }),
                        if (i < logs.length - 1)
                          Divider(color: tokens.hairline, height: 1, indent: 16, endIndent: 16),
                      ],
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
