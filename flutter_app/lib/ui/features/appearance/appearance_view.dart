import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/attendance_models.dart';
import '../../core/haptics/lloyd_haptics.dart';
import '../../core/providers.dart';
import '../../core/theme/lloyd_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/shared_widgets.dart';
import '../dashboard/home_layout_picker.dart';

/// Dedicated Appearance & Tactile Feel page.
/// Features a live miniature Dashboard preview card updating instantaneously
/// across Light, Obsidian Dark, System, Dynamic Material You, 4 Home layouts,
/// and all 6 curated palettes.
class AppearanceView extends ConsumerWidget {
  const AppearanceView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final palette = ref.watch(appPaletteProvider);
    final useDynamic = ref.watch(dynamicColorProvider);
    final haptics = ref.watch(hapticsEnabledProvider);
    final goal = ref.watch(targetGoalProvider);
    final scheme = Theme.of(context).colorScheme;
    final tokens = context.surfaceTokens;

    const previewPct = 82.4;
    final previewHealth = previewPct >= goal ? AttendanceHealth.healthy : AttendanceHealth.borderline;
    final modeLabel = switch (themeMode) {
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
      ThemeMode.system => 'System',
    };

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(title: const Text('Appearance')),
      body: Scrollbar(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            BottomPadding.of(context, minimum: 32),
          ),
          children: [
            // Live miniature Dashboard preview stage
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: tokens.plate,
                borderRadius: BorderRadius.circular(LloydBrand.radiusExtraLarge),
                border: Border.all(color: tokens.hairline, width: 1),
                boxShadow: context.pulseGradients.depthShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        useDynamic ? 'Dynamic You' : palette.label,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(color: tokens.ink),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: tokens.recessed,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: tokens.hairline),
                        ),
                        child: Text(
                          modeLabel,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: tokens.ink,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      AttendanceRingGauge(
                        percentage: const AttendancePercentageValue(previewPct),
                        health: previewHealth,
                        goalPercentage: goal,
                        size: 62,
                        strokeWidth: 6,
                        showLabel: false,
                        monochrome: true,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Text(
                                  '82.4%',
                                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                        color: tokens.ink,
                                        fontSize: 24,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.8,
                                      ),
                                ),
                                StatusBadge(
                                  label: previewHealth == AttendanceHealth.healthy ? 'On track' : 'Below',
                                  health: previewHealth,
                                  quiet: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ThresholdRail(
                              percentage: previewPct,
                              goalPercentage: goal,
                              color: tokens.railFillNeutral,
                              height: 5.5,
                              showPinLabel: true,
                              showTicks: true,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Divider(color: tokens.hairline, height: 1),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _SwatchDot(color: tokens.ink),
                      const SizedBox(width: 6),
                      _SwatchDot(color: scheme.primary),
                      const SizedBox(width: 6),
                      _SwatchDot(color: scheme.secondary),
                      const SizedBox(width: 6),
                      _SwatchDot(color: tokens.canvas, bordered: true),
                      const Spacer(),
                      Text(
                        'Live theme preview',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.inkMuted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),
            const SectionLabel(title: 'Home layout'),
            const HomeLayoutSelectorGrid(),
            const SizedBox(height: 26),
            const SectionLabel(title: 'Brightness'),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_outlined, size: 17),
                    label: Text('Light'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_outlined, size: 17),
                    label: Text('Dark'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto_outlined, size: 17),
                    label: Text('System'),
                  ),
                ],
                selected: {themeMode},
                onSelectionChanged: (sel) {
                  LloydHaptics.selection();
                  ref.read(themeModeProvider.notifier).setMode(sel.first);
                },
              ),
            ),
            const SizedBox(height: 24),
            const SectionLabel(title: 'Color system'),
            Material(
              color: tokens.plate,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
                side: BorderSide(color: tokens.hairline),
              ),
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LloydBrand.radiusLarge)),
                title: const Text('Dynamic Material You'),
                subtitle: const Text('Adapt colors from your wallpaper (Android 12+)'),
                value: useDynamic,
                onChanged: (v) {
                  LloydHaptics.tap();
                  ref.read(dynamicColorProvider.notifier).setEnabled(v);
                },
              ),
            ),
            const SizedBox(height: 18),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 220),
              opacity: useDynamic ? 0.42 : 1.0,
              child: IgnorePointer(
                ignoring: useDynamic,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionLabel(title: 'Editorial palettes'),
                    for (var i = 0; i < AppPalette.values.length; i += 2) ...[
                      Row(
                        children: [
                          for (var j = 0; j < 2; j++) ...[
                            if (i + j < AppPalette.values.length)
                              Expanded(
                                child: Builder(builder: (_) {
                                  final p = AppPalette.values[i + j];
                                  final selected = palette == p;
                                  final pLight = LloydTheme.light(p).colorScheme;
                                  final pDark = LloydTheme.dark(p).colorScheme;
                                  return TactilePress(
                                    onTap: () {
                                      LloydHaptics.selection();
                                      ref.read(appPaletteProvider.notifier).setPalette(p);
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 200),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                      decoration: BoxDecoration(
                                        color: tokens.plate,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: selected ? tokens.ink : tokens.hairline,
                                          width: selected ? 1.8 : 1.0,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                width: 14,
                                                height: 14,
                                                decoration: BoxDecoration(
                                                  color: pLight.surface,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: Theme.of(context).brightness == Brightness.dark
                                                        ? Colors.white.withValues(alpha: 0.25)
                                                        : Colors.black.withValues(alpha: 0.16),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Container(
                                                width: 14,
                                                height: 14,
                                                decoration: BoxDecoration(
                                                  color: pDark.surface,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: Theme.of(context).brightness == Brightness.dark
                                                        ? Colors.white.withValues(alpha: 0.36)
                                                        : Colors.black.withValues(alpha: 0.20),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Container(
                                                width: 14,
                                                height: 14,
                                                decoration: BoxDecoration(
                                                  color: Theme.of(context).brightness == Brightness.dark
                                                      ? pDark.primary
                                                      : pLight.primary,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Container(
                                                width: 14,
                                                height: 14,
                                                decoration: BoxDecoration(
                                                  color: p.swatchAccent,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const Spacer(),
                                              if (selected)
                                                Icon(Icons.check_rounded, size: 16, color: tokens.ink),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            p.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                                  color: tokens.ink,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              )
                            else
                              const Expanded(child: SizedBox.shrink()),
                            if (j == 0) const SizedBox(width: 10),
                          ],
                        ],
                      ),
                      if (i + 2 < AppPalette.values.length) const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            const SectionLabel(title: 'Interaction & feel'),
            Material(
              color: tokens.plate,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
                side: BorderSide(color: tokens.hairline),
              ),
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LloydBrand.radiusLarge)),
                title: const Text('Haptic feedback'),
                subtitle: const Text('Subtle vibrations on tabs, goals, and taps'),
                value: haptics,
                onChanged: (v) => ref.read(hapticsEnabledProvider.notifier).setEnabled(v),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwatchDot extends StatelessWidget {
  const _SwatchDot({required this.color, this.bordered = false});

  final Color color;
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 13,
      height: 13,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: bordered ? Border.all(color: context.surfaceTokens.hairlineStrong) : null,
      ),
    );
  }
}
