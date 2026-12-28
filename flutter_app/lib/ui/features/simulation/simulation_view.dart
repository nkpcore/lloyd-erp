import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/attendance_models.dart';
import '../../../domain/use_cases/attendance_calculator.dart';
import '../../../domain/use_cases/bunk_advisor.dart';
import '../../../domain/use_cases/simulation_engine.dart';
import '../../core/haptics/lloyd_haptics.dart';
import '../../core/motion/lloyd_motion.dart';
import '../../core/providers.dart';
import '../../core/theme/lloyd_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/shared_widgets.dart';

/// Editorial Bunk & Recovery Simulator with interactive trajectory curve,
/// scenario quick-presets, rolling tabular projections, and exact goal threshold pin.
class SimulationView extends ConsumerStatefulWidget {
  const SimulationView({
    super.key,
    required this.subjectName,
    required this.baselinePresent,
    required this.baselineTotal,
  });

  final String subjectName;
  final int baselinePresent;
  final int baselineTotal;

  @override
  ConsumerState<SimulationView> createState() => _SimulationViewState();
}

class _SimulationViewState extends ConsumerState<SimulationView> {
  int _addPresent = 0;
  int _addAbsent = 0;
  int? _selectedTarget;

  @override
  Widget build(BuildContext context) {
    final userGoal = ref.watch(targetGoalProvider);
    final activeTarget = _selectedTarget ?? userGoal;
    final targets = (<int>{userGoal, ...AttendanceCalculator.defaultTargets}).toList()..sort();

    final sim = SimulationEngine.simulate(
      present: widget.baselinePresent,
      total: widget.baselineTotal,
      additionalPresent: _addPresent,
      additionalAbsent: _addAbsent,
      borderlineThreshold: (activeTarget - 5).clamp(0, 100).toDouble(),
      healthyThreshold: activeTarget.toDouble(),
    );
    final advice = BunkAdvisor.getAdvice(
      sim.projectedPresent,
      sim.projectedTotal,
      targetPercentage: activeTarget,
    );
    final tokens = context.surfaceTokens;
    final colors = context.attendanceColors;
    final deltaStr = sim.percentageDelta >= 0
        ? '+${sim.percentageDelta.toStringAsFixed(1)}%'
        : '${sim.percentageDelta.toStringAsFixed(1)}%';
    final railColor = sim.projectedHealth == AttendanceHealth.critical
        ? colors.critical
        : tokens.railFillNeutral;

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        title: Text('${widget.subjectName} simulator'),
        actions: [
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
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        sim.projectedPercentage.numericValue != null
                            ? AnimatedNumberRoll(
                                value: sim.projectedPercentage.numericValue!,
                                formatter: (v) => '${v.toStringAsFixed(1)}%',
                                tabular: false,
                                style: Theme.of(context).textTheme.displayLarge?.copyWith(
                                      color: tokens.ink,
                                      fontSize: 48,
                                    ),
                              )
                            : Text(
                                sim.projectedPercentage.displayValue,
                                style: Theme.of(context).textTheme.displayLarge?.copyWith(
                                      color: tokens.ink,
                                      fontSize: 48,
                                    ),
                              ),
                        const Spacer(),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: tokens.recessed,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: tokens.hairline),
                            ),
                            child: Text(
                              deltaStr,
                              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: sim.percentageDelta < 0 ? colors.critical : tokens.ink,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ProjectionCurveChart(
                      baselinePresent: widget.baselinePresent,
                      baselineTotal: widget.baselineTotal,
                      addPresent: _addPresent,
                      addAbsent: _addAbsent,
                      goalPercentage: activeTarget,
                      height: 142,
                    ),
                    const SizedBox(height: 14),
                    ThresholdRail(
                      percentage: sim.projectedPercentage.numericValue,
                      goalPercentage: activeTarget,
                      color: railColor,
                      height: 6,
                      showPinLabel: true,
                      showTicks: true,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${sim.projectedPresent} / ${sim.projectedTotal} projected classes',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: tokens.inkMuted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: targets.map((t) {
                        return ChoiceChip(
                          label: Text('$t%'),
                          selected: activeTarget == t,
                          onSelected: (_) {
                            LloydHaptics.selection();
                            setState(() => _selectedTarget = t);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Divider(color: tokens.hairline, height: 1),
                    const SizedBox(height: 12),
                    Text(
                      advice.headline,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: advice.isSafe ? tokens.ink : colors.critical,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      advice.detail,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            // Quick scenario pills for one-tap exploration
            const SectionLabel(title: 'Quick scenarios'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ScenarioButton(
                  label: 'Attend 5',
                  onTap: () => setState(() {
                    _addPresent = 5;
                    _addAbsent = 0;
                  }),
                ),
                _ScenarioButton(
                  label: 'Attend 10',
                  onTap: () => setState(() {
                    _addPresent = 10;
                    _addAbsent = 0;
                  }),
                ),
                _ScenarioButton(
                  label: 'Skip 3',
                  onTap: () => setState(() {
                    _addPresent = 0;
                    _addAbsent = 3;
                  }),
                ),
                _ScenarioButton(
                  label: 'Skip 5',
                  onTap: () => setState(() {
                    _addPresent = 0;
                    _addAbsent = 5;
                  }),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
              decoration: BoxDecoration(
                color: tokens.plate,
                borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
                border: Border.all(color: tokens.hairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Future classes attended', style: Theme.of(context).textTheme.titleMedium),
                      Text(
                        '+$_addPresent',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: tokens.ink,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _addPresent.toDouble(),
                    max: 40,
                    divisions: 40,
                    onChanged: (v) {
                      final next = v.round();
                      if (next != _addPresent && next % 5 == 0) LloydHaptics.selection();
                      setState(() => _addPresent = next);
                    },
                  ),
                  const SizedBox(height: 8),
                  Divider(color: tokens.hairline, height: 1),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Future classes missed', style: Theme.of(context).textTheme.titleMedium),
                      Text(
                        '+$_addAbsent',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: _addAbsent > 0 ? colors.critical : tokens.ink,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: colors.critical,
                      thumbColor: colors.critical,
                      overlayColor: colors.critical.withValues(alpha: 0.14),
                    ),
                    child: Slider(
                      value: _addAbsent.toDouble(),
                      max: 40,
                      divisions: 40,
                      onChanged: (v) {
                        final next = v.round();
                        if (next != _addAbsent && next % 5 == 0) LloydHaptics.selection();
                        setState(() => _addAbsent = next);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScenarioButton extends StatelessWidget {
  const _ScenarioButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    return Material(
      color: tokens.plate,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () {
          LloydHaptics.selection();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: tokens.hairline),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: tokens.ink,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      ),
    );
  }
}
