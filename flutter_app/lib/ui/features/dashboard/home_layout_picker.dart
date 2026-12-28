import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics/lloyd_haptics.dart';
import '../../core/providers.dart';
import '../../core/theme/lloyd_theme.dart';
import '../../core/widgets/shared_widgets.dart';

/// 2×2 visual wireframe selector for the 4 distinct Homepage layouts.
/// Reused inside [AppearanceView] and [showHomeLayoutSheet].
class HomeLayoutSelectorGrid extends ConsumerWidget {
  const HomeLayoutSelectorGrid({super.key, this.onPicked});

  final ValueChanged<HomeLayout>? onPicked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(homeLayoutProvider);
    final tokens = context.surfaceTokens;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < HomeLayout.values.length; i += 2) ...[
          Row(
            children: [
              for (var j = 0; j < 2; j++) ...[
                if (i + j < HomeLayout.values.length)
                  Expanded(
                    child: Builder(builder: (_) {
                      final layout = HomeLayout.values[i + j];
                      final selected = layout == active;
                      return TactilePress(
                        onTap: () {
                          LloydHaptics.selection();
                          ref.read(homeLayoutProvider.notifier).setLayout(layout);
                          onPicked?.call(layout);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(12),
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
                            children: [
                              Container(
                                height: 68,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: tokens.recessed,
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(color: tokens.hairline),
                                ),
                                child: CustomPaint(
                                  painter: _LayoutWireframePainter(
                                    layout: layout,
                                    ink: selected ? tokens.ink : tokens.inkMuted,
                                    muted: tokens.hairlineStrong,
                                    surface: tokens.plate,
                                    accent: Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 9),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      layout.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                            color: tokens.ink,
                                          ),
                                    ),
                                  ),
                                  if (selected)
                                    Icon(Icons.check_circle_rounded, size: 15, color: tokens.ink),
                                ],
                              ),
                              const SizedBox(height: 1),
                              Text(
                                layout.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: tokens.inkMuted,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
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
          if (i + 2 < HomeLayout.values.length) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

/// Modal bottom sheet allowing instant Homepage UI switching straight from Quick Actions.
Future<void> showHomeLayoutSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final tokens = sheetCtx.surfaceTokens;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Home layout', style: Theme.of(sheetCtx).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                'Choose how clean or visual your main attendance screen feels.',
                style: Theme.of(sheetCtx).textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
              ),
              const SizedBox(height: 16),
              HomeLayoutSelectorGrid(
                onPicked: (_) => Navigator.of(sheetCtx).pop(),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _LayoutWireframePainter extends CustomPainter {
  const _LayoutWireframePainter({
    required this.layout,
    required this.ink,
    required this.muted,
    required this.surface,
    required this.accent,
  });

  final HomeLayout layout;
  final Color ink;
  final Color muted;
  final Color surface;
  final Color accent;

  void _bar(Canvas canvas, double x, double y, double w, double h, Color color, [double r = 3]) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
      Paint()..color = color,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    switch (layout) {
      case HomeLayout.editorial:
        _bar(canvas, 10, 9, w - 20, 28, surface, 6);
        _bar(canvas, 16, 15, 34, 7, ink, 2);
        _bar(canvas, w - 34, 15, 16, 15, muted.withValues(alpha: 0.45), 5);
        _bar(canvas, 16, 28, w - 32, 3, ink.withValues(alpha: 0.65), 2);
        _bar(canvas, 10, 43, w - 20, 17, surface, 5);
        _bar(canvas, 16, 48, 44, 3, muted, 2);
        _bar(canvas, w - 32, 48, 16, 3, ink, 2);
        _bar(canvas, 16, 54, w - 32, 2.5, ink.withValues(alpha: 0.45), 2);
      case HomeLayout.minimal:
        _bar(canvas, 12, 10, 42, 10, ink, 3);
        canvas.drawCircle(Offset(w - 19, 15), 5.5, Paint()..color = muted.withValues(alpha: 0.45));
        _bar(canvas, 12, 26, w - 24, 2.8, ink.withValues(alpha: 0.72), 2);
        canvas.drawLine(Offset(12, 35), Offset(w - 12, 35), Paint()..color = muted.withValues(alpha: 0.65)..strokeWidth = 0.8);
        for (final y in [42.0, 53.0]) {
          _bar(canvas, 12, y, 48, 3.2, muted, 2);
          _bar(canvas, w - 28, y, 16, 3.2, ink, 2);
        }
      case HomeLayout.dial:
        final cx = w * 0.5;
        canvas.drawCircle(
          Offset(cx, 22),
          13,
          Paint()
            ..color = muted.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2,
        );
        canvas.drawArc(
          Rect.fromCircle(center: Offset(cx, 22), radius: 13),
          -1.57,
          4.4,
          false,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2
            ..strokeCap = StrokeCap.round,
        );
        final tw = (w - 26) / 2;
        _bar(canvas, 10, 41, tw, 19, surface, 5);
        _bar(canvas, 16 + tw, 41, tw, 19, surface, 5);
        _bar(canvas, 15, 47, 18, 4, ink, 2);
        _bar(canvas, 21 + tw, 47, 18, 4, accent, 2);
        _bar(canvas, 15, 54, tw - 10, 2.5, muted.withValues(alpha: 0.6), 2);
        _bar(canvas, 21 + tw, 54, tw - 10, 2.5, muted.withValues(alpha: 0.6), 2);
      case HomeLayout.focus:
        _bar(canvas, 10, 9, w - 20, 15, surface, 5);
        _bar(canvas, 16, 14, 24, 5, ink, 2);
        canvas.drawCircle(Offset(w - 22, 16.5), 4.5, Paint()..color = muted.withValues(alpha: 0.45));
        _bar(canvas, 10, 30, 34, 3, accent, 2);
        _bar(canvas, 10, 36, w - 20, 12, surface, 4);
        canvas.drawCircle(Offset(17, 42), 2.3, Paint()..color = accent);
        _bar(canvas, 24, 40.5, 42, 3, ink, 2);
        _bar(canvas, 10, 52, w - 20, 9, surface.withValues(alpha: 0.72), 4);
        _bar(canvas, 16, 55, 36, 2.5, muted, 2);
    }
  }

  @override
  bool shouldRepaint(covariant _LayoutWireframePainter old) =>
      old.layout != layout || old.ink != ink || old.muted != muted || old.surface != surface || old.accent != accent;
}
