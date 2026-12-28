import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/lloyd_theme.dart';

/// Official Material 3 Expressive spring physics tokens.
/// Split between Spatial (movement, scale, shape morph) and Effects (opacity, color).
abstract final class LloydSprings {
  /// Quick responsive micro-interaction (chips, toggles, button release, nav pill).
  static SpringDescription get spatialFast =>
      SpringDescription.withDampingRatio(mass: 1.0, stiffness: 800.0, ratio: 0.62);

  /// Standard layout / sheet / card settle.
  static SpringDescription get spatialDefault =>
      SpringDescription.withDampingRatio(mass: 1.0, stiffness: 380.0, ratio: 0.80);

  /// Calm full-screen transitions & hero morphs.
  static SpringDescription get spatialSlow =>
      SpringDescription.withDampingRatio(mass: 1.0, stiffness: 200.0, ratio: 0.84);

  /// Tactile playful bounce for milestone seals & spring interactive highlights.
  static SpringDescription get spatialPlayful =>
      SpringDescription.withDampingRatio(mass: 0.9, stiffness: 340.0, ratio: 0.50);

  /// Non-bouncing effects spring for color / opacity transitions.
  static SpringDescription get effectsDefault =>
      SpringDescription.withDampingRatio(mass: 1.0, stiffness: 1600.0, ratio: 1.0);
}

/// Velocity-preserving spring-physics tactile press response.
class SpringScalePress extends StatefulWidget {
  const SpringScalePress({
    super.key,
    required this.child,
    required this.onTap,
    this.pressedScale = 0.968,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback onTap;
  final double pressedScale;
  final bool enabled;

  @override
  State<SpringScalePress> createState() => _SpringScalePressState();
}

class _SpringScalePressState extends State<SpringScalePress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController.unbounded(vsync: this, value: 1.0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  void _springTo(double target) {
    if (_reduceMotion) {
      _ctrl.value = target;
      return;
    }
    _ctrl.animateWith(
      SpringSimulation(LloydSprings.spatialFast, _ctrl.value, target, _ctrl.velocity),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _springTo(widget.pressedScale),
      onTapCancel: () => _springTo(1.0),
      onTapUp: (_) => _springTo(1.0),
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, child) => Transform.scale(
          scale: _ctrl.value.clamp(0.88, 1.06),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Smooth tabular rolling numeric counter honoring reduced-motion settings.
class AnimatedNumberRoll extends StatelessWidget {
  const AnimatedNumberRoll({
    super.key,
    required this.value,
    required this.formatter,
    this.style,
    this.duration = const Duration(milliseconds: 520),
    this.tabular = true,
  });

  final double value;
  final String Function(double) formatter;
  final TextStyle? style;
  final Duration duration;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final mergedStyle = (style ?? const TextStyle()).copyWith(
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : const [],
    );
    if (reduce) {
      return Text(formatter(value), style: mergedStyle);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text(formatter(v), style: mergedStyle),
    );
  }
}

/// Parametric organic shape morphing between rounded polygon, squircle, and scalloped seal.
/// Pure vector Path interpolation — zero external deps, zero MaskFilter.blur passes.
class ExpressiveShapeMorph extends StatelessWidget {
  const ExpressiveShapeMorph({
    super.key,
    required this.morph,
    required this.size,
    required this.fillColor,
    this.strokeColor,
    this.strokeWidth = 1.0,
    this.lobes = 8,
    this.child,
  });

  /// 0.0 = crisp superellipse/squircle, 1.0 = soft scalloped petal seal.
  final double morph;
  final double size;
  final Color fillColor;
  final Color? strokeColor;
  final double strokeWidth;
  final int lobes;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ExpressiveShapePainter(
          morph: morph.clamp(0.0, 1.0),
          fillColor: fillColor,
          strokeColor: strokeColor,
          strokeWidth: strokeWidth,
          lobes: lobes,
        ),
        child: child != null ? Center(child: child) : null,
      ),
    );
  }
}

class _ExpressiveShapePainter extends CustomPainter {
  const _ExpressiveShapePainter({
    required this.morph,
    required this.fillColor,
    this.strokeColor,
    required this.strokeWidth,
    required this.lobes,
  });

  final double morph;
  final Color fillColor;
  final Color? strokeColor;
  final double strokeWidth;
  final int lobes;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final baseR = math.min(size.width, size.height) * 0.45;
    const steps = 96;
    final path = Path();

    for (var i = 0; i <= steps; i++) {
      final a = (i / steps) * math.pi * 2;
      final ca = math.cos(a);
      final sa = math.sin(a);
      // Superellipse n=4.2 radius approximation blended with organic petal wave.
      const n = 4.0;
      final squircleR = baseR / math.pow(math.pow(ca.abs(), n) + math.pow(sa.abs(), n), 1.0 / n);
      final petalR = baseR * (0.94 + 0.085 * math.cos(lobes * a));
      final r = squircleR * (1.0 - morph) + petalR * morph;
      final x = cx + ca * r;
      final y = cy + sa * r;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    canvas.drawPath(path, Paint()..color = fillColor);
    if (strokeColor != null && strokeWidth > 0) {
      canvas.drawPath(
        path,
        Paint()
          ..color = strokeColor!
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ExpressiveShapePainter old) =>
      old.morph != morph ||
      old.fillColor != fillColor ||
      old.strokeColor != strokeColor ||
      old.lobes != lobes;
}

/// Precision instrument arc dial with radial graduation ticks and an exact target notch.
class ThresholdArcDial extends StatelessWidget {
  const ThresholdArcDial({
    super.key,
    required this.percentage,
    this.goalPercentage,
    required this.activeColor,
    this.size = 112,
    this.strokeWidth = 7.5,
    this.showTicks = true,
    this.centerLabel,
  });

  final double? percentage;
  final int? goalPercentage;
  final Color activeColor;
  final double size;
  final double strokeWidth;
  final bool showTicks;
  final Widget? centerLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final targetFrac = ((percentage ?? 0.0).clamp(0.0, 100.0)) / 100.0;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: reduce ? targetFrac : 0.0, end: targetFrac),
            duration: reduce ? Duration.zero : const Duration(milliseconds: 680),
            curve: Curves.easeOutCubic,
            builder: (_, val, _) => CustomPaint(
              size: Size(size, size),
              painter: _ThresholdArcDialPainter(
                progress: val,
                hasData: percentage != null,
                goalFrac: goalPercentage != null ? (goalPercentage!.clamp(0, 100) / 100.0) : null,
                activeColor: activeColor,
                trackColor: tokens.railTrack,
                tickColor: tokens.hairlineStrong,
                pinColor: tokens.ink,
                strokeWidth: strokeWidth,
                showTicks: showTicks,
              ),
            ),
          ),
          ?centerLabel,
        ],
      ),
    );
  }
}

class _ThresholdArcDialPainter extends CustomPainter {
  const _ThresholdArcDialPainter({
    required this.progress,
    required this.hasData,
    required this.goalFrac,
    required this.activeColor,
    required this.trackColor,
    required this.tickColor,
    required this.pinColor,
    required this.strokeWidth,
    required this.showTicks,
  });

  final double progress;
  final bool hasData;
  final double? goalFrac;
  final Color activeColor;
  final Color trackColor;
  final Color tickColor;
  final Color pinColor;
  final double strokeWidth;
  final bool showTicks;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth - 6) / 2;

    if (showTicks && size.width >= 52) {
      final tickPaint = Paint()
        ..color = tickColor.withValues(alpha: 0.34)
        ..strokeWidth = 0.9
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 20; i++) {
        final angle = -math.pi / 2 + (i / 20) * math.pi * 2;
        final major = i % 5 == 0;
        final outer = radius + strokeWidth * 0.50 + 2.0;
        final inner = outer - (major ? 4.0 : 2.2);
        canvas.drawLine(
          Offset(center.dx + math.cos(angle) * inner, center.dy + math.sin(angle) * inner),
          Offset(center.dx + math.cos(angle) * outer, center.dy + math.sin(angle) * outer),
          tickPaint,
        );
      }
    }

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    if (hasData && progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        Paint()
          ..color = activeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );
    }

    if (goalFrac != null) {
      final gAngle = -math.pi / 2 + math.pi * 2 * goalFrac!;
      final inner = radius - strokeWidth * 0.62;
      final outer = radius + strokeWidth * 0.66;
      canvas.drawLine(
        Offset(center.dx + math.cos(gAngle) * inner, center.dy + math.sin(gAngle) * inner),
        Offset(center.dx + math.cos(gAngle) * outer, center.dy + math.sin(gAngle) * outer),
        Paint()
          ..color = pinColor
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ThresholdArcDialPainter old) =>
      old.progress != progress ||
      old.hasData != hasData ||
      old.goalFrac != goalFrac ||
      old.activeColor != activeColor ||
      old.trackColor != trackColor ||
      old.pinColor != pinColor;
}

/// Editorial interactive attendance trajectory curve for Simulator & Subject Detail.
/// Plots cumulative percentage from baseline across upcoming attended/missed classes,
/// sliced by a dashed horizontal target threshold rule.
class ProjectionCurveChart extends StatelessWidget {
  const ProjectionCurveChart({
    super.key,
    required this.baselinePresent,
    required this.baselineTotal,
    required this.addPresent,
    required this.addAbsent,
    required this.goalPercentage,
    this.height = 148,
  });

  final int baselinePresent;
  final int baselineTotal;
  final int addPresent;
  final int addAbsent;
  final int goalPercentage;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = context.attendanceColors;
    final tokens = context.surfaceTokens;

    final points = <double>[];
    if (baselineTotal > 0) {
      points.add((baselinePresent / baselineTotal) * 100.0);
    } else {
      points.add(0.0);
    }
    var curP = baselinePresent;
    var curT = baselineTotal;
    for (var i = 0; i < addPresent; i++) {
      curP += 1;
      curT += 1;
      points.add(curT > 0 ? (curP / curT) * 100.0 : 0.0);
    }
    for (var i = 0; i < addAbsent; i++) {
      curT += 1;
      points.add(curT > 0 ? (curP / curT) * 100.0 : 0.0);
    }
    if (points.length == 1) {
      points.add(points.first);
    }

    final finalPct = points.last;
    final isSafe = finalPct >= goalPercentage;
    final lineColor = isSafe ? scheme.onSurface : colors.critical;

    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _ProjectionCurvePainter(
          points: points,
          goal: goalPercentage.toDouble(),
          lineColor: lineColor,
          goalColor: tokens.inkMuted,
          gridColor: tokens.hairline,
          fillColor: (isSafe ? scheme.primary : colors.critical).withValues(
            alpha: scheme.brightness == Brightness.dark ? 0.14 : 0.08,
          ),
          labelStyle: TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: tokens.inkMuted,
          ),
          dotInnerColor: tokens.plate,
        ),
      ),
    );
  }
}

class _ProjectionCurvePainter extends CustomPainter {
  const _ProjectionCurvePainter({
    required this.points,
    required this.goal,
    required this.lineColor,
    required this.goalColor,
    required this.gridColor,
    required this.fillColor,
    required this.labelStyle,
    required this.dotInnerColor,
  });

  final List<double> points;
  final double goal;
  final Color lineColor;
  final Color goalColor;
  final Color gridColor;
  final Color fillColor;
  final TextStyle labelStyle;
  final Color dotInnerColor;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 36.0;
    const rightPad = 10.0;
    const topPad = 14.0;
    const bottomPad = 22.0;
    final plotW = math.max(10.0, size.width - leftPad - rightPad);
    final plotH = math.max(10.0, size.height - topPad - bottomPad);

    final rawMin = math.min(goal - 10, points.reduce(math.min) - 6);
    final rawMax = math.max(goal + 10, points.reduce(math.max) + 6);
    final minY = ((rawMin / 10.0).floor() * 10.0).clamp(0.0, 80.0);
    final maxY = ((rawMax / 10.0).ceil() * 10.0).clamp(minY + 20.0, 100.0);
    final midY = ((minY + maxY) / 2.0 / 5.0).round() * 5.0;

    double yFor(double v) => topPad + plotH * (1.0 - ((v - minY) / (maxY - minY)).clamp(0.0, 1.0));
    double xFor(int idx) => leftPad + plotW * (idx / math.max(1, points.length - 1));

    // Clean rounded horizontal reference gridlines.
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.8;
    for (final tick in [minY, midY, maxY]) {
      final y = yFor(tick);
      canvas.drawLine(Offset(leftPad, y), Offset(size.width - rightPad, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(text: '${tick.round()}%', style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    // Dashed target threshold line with crisp inline goal tag.
    final gy = yFor(goal);
    final dashPaint = Paint()
      ..color = goalColor.withValues(alpha: 0.72)
      ..strokeWidth = 1.2;
    for (var x = leftPad; x < size.width - rightPad; x += 8) {
      canvas.drawLine(Offset(x, gy), Offset(math.min(x + 4, size.width - rightPad), gy), dashPaint);
    }
    final goalLbl = TextPainter(
      text: TextSpan(
        text: 'Goal ${goal.round()}%',
        style: labelStyle.copyWith(fontSize: 9.5, fontWeight: FontWeight.w700, color: goalColor),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final goalLblOnTop = gy > topPad + 14;
    final goalLblX = size.width - rightPad - goalLbl.width - 2;
    final goalLblY = goalLblOnTop ? gy - goalLbl.height - 3 : gy + 3;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(goalLblX - 4, goalLblY - 1, goalLbl.width + 8, goalLbl.height + 2),
        const Radius.circular(4),
      ),
      Paint()..color = dotInnerColor.withValues(alpha: 0.90),
    );
    goalLbl.paint(canvas, Offset(goalLblX, goalLblY));

    // Smooth curve path.
    final linePath = Path();
    final fillPath = Path();
    for (var i = 0; i < points.length; i++) {
      final x = xFor(i);
      final y = yFor(points[i]);
      if (i == 0) {
        linePath.moveTo(x, y);
        fillPath.moveTo(x, topPad + plotH);
        fillPath.lineTo(x, y);
      } else {
        final prevX = xFor(i - 1);
        final prevY = yFor(points[i - 1]);
        final midX = (prevX + x) / 2;
        linePath.cubicTo(midX, prevY, midX, y, x, y);
        fillPath.cubicTo(midX, prevY, midX, y, x, y);
      }
    }
    fillPath.lineTo(xFor(points.length - 1), topPad + plotH);
    fillPath.close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [fillColor, fillColor.withValues(alpha: 0.0)],
        ).createShader(Rect.fromLTWH(leftPad, topPad, plotW, plotH)),
    );
    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Start anchor & active end point.
    final startPt = Offset(xFor(0), yFor(points.first));
    final endPt = Offset(xFor(points.length - 1), yFor(points.last));
    canvas.drawCircle(startPt, 3.2, Paint()..color = goalColor);
    canvas.drawCircle(endPt, 5.2, Paint()..color = lineColor);
    canvas.drawCircle(endPt, 2.4, Paint()..color = dotInnerColor);

    // Subtle x-axis caption.
    final startLbl = TextPainter(text: TextSpan(text: 'Now', style: labelStyle), textDirection: TextDirection.ltr)
      ..layout();
    startLbl.paint(canvas, Offset(leftPad, size.height - startLbl.height));
    final steps = points.length - 1;
    final flat = points.length == 2 && (points[0] - points[1]).abs() < 0.001;
    final endText = flat
        ? 'No change'
        : (steps == 1 ? '+1 class' : '+$steps classes');
    final endLbl = TextPainter(
      text: TextSpan(text: endText, style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    endLbl.paint(canvas, Offset(size.width - rightPad - endLbl.width, size.height - endLbl.height));
  }

  @override
  bool shouldRepaint(covariant _ProjectionCurvePainter old) =>
      old.points != points || old.goal != goal || old.lineColor != lineColor || old.gridColor != gridColor;
}

/// Full-width editorial bar distribution strip derived strictly from live per-subject percentages.
/// Evenly spans the full container width regardless of subject count (4 or 14) with a crisp
/// dashed goal line and subtle mineral alert dots only on below-goal courses.
class AttendanceRhythmStrip extends StatelessWidget {
  const AttendanceRhythmStrip({
    super.key,
    required this.percentages,
    required this.goalPercentage,
    this.height = 30,
  });

  final List<double> percentages;
  final int goalPercentage;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (percentages.isEmpty) return const SizedBox.shrink();
    final tokens = context.surfaceTokens;
    final colors = context.attendanceColors;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _RhythmStripPainter(
          values: percentages,
          goal: goalPercentage.toDouble(),
          aboveColor: tokens.ink.withValues(alpha: 0.80),
          belowColor: colors.borderline.withValues(alpha: 0.55),
          criticalColor: colors.critical.withValues(alpha: 0.65),
          criticalDotColor: colors.critical,
          borderlineDotColor: colors.borderline,
          trackColor: tokens.hairline,
          goalColor: tokens.inkMuted,
          labelStyle: TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: tokens.inkMuted,
          ),
        ),
      ),
    );
  }
}

class _RhythmStripPainter extends CustomPainter {
  const _RhythmStripPainter({
    required this.values,
    required this.goal,
    required this.aboveColor,
    required this.belowColor,
    required this.criticalColor,
    required this.criticalDotColor,
    required this.borderlineDotColor,
    required this.trackColor,
    required this.goalColor,
    required this.labelStyle,
  });

  final List<double> values;
  final double goal;
  final Color aboveColor;
  final Color belowColor;
  final Color criticalColor;
  final Color criticalDotColor;
  final Color borderlineDotColor;
  final Color trackColor;
  final Color goalColor;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    const topPad = 7.0;
    const labelGutter = 32.0;
    final chartW = math.max(12.0, size.width - labelGutter);
    final barAreaH = math.max(8.0, size.height - topPad);

    final gy = topPad + barAreaH * (1.0 - (goal.clamp(0, 100) / 100.0));
    final dashPaint = Paint()
      ..color = goalColor.withValues(alpha: 0.50)
      ..strokeWidth = 0.9;
    for (var x = 0.0; x < chartW; x += 6) {
      canvas.drawLine(Offset(x, gy), Offset(math.min(x + 3, chartW), gy), dashPaint);
    }

    final goalTag = TextPainter(
      text: TextSpan(text: '${goal.round()}%', style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    goalTag.paint(
      canvas,
      Offset(size.width - goalTag.width, (gy - goalTag.height / 2).clamp(0.0, size.height - goalTag.height)),
    );

    final count = values.length;
    final gap = count <= 6 ? 8.0 : 5.0;
    final barW = math.max(4.0, (chartW - gap * (count - 1)) / count);
    final r = Radius.circular(math.min(5.0, barW * 0.35));

    for (var i = 0; i < count; i++) {
      final v = values[i].clamp(0.0, 100.0);
      final x = i * (barW + gap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(x, topPad, x + barW, size.height), r),
        Paint()..color = trackColor.withValues(alpha: 0.55),
      );
      final fillTop = math.min(
        topPad + barAreaH * (1.0 - (v / 100.0)),
        size.height - 3.0,
      );
      final isBelow = v < goal;
      final isCritical = v < (goal - 5.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(x, fillTop, x + barW, size.height), r),
        Paint()..color = !isBelow ? aboveColor : (isCritical ? criticalColor : belowColor),
      );
      if (isBelow) {
        canvas.drawCircle(
          Offset(x + barW / 2, math.max(2.5, fillTop - 4.0)),
          2.1,
          Paint()..color = isCritical ? criticalDotColor : borderlineDotColor,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RhythmStripPainter old) =>
      old.values != values ||
      old.goal != goal ||
      old.aboveColor != aboveColor ||
      old.criticalDotColor != criticalDotColor ||
      old.borderlineDotColor != borderlineDotColor;
}
