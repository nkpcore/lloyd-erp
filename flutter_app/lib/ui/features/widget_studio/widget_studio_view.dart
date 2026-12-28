import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/services/widget_sync_service.dart';
import '../../../domain/models/attendance_models.dart';
import '../../core/haptics/lloyd_haptics.dart';
import '../../core/providers.dart';
import '../../core/theme/lloyd_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/shared_widgets.dart';
import '../dashboard/dashboard_view_model.dart';

class WidgetStudioView extends ConsumerStatefulWidget {
  const WidgetStudioView({super.key});

  @override
  ConsumerState<WidgetStudioView> createState() => _WidgetStudioViewState();
}

class _WidgetStudioViewState extends ConsumerState<WidgetStudioView> {
  MiniWidgetStyle _style = const MiniWidgetStyle();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final loaded = await ref.read(widgetSyncServiceProvider).loadStyle();
      if (mounted) setState(() => _style = loaded);
    });
  }

  Future<void> _apply({bool pinAfter = false}) async {
    if (_saving) return;
    setState(() => _saving = true);
    LloydHaptics.confirm();
    try {
      final overall = ref.read(dashboardViewModelProvider).overall;
      final goal = ref.read(targetGoalProvider);
      final svc = ref.read(widgetSyncServiceProvider);
      await svc.saveStyle(_style);
      await svc.pushSnapshot(overall: overall, targetGoal: goal);
      if (pinAfter) {
        final pinned = await svc.requestPinWidget();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                pinned
                    ? 'Confirm placement in your launcher.'
                    : 'Saved. Long-press your home screen → Widgets → Lloyd Attendance.',
              ),
            ),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Mini widget updated.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final overall = ref.watch(dashboardViewModelProvider).overall;
    final goal = ref.watch(targetGoalProvider);
    final tokens = context.surfaceTokens;

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(title: const Text('Widget studio')),
      body: Scrollbar(
        child: ListView(
          // Edge-to-edge outer scroll view so the horizontal glass-tint strip
          // scrolls right to the screen edge and reveals Obsidian peeking in.
          padding: EdgeInsets.fromLTRB(
            0,
            8,
            0,
            BottomPadding.of(context, minimum: 32),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 184,
                    decoration: BoxDecoration(
                      color: tokens.recessed,
                      borderRadius: BorderRadius.circular(LloydBrand.radiusExtraLarge),
                      border: Border.all(color: tokens.hairline),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: CustomPaint(
                      painter: _DotGridPainter(dotColor: tokens.hairlineStrong.withValues(alpha: 0.45)),
                      child: Center(
                        child: _MiniCapsulePreview(
                          style: _style,
                          overall: overall,
                          goal: goal,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Minimal 3×1 / 2×2 capsule · Tap opens app',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.inkMuted),
                  ),
                  const SizedBox(height: 24),
                  const SectionLabel(title: 'Glass tint'),
                ],
              ),
            ),
            SizedBox(
              height: 68,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: MiniWidgetTint.values.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final tint = MiniWidgetTint.values[idx];
                  final selected = _style.tint == tint;
                  final pal = _miniPalette(tint);
                  return TactilePress(
                    onTap: () {
                      LloydHaptics.selection();
                      setState(() => _style = _style.copyWith(tint: tint));
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 74,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [pal.start, pal.end],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: selected ? tokens.ink : pal.border,
                          width: selected ? 2.2 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(color: pal.healthy, shape: BoxShape.circle),
                          ),
                          Text(
                            tint.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'SchibstedGrotesk',
                              color: pal.ink,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 24),
                  const SectionLabel(title: 'Elements'),
                  Material(
                    color: tokens.plate,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
                      side: BorderSide(color: tokens.hairline),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: const Text('Status dot'),
                          value: _style.showDot,
                          onChanged: (v) {
                            LloydHaptics.tap();
                            setState(() => _style = _style.copyWith(showDot: v));
                          },
                        ),
                        Divider(color: tokens.hairline, height: 1, indent: 16, endIndent: 16),
                        SwitchListTile(
                          title: const Text('Goal progress bar'),
                          value: _style.showBar,
                          onChanged: (v) {
                            LloydHaptics.tap();
                            setState(() => _style = _style.copyWith(showBar: v));
                          },
                        ),
                        Divider(color: tokens.hairline, height: 1, indent: 16, endIndent: 16),
                        SwitchListTile(
                          title: const Text('Refresh icon'),
                          value: _style.showRefresh,
                          onChanged: (v) {
                            LloydHaptics.tap();
                            setState(() => _style = _style.copyWith(showRefresh: v));
                          },
                        ),
                        Divider(color: tokens.hairline, height: 1, indent: 16, endIndent: 16),
                        SwitchListTile(
                          title: const Text('Show decimal (e.g. 75.4%)'),
                          value: _style.showDecimal,
                          onChanged: (v) {
                            LloydHaptics.tap();
                            setState(() => _style = _style.copyWith(showDecimal: v));
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _saving ? null : () => _apply(pinAfter: false),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    icon: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.check_rounded),
                    label: const Text('Apply mini widget'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : () => _apply(pinAfter: true),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    icon: const Icon(Icons.add_to_home_screen_rounded),
                    label: const Text('Pin to home screen'),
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

class _DotGridPainter extends CustomPainter {
  const _DotGridPainter({required this.dotColor});
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = dotColor;
    const step = 18.0;
    for (var y = step / 2; y < size.height; y += step) {
      for (var x = step / 2; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.0, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotGridPainter old) => old.dotColor != dotColor;
}

class _MiniPalette {
  const _MiniPalette({
    required this.start,
    required this.end,
    required this.border,
    required this.ink,
    required this.track,
    required this.healthy,
    required this.borderline,
    required this.critical,
  });

  final Color start;
  final Color end;
  final Color border;
  final Color ink;
  final Color track;
  final Color healthy;
  final Color borderline;
  final Color critical;
}

_MiniPalette _miniPalette(MiniWidgetTint tint) => switch (tint) {
      MiniWidgetTint.mint => const _MiniPalette(
          start: Color(0xF0E2EFEA),
          end: Color(0xE8CBE2DA),
          border: Color(0x90FFFFFF),
          ink: Color(0xFF132D26),
          track: Color(0x28132D26),
          healthy: Color(0xFF245D51),
          borderline: Color(0xFF915714),
          critical: Color(0xFF9E3D38),
        ),
      MiniWidgetTint.amber => const _MiniPalette(
          start: Color(0xF0FBF0DC),
          end: Color(0xE8F1DFBC),
          border: Color(0x90FFFFFF),
          ink: Color(0xFF2C2008),
          track: Color(0x262C2008),
          healthy: Color(0xFF245D51),
          borderline: Color(0xFF915714),
          critical: Color(0xFF9E3D38),
        ),
      MiniWidgetTint.sky => const _MiniPalette(
          start: Color(0xF0E4EBF7),
          end: Color(0xE8CDD9EE),
          border: Color(0x90FFFFFF),
          ink: Color(0xFF142038),
          track: Color(0x24142038),
          healthy: Color(0xFF245D51),
          borderline: Color(0xFF915714),
          critical: Color(0xFF9E3D38),
        ),
      MiniWidgetTint.obsidian => const _MiniPalette(
          start: Color(0xF215171B),
          end: Color(0xEC0D0E11),
          border: Color(0x28FFFFFF),
          ink: Color(0xFFF2F3F5),
          track: Color(0x30FFFFFF),
          healthy: Color(0xFF7CB7A8),
          borderline: Color(0xFFDAB46E),
          critical: Color(0xFFDC8D88),
        ),
      MiniWidgetTint.pearl => const _MiniPalette(
          start: Color(0xF2FFFFFF),
          end: Color(0xEAF2EFE9),
          border: Color(0xB0FFFFFF),
          ink: Color(0xFF141517),
          track: Color(0x20141517),
          healthy: Color(0xFF245D51),
          borderline: Color(0xFF915714),
          critical: Color(0xFF9E3D38),
        ),
    };

class _MiniCapsulePreview extends StatelessWidget {
  const _MiniCapsulePreview({
    required this.style,
    required this.overall,
    required this.goal,
  });

  final MiniWidgetStyle style;
  final OverallAttendance overall;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final pal = _miniPalette(style.tint);
    final pctVal = overall.percentage.numericValue;
    final hasData = pctVal != null;
    final label = !hasData
        ? '--%'
        : (style.showDecimal ? '${pctVal.toStringAsFixed(1)}%' : '${pctVal.round()}%');
    final health = AttendanceHealth.fromPercentage(
      overall.percentage,
      borderlineThreshold: (goal - 5).clamp(0, 100).toDouble(),
      healthyThreshold: goal.toDouble(),
    );
    final dotColor = switch (health) {
      AttendanceHealth.healthy => pal.healthy,
      AttendanceHealth.borderline => pal.borderline,
      AttendanceHealth.critical => pal.critical,
      AttendanceHealth.unrecorded => pal.ink.withValues(alpha: 0.45),
    };

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      width: 214,
      padding: const EdgeInsets.fromLTRB(18, 14, 15, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [pal.start, pal.end],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: pal.border, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (style.showDot) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                ),
                const SizedBox(width: 9),
              ],
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'SchibstedGrotesk',
                    color: pal.ink,
                    fontSize: 32,
                    height: 1.0,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.2,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (style.showRefresh)
                Icon(Icons.refresh_rounded, size: 17, color: pal.ink.withValues(alpha: 0.85)),
            ],
          ),
          if (style.showBar) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 7,
              width: double.infinity,
              child: CustomPaint(
                painter: _MiniBarPainter(
                  pct: pctVal ?? 0,
                  goal: goal.toDouble(),
                  hasData: hasData,
                  fill: pal.ink,
                  track: pal.track,
                  pin: dotColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniBarPainter extends CustomPainter {
  const _MiniBarPainter({
    required this.pct,
    required this.goal,
    required this.hasData,
    required this.fill,
    required this.track,
    required this.pin,
  });

  final double pct;
  final double goal;
  final bool hasData;
  final Color fill;
  final Color track;
  final Color pin;

  @override
  void paint(Canvas canvas, Size size) {
    final top = size.height * 0.25;
    final bottom = size.height * 0.75;
    final r = Radius.circular((bottom - top) / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(0, top, size.width, bottom), r),
      Paint()..color = track,
    );
    if (hasData && pct > 0) {
      final w = math.max(size.width * (pct.clamp(0, 100) / 100), size.height * 0.5);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(0, top, math.min(w, size.width), bottom), r),
        Paint()..color = fill,
      );
    }
    final gx = (size.width * (goal.clamp(0, 100) / 100)).clamp(2.0, size.width - 2.0);
    canvas.drawLine(
      Offset(gx, 0),
      Offset(gx, size.height),
      Paint()
        ..color = pin
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniBarPainter old) =>
      old.pct != pct || old.goal != goal || old.hasData != hasData || old.fill != fill;
}
