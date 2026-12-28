import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics/lloyd_haptics.dart';
import '../../core/providers.dart';
import '../../core/theme/lloyd_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/shared_widgets.dart';
import '../dashboard/dashboard_view_model.dart';

/// Editorial Services Hub combining a tactile 2×2 quick-tool Bento grid
/// with clean hairline-ruled index lists below.
class ServicesHubView extends ConsumerWidget {
  const ServicesHubView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overall = ref.watch(dashboardViewModelProvider).overall;
    final palette = ref.watch(appPaletteProvider);
    final layout = ref.watch(homeLayoutProvider);
    final goal = ref.watch(targetGoalProvider);
    final tokens = context.surfaceTokens;

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(title: const Text('Services')),
      body: Scrollbar(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            BottomPadding.of(context, extra: 108),
          ),
          children: [
            // Tactile 2×2 Primary Tools Grid
            FadeSlideIn(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _BentoToolTile(
                          icon: Icons.tune_rounded,
                          title: 'Simulator',
                          meta: overall.totalClasses > 0
                              ? overall.percentage.displayValue
                              : 'Plan classes',
                          onTap: () => context.push(
                            '/simulation?name=Overall&present=${overall.totalPresent}&total=${overall.totalClasses}',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _BentoToolTile(
                          icon: Icons.history_rounded,
                          title: 'Latest',
                          meta: 'Recent marks',
                          onTap: () => context.push('/latest'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _BentoToolTile(
                          icon: Icons.menu_book_outlined,
                          title: 'Syllabus',
                          meta: '2026–27 units',
                          onTap: () => context.push('/syllabus'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _BentoToolTile(
                          icon: Icons.receipt_long_outlined,
                          title: 'Fee receipts',
                          meta: 'Totals & print',
                          onTap: () => context.push('/receipts'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const SectionLabel(title: 'Academic'),
            Material(
              color: tokens.plate,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
                side: BorderSide(color: tokens.hairline),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _ServiceRow(
                    icon: Icons.calendar_month_outlined,
                    title: 'Calendar heatmap',
                    subtitle: 'Monthly view & cross-semester search',
                    onTap: () => context.go('/calendar'),
                  ),
                  Divider(color: tokens.hairline, height: 1, indent: 52, endIndent: 16),
                  _ServiceRow(
                    icon: Icons.picture_as_pdf_outlined,
                    title: 'Syllabus PDF viewer',
                    subtitle: 'Native reader with table of contents',
                    onTap: () => context.push('/syllabus/pdf?page=0'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SectionLabel(title: 'Workspace'),
            Material(
              color: tokens.plate,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
                side: BorderSide(color: tokens.hairline),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _ServiceRow(
                    icon: Icons.palette_outlined,
                    title: 'Appearance & feel',
                    subtitle: '${palette.label} · ${layout.label} · Goal $goal%',
                    onTap: () => context.push('/appearance'),
                  ),
                  Divider(color: tokens.hairline, height: 1, indent: 52, endIndent: 16),
                  _ServiceRow(
                    icon: Icons.widgets_outlined,
                    title: 'Widget studio',
                    subtitle: 'Minimal glass-gradient home widget',
                    onTap: () => context.push('/widget-studio'),
                  ),
                  Divider(color: tokens.hairline, height: 1, indent: 52, endIndent: 16),
                  _ServiceRow(
                    icon: Icons.feedback_outlined,
                    title: 'Feedback & issues',
                    subtitle: 'Report bugs or suggest improvements',
                    onTap: () => context.push('/feedback'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'All values come directly from your authenticated ERP session.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _BentoToolTile extends StatelessWidget {
  const _BentoToolTile({
    required this.icon,
    required this.title,
    required this.meta,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String meta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    return TactilePress(
      onTap: () {
        LloydHaptics.tap();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: tokens.plate,
          borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
          border: Border.all(color: tokens.hairline, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: tokens.ink),
                const Spacer(),
                Icon(Icons.north_east_rounded, size: 15, color: tokens.inkSubtle),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: tokens.ink,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: tokens.inkMuted,
                      ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    return InkWell(
      onTap: () {
        LloydHaptics.tap();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 20, color: tokens.ink),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: tokens.ink)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: tokens.inkSubtle),
          ],
        ),
      ),
    );
  }
}
