import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../data/services/report_export_service.dart';
import '../../../domain/models/attendance_models.dart';
import '../../../domain/use_cases/attendance_calculator.dart';
import '../../../domain/use_cases/bunk_advisor.dart';
import '../../core/haptics/lloyd_haptics.dart';
import '../../core/motion/lloyd_motion.dart';
import '../../core/providers.dart';
import '../../core/theme/lloyd_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/shared_widgets.dart';
import 'dashboard_view_model.dart';
import 'home_layout_picker.dart';

/// Decluttered, anti-AI Homepage supporting 4 user-selectable layouts:
/// - [HomeLayout.editorial]: Balanced hero plate + ruled subject ledger (default)
/// - [HomeLayout.minimal]: Pure unboxed typographic timetable directly on canvas
/// - [HomeLayout.dial]: Graduated arc dial centerpiece + compact 2-column subject grid
/// - [HomeLayout.focus]: Compact summary strip + below-goal triage above the fold
///
/// Zero horizontal shortcut-pill strip, zero histogram clutter, zero traffic-light noise.
class DashboardView extends ConsumerStatefulWidget {
  const DashboardView({super.key});

  @override
  ConsumerState<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends ConsumerState<DashboardView> {
  bool _onboardingShown = false;
  bool _sortAtRiskFirst = true;
  String _subjectFilter = 'all'; // all | risk | safe
  String _photoUrl = '';
  String? _authToken;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadAvatar);
  }

  Future<void> _loadAvatar() async {
    final results = await Future.wait<Object?>([
      ref.read(attendanceRepositoryProvider).loadCachedProfile(),
      ref.read(erpApiServiceProvider).getAccessToken(),
    ]);
    final profile = results[0]! as UserProfileInfo;
    final token = results[1] as String?;
    if (!mounted) return;
    setState(() {
      _photoUrl = profile.photoUrl;
      _authToken = token;
    });
  }

  Future<void> _checkUpdatesManual() async {
    final pkg = await PackageInfo.fromPlatform();
    final info = await ref.read(fleetApiServiceProvider).checkForUpdates(currentVersion: pkg.version);
    if (!mounted) return;
    if (!info.hasUpdate) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(info.releaseNotes.isNotEmpty ? info.releaseNotes : 'You are up to date (v${pkg.version}).'),
        ),
      );
      return;
    }
    final db = ref.read(appDatabaseProvider);
    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text('Update available · v${info.latestVersion}'),
        content: Text(info.releaseNotes.isNotEmpty ? info.releaseNotes : 'A verified update is ready to install.'),
        actions: [
          TextButton(
            onPressed: () async {
              await db.setMeta('last_dismissed_update_version', info.latestVersion);
              if (dlgCtx.mounted) Navigator.of(dlgCtx).pop();
            },
            child: const Text('Later'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(dlgCtx).pop();
              final url = info.downloadUrl;
              final hash = info.expectedSha256;
              if (url == null || hash == null) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Missing checksum metadata; refusing unverified APK.')),
                  );
                }
                return;
              }
              try {
                await ref.read(otaPlatformServiceProvider).downloadAndInstall(
                      downloadUrl: url,
                      expectedSha256: hash,
                    );
              } on Exception catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                }
              }
            },
            child: const Text('Install'),
          ),
        ],
      ),
    );
  }

  void _openQuickActions(OverallAttendance overall) {
    showQuickActionsSheet(
      context: context,
      actions: [
        QuickActionItem(
          icon: Icons.view_quilt_outlined,
          label: 'Home layout',
          subtitle: ref.read(homeLayoutProvider).label,
          onTap: () => showHomeLayoutSheet(context),
        ),
        QuickActionItem(
          icon: Icons.tune_rounded,
          label: 'Simulator',
          subtitle: 'Plan classes',
          onTap: () => context.push(
            '/simulation?name=Overall&present=${overall.totalPresent}&total=${overall.totalClasses}',
          ),
        ),
        QuickActionItem(
          icon: Icons.palette_outlined,
          label: 'Appearance',
          subtitle: 'Theme & colors',
          onTap: () => context.push('/appearance'),
        ),
        QuickActionItem(
          icon: Icons.history_rounded,
          label: 'Latest marks',
          subtitle: 'Recent classes',
          onTap: () => context.push('/latest'),
        ),
        QuickActionItem(
          icon: Icons.receipt_long_rounded,
          label: 'Fee receipts',
          subtitle: 'Totals & print',
          onTap: () => context.push('/receipts'),
        ),
        QuickActionItem(
          icon: Icons.menu_book_rounded,
          label: 'Syllabus',
          subtitle: '2026–27 units',
          onTap: () => context.push('/syllabus'),
        ),
        QuickActionItem(
          icon: Icons.widgets_outlined,
          label: 'Widget studio',
          subtitle: 'Home widget',
          onTap: () => context.push('/widget-studio'),
        ),
        QuickActionItem(
          icon: Icons.share_rounded,
          label: 'Share report',
          subtitle: 'Text summary',
          onTap: () => ReportExportService.shareTextReport(
            overall,
            targetGoal: ref.read(targetGoalProvider),
            reconciliation: ref.read(dashboardViewModelProvider).reconciliation,
          ),
        ),
        QuickActionItem(
          icon: Icons.system_update_rounded,
          label: 'Updates',
          subtitle: 'Verified OTA',
          onTap: _checkUpdatesManual,
        ),
        QuickActionItem(
          icon: Icons.feedback_outlined,
          label: 'Feedback',
          subtitle: 'Report or suggest',
          onTap: () => context.push('/feedback'),
        ),
      ],
    );
  }

  List<SubjectAttendance> _sortedSubjects(List<SubjectAttendance> input) {
    final copy = [...input];
    if (_sortAtRiskFirst) {
      copy.sort((a, b) {
        final av = a.percentage.numericValue ?? 999.0;
        final bv = b.percentage.numericValue ?? 999.0;
        final cmp = av.compareTo(bv);
        return cmp != 0 ? cmp : a.subjectName.toLowerCase().compareTo(b.subjectName.toLowerCase());
      });
    } else {
      copy.sort((a, b) => a.subjectName.toLowerCase().compareTo(b.subjectName.toLowerCase()));
    }
    return copy;
  }

  @override
  Widget build(BuildContext context) {
    final overall = ref.watch(dashboardViewModelProvider.select((s) => s.overall));
    final isLoading = ref.watch(dashboardViewModelProvider.select((s) => s.isLoading));
    final isRefreshing = ref.watch(dashboardViewModelProvider.select((s) => s.isRefreshing));
    final errorMessage = ref.watch(dashboardViewModelProvider.select((s) => s.errorMessage));
    final sessionName = ref.watch(appSessionProvider.select((s) => s.studentName));
    final showOnboarding = ref.watch(appSessionProvider.select((s) => s.showOnboarding));
    final goal = ref.watch(targetGoalProvider);
    final layout = ref.watch(homeLayoutProvider);
    final borderline = (goal - 5).clamp(0, 99).toDouble();
    final overallHealth = AttendanceHealth.fromPercentage(
      overall.percentage,
      borderlineThreshold: borderline,
      healthyThreshold: goal.toDouble(),
    );
    final advice = BunkAdvisor.getAdvice(
      overall.totalPresent,
      overall.totalClasses,
      targetPercentage: goal,
    );
    final tokens = context.surfaceTokens;

    ref.listen(dashboardViewModelProvider.select((s) => s.overall.lastUpdatedMillis), (prev, next) {
      if (next > 0 && next != prev) _loadAvatar();
    });

    if (showOnboarding && !_onboardingShown) {
      _onboardingShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await ref.read(appSessionProvider.notifier).completeOnboarding(enableNotifications: true);
      });
    }

    final fullName = overall.studentName.isNotEmpty ? overall.studentName : sessionName;
    final firstName = fullName.trim().isNotEmpty ? fullName.trim().split(RegExp(r'\s+')).first : '';
    final greeting = firstName.isNotEmpty ? _titleCase(firstName) : 'Overview';

    final statusLabel = switch (overallHealth) {
      AttendanceHealth.healthy => 'On track',
      AttendanceHealth.borderline => 'Near $goal%',
      AttendanceHealth.critical => 'Below $goal%',
      AttendanceHealth.unrecorded => 'No data',
    };

    final sortedSubjects = _sortedSubjects(overall.subjects);
    final riskSubjects = sortedSubjects.where((s) {
      final v = s.percentage.numericValue;
      return v != null && v < goal;
    }).toList();
    final safeSubjects = sortedSubjects.where((s) {
      final v = s.percentage.numericValue;
      return v == null || v >= goal;
    }).toList();
    final filteredSubjects = sortedSubjects.where((s) {
      final v = s.percentage.numericValue;
      if (_subjectFilter == 'risk') return v != null && v < goal;
      if (_subjectFilter == 'safe') return v != null && v >= goal;
      return true;
    }).toList();

    final subLine = [
      if (overall.section.isNotEmpty) 'Sec ${overall.section}',
      if (overall.rollNumber.isNotEmpty) 'Roll ${overall.rollNumber}',
    ].join(' · ');

    final showInitialSkeleton =
        (isLoading || isRefreshing) && overall.totalClasses == 0 && overall.subjects.isEmpty;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    void openSubject(SubjectAttendance s) {
      LloydHaptics.tap();
      context.push('/subject', extra: s);
    }

    void openSimulator() {
      LloydHaptics.tap();
      context.push('/simulation?name=Overall&present=${overall.totalPresent}&total=${overall.totalClasses}');
    }

    final filterBar = overall.subjects.length >= 4 && riskSubjects.isNotEmpty
        ? _QuietFilterRow(
            selected: _subjectFilter,
            totalCount: overall.subjects.length,
            riskCount: riskSubjects.length,
            safeCount: safeSubjects.length,
            goal: goal,
            onSelect: (k) {
              LloydHaptics.selection();
              setState(() => _subjectFilter = k);
            },
          )
        : null;

    Widget layoutBody;
    if (showInitialSkeleton) {
      layoutBody = const _EditorialSkeleton();
    } else {
      layoutBody = switch (layout) {
        HomeLayout.editorial => _EditorialHomeBody(
            overall: overall,
            goal: goal,
            health: overallHealth,
            statusLabel: statusLabel,
            adviceHeadline: advice.headline,
            subjects: filteredSubjects,
            totalSubjects: overall.subjects.length,
            sortAtRiskFirst: _sortAtRiskFirst,
            onToggleSort: () {
              LloydHaptics.selection();
              setState(() => _sortAtRiskFirst = !_sortAtRiskFirst);
            },
            filterBar: filterBar,
            subjectFilter: _subjectFilter,
            onResetFilter: () => setState(() => _subjectFilter = 'all'),
            onTapHero: openSimulator,
            onTapSubject: openSubject,
          ),
        HomeLayout.minimal => _MinimalHomeBody(
            overall: overall,
            goal: goal,
            health: overallHealth,
            statusLabel: statusLabel,
            adviceHeadline: advice.headline,
            subjects: sortedSubjects,
            onTapHero: openSimulator,
            onTapSubject: openSubject,
          ),
        HomeLayout.dial => _DialHomeBody(
            overall: overall,
            goal: goal,
            health: overallHealth,
            statusLabel: statusLabel,
            adviceHeadline: advice.headline,
            subjects: sortedSubjects,
            onTapHero: openSimulator,
            onTapSubject: openSubject,
          ),
        HomeLayout.focus => _FocusHomeBody(
            overall: overall,
            goal: goal,
            health: overallHealth,
            adviceHeadline: advice.headline,
            riskSubjects: riskSubjects,
            safeSubjects: safeSubjects,
            onTapHero: openSimulator,
            onTapSubject: openSubject,
          ),
      };
    }

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: tokens.ink,
          backgroundColor: tokens.plate,
          onRefresh: () async {
            LloydHaptics.confirm();
            await ref.read(dashboardViewModelProvider.notifier).refresh();
            await _loadAvatar();
          },
          child: Scrollbar(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                BottomPadding.of(context, extra: 112),
              ),
              children: [
                // 1. Clean Masthead (zero clutter)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            greeting,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  color: tokens.ink,
                                  letterSpacing: -0.8,
                                ),
                          ),
                          if (subLine.isNotEmpty) ...[
                            const SizedBox(height: 1),
                            Text(
                              subLine,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: tokens.inkMuted,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: IconButton(
                        tooltip: 'Menu & layout',
                        onPressed: () {
                          LloydHaptics.tap();
                          _openQuickActions(overall);
                        },
                        icon: Icon(Icons.grid_view_rounded, size: 19, color: tokens.ink),
                        style: IconButton.styleFrom(
                          backgroundColor: layout == HomeLayout.minimal ? Colors.transparent : tokens.plate,
                          side: BorderSide(color: tokens.hairline, width: 1),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TactilePress(
                      onTap: () {
                        LloydHaptics.tap();
                        context.go('/profile');
                      },
                      child: StudentAvatar(
                        name: fullName,
                        photoUrl: _photoUrl,
                        authToken: _authToken,
                        size: 44,
                        borderRadius: 14,
                      ),
                    ),
                  ],
                ),
                if (isRefreshing && !showInitialSkeleton) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      minHeight: 2.5,
                      color: Theme.of(context).colorScheme.primary,
                      backgroundColor: tokens.hairline,
                    ),
                  ),
                ],
                if (errorMessage != null) ...[
                  const SizedBox(height: 14),
                  OfflineNoticeBanner(
                    message: errorMessage,
                    onRetry: () {
                      LloydHaptics.tap();
                      ref.read(dashboardViewModelProvider.notifier).refresh();
                    },
                  ),
                ],
                const SizedBox(height: 20),
                AnimatedSwitcher(
                  duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  child: KeyedSubtree(
                    key: ValueKey('${layout.id}_${showInitialSkeleton ? 'sk' : 'ok'}'),
                    child: layoutBody,
                  ),
                ),
                if (!overall.isHistoryComplete) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Latest 10,000 synced records shown.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.inkMuted),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _titleCase(String s) {
    if (s.isEmpty) return s;
    final lower = s.toLowerCase();
    return '${lower[0].toUpperCase()}${lower.substring(1)}';
  }
}

// ---------------------------------------------------------------------------
// LAYOUT 1 — EDITORIAL (default: calm hero plate + spacious ruled ledger)
// ---------------------------------------------------------------------------

class _EditorialHomeBody extends StatelessWidget {
  const _EditorialHomeBody({
    required this.overall,
    required this.goal,
    required this.health,
    required this.statusLabel,
    required this.adviceHeadline,
    required this.subjects,
    required this.totalSubjects,
    required this.sortAtRiskFirst,
    required this.onToggleSort,
    required this.filterBar,
    required this.subjectFilter,
    required this.onResetFilter,
    required this.onTapHero,
    required this.onTapSubject,
  });

  final OverallAttendance overall;
  final int goal;
  final AttendanceHealth health;
  final String statusLabel;
  final String adviceHeadline;
  final List<SubjectAttendance> subjects;
  final int totalSubjects;
  final bool sortAtRiskFirst;
  final VoidCallback onToggleSort;
  final Widget? filterBar;
  final String subjectFilter;
  final VoidCallback onResetFilter;
  final VoidCallback onTapHero;
  final ValueChanged<SubjectAttendance> onTapSubject;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final colors = context.attendanceColors;
    final pctNum = overall.percentage.numericValue;
    final railColor = health == AttendanceHealth.critical ? colors.critical : tokens.railFillNeutral;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: tokens.plate,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LloydBrand.radiusExtraLarge),
            side: BorderSide(color: tokens.hairline, width: 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTapHero,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      StatusBadge(label: statusLabel, health: health, quiet: true),
                      const Spacer(),
                      Text(
                        'Simulate',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: tokens.inkMuted,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(width: 2),
                      Icon(Icons.chevron_right_rounded, size: 15, color: tokens.inkSubtle),
                    ],
                  ),
                  const SizedBox(height: 16),
                  pctNum != null
                      ? AnimatedNumberRoll(
                          value: pctNum,
                          formatter: (v) => '${v.toStringAsFixed(1)}%',
                          tabular: false,
                          style: Theme.of(context).textTheme.displayLarge?.copyWith(
                                fontSize: 54,
                                height: 1.0,
                                letterSpacing: -2.2,
                                color: tokens.ink,
                              ),
                        )
                      : Text(
                          '--.-%',
                          style: Theme.of(context).textTheme.displayLarge?.copyWith(
                                fontSize: 54,
                                height: 1.0,
                                color: tokens.ink,
                              ),
                        ),
                  const SizedBox(height: 8),
                  Text(
                    adviceHeadline,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: tokens.inkMuted,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                  const SizedBox(height: 20),
                  ThresholdRail(
                    percentage: pctNum,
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
                        _LedgerMetric(value: overall.totalPresent, label: 'Attended'),
                        VerticalDivider(color: tokens.hairline, width: 20),
                        _LedgerMetric(value: overall.totalAbsent, label: 'Missed'),
                        VerticalDivider(color: tokens.hairline, width: 20),
                        _LedgerMetric(value: overall.totalClasses, label: 'Total'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 28),
        _SubjectsHeader(
          count: totalSubjects,
          sortAtRiskFirst: sortAtRiskFirst,
          onToggleSort: totalSubjects > 1 ? onToggleSort : null,
        ),
        if (filterBar != null) ...[
          const SizedBox(height: 12),
          filterBar!,
        ],
        const SizedBox(height: 12),
        if (subjects.isEmpty)
          _EmptySubjects(
            hasFilter: subjectFilter != 'all',
            onReset: onResetFilter,
          )
        else
          Material(
            color: tokens.plate,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
              side: BorderSide(color: tokens.hairline, width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < subjects.length; i++) ...[
                  _SubjectLedgerRow(
                    subject: subjects[i],
                    goalPercentage: goal,
                    onTap: () => onTapSubject(subjects[i]),
                  ),
                  if (i < subjects.length - 1)
                    Divider(color: tokens.hairline, height: 1, indent: 16, endIndent: 16),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// LAYOUT 2 — MINIMAL (unboxed pocket timetable straight on the canvas)
// ---------------------------------------------------------------------------

class _MinimalHomeBody extends StatelessWidget {
  const _MinimalHomeBody({
    required this.overall,
    required this.goal,
    required this.health,
    required this.statusLabel,
    required this.adviceHeadline,
    required this.subjects,
    required this.onTapHero,
    required this.onTapSubject,
  });

  final OverallAttendance overall;
  final int goal;
  final AttendanceHealth health;
  final String statusLabel;
  final String adviceHeadline;
  final List<SubjectAttendance> subjects;
  final VoidCallback onTapHero;
  final ValueChanged<SubjectAttendance> onTapSubject;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final colors = context.attendanceColors;
    final pctNum = overall.percentage.numericValue;
    final railColor = health == AttendanceHealth.critical ? colors.critical : tokens.railFillNeutral;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTapHero,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                pctNum != null
                    ? AnimatedNumberRoll(
                        value: pctNum,
                        formatter: (v) => '${v.toStringAsFixed(1)}%',
                        tabular: false,
                        style: Theme.of(context).textTheme.displayLarge?.copyWith(
                              fontSize: 64,
                              height: 0.96,
                              letterSpacing: -2.8,
                              color: tokens.ink,
                            ),
                      )
                    : Text(
                        '--.-%',
                        style: Theme.of(context).textTheme.displayLarge?.copyWith(
                              fontSize: 64,
                              color: tokens.ink,
                            ),
                      ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusBadge(label: statusLabel, health: health, quiet: true),
                    Text(
                      adviceHeadline,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: tokens.inkMuted,
                          ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        ThresholdRail(
          percentage: pctNum,
          goalPercentage: goal,
          color: railColor,
          height: 5,
          showPinLabel: true,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              '${overall.totalPresent} / ${overall.totalClasses} classes attended',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
            ),
            const Spacer(),
            Text(
              '${overall.totalAbsent} missed',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
            ),
          ],
        ),
        const SizedBox(height: 26),
        Divider(color: tokens.hairlineStrong.withValues(alpha: 0.65), height: 1),
        const SizedBox(height: 18),
        Text(
          'Subjects',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: tokens.inkMuted),
        ),
        const SizedBox(height: 8),
        if (subjects.isEmpty)
          const _EmptySubjects(hasFilter: false)
        else
          for (var i = 0; i < subjects.length; i++) ...[
            Builder(builder: (_) {
              final s = subjects[i];
              final pct = s.percentage.numericValue;
              final below = pct != null && pct < goal;
              final critical = pct != null && pct < (goal - 5);
              return InkWell(
                onTap: () => onTapSubject(s),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    children: [
                      if (below)
                        Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: critical ? colors.critical : colors.borderline,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      Expanded(
                        child: Text(
                          s.subjectName.isNotEmpty ? s.subjectName : 'Unnamed subject',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                color: tokens.ink,
                                fontWeight: FontWeight.w500,
                              ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${s.presentCount}/${s.totalClasses}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: tokens.inkMuted,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        s.percentage.displayValue,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: tokens.ink,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            if (i < subjects.length - 1) Divider(color: tokens.hairline, height: 1),
          ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// LAYOUT 3 — DIAL (precision arc gauge centerpiece + compact 2-column grid)
// ---------------------------------------------------------------------------

class _DialHomeBody extends StatelessWidget {
  const _DialHomeBody({
    required this.overall,
    required this.goal,
    required this.health,
    required this.statusLabel,
    required this.adviceHeadline,
    required this.subjects,
    required this.onTapHero,
    required this.onTapSubject,
  });

  final OverallAttendance overall;
  final int goal;
  final AttendanceHealth health;
  final String statusLabel;
  final String adviceHeadline;
  final List<SubjectAttendance> subjects;
  final VoidCallback onTapHero;
  final ValueChanged<SubjectAttendance> onTapSubject;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final colors = context.attendanceColors;
    final pctNum = overall.percentage.numericValue;
    final dialColor = health == AttendanceHealth.critical ? colors.critical : tokens.railFillNeutral;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: tokens.plate,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LloydBrand.radiusExtraLarge),
            side: BorderSide(color: tokens.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTapHero,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              child: Column(
                children: [
                  ThresholdArcDial(
                    percentage: pctNum,
                    goalPercentage: goal,
                    activeColor: dialColor,
                    size: 156,
                    strokeWidth: 9,
                    centerLabel: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          overall.percentage.displayValue,
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                color: tokens.ink,
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.1,
                              ),
                        ),
                        Text(
                          'Goal $goal%',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: tokens.inkMuted,
                                fontSize: 11,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  StatusBadge(label: statusLabel, health: health, quiet: true),
                  const SizedBox(height: 8),
                  Text(
                    adviceHeadline,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
                  ),
                  const SizedBox(height: 16),
                  Divider(color: tokens.hairline, height: 1),
                  const SizedBox(height: 12),
                  IntrinsicHeight(
                    child: Row(
                      children: [
                        _LedgerMetric(value: overall.totalPresent, label: 'Attended', centered: true),
                        VerticalDivider(color: tokens.hairline, width: 16),
                        _LedgerMetric(value: overall.totalAbsent, label: 'Missed', centered: true),
                        VerticalDivider(color: tokens.hairline, width: 16),
                        _LedgerMetric(value: overall.totalClasses, label: 'Total', centered: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),
        Row(
          children: [
            Text('Subjects', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: tokens.ink)),
            if (subjects.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                '${subjects.length}',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(color: tokens.inkMuted),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (subjects.isEmpty)
          const _EmptySubjects(hasFilter: false)
        else
          for (var i = 0; i < subjects.length; i += 2) ...[
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = 0; j < 2; j++) ...[
                    if (i + j < subjects.length)
                      Expanded(
                        child: _SubjectGridTile(
                          subject: subjects[i + j],
                          goalPercentage: goal,
                          onTap: () => onTapSubject(subjects[i + j]),
                        ),
                      )
                    else
                      const Expanded(child: SizedBox.shrink()),
                    if (j == 0) const SizedBox(width: 10),
                  ],
                ],
              ),
            ),
            if (i + 2 < subjects.length) const SizedBox(height: 10),
          ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// LAYOUT 4 — FOCUS (compact overview strip + below-goal triage above fold)
// ---------------------------------------------------------------------------

class _FocusHomeBody extends StatelessWidget {
  const _FocusHomeBody({
    required this.overall,
    required this.goal,
    required this.health,
    required this.adviceHeadline,
    required this.riskSubjects,
    required this.safeSubjects,
    required this.onTapHero,
    required this.onTapSubject,
  });

  final OverallAttendance overall;
  final int goal;
  final AttendanceHealth health;
  final String adviceHeadline;
  final List<SubjectAttendance> riskSubjects;
  final List<SubjectAttendance> safeSubjects;
  final VoidCallback onTapHero;
  final ValueChanged<SubjectAttendance> onTapSubject;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final colors = context.attendanceColors;
    final pctNum = overall.percentage.numericValue;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Ultra-compact single overview strip
        Material(
          color: tokens.plate,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
            side: BorderSide(color: tokens.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTapHero,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
              child: Row(
                children: [
                  ThresholdArcDial(
                    percentage: pctNum,
                    goalPercentage: goal,
                    activeColor: health == AttendanceHealth.critical ? colors.critical : tokens.railFillNeutral,
                    size: 52,
                    strokeWidth: 5,
                    showTicks: false,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          overall.percentage.displayValue,
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                color: tokens.ink,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.7,
                              ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '$adviceHeadline · ${overall.totalPresent}/${overall.totalClasses}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right_rounded, size: 18, color: tokens.inkSubtle),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),
        if (riskSubjects.isNotEmpty) ...[
          Row(
            children: [
              Text('Needs attention', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: tokens.ink)),
              const SizedBox(width: 8),
              Text(
                '${riskSubjects.length}',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(color: colors.critical),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Material(
            color: tokens.plate,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
              side: BorderSide(color: tokens.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < riskSubjects.length; i++) ...[
                  _SubjectLedgerRow(
                    subject: riskSubjects[i],
                    goalPercentage: goal,
                    onTap: () => onTapSubject(riskSubjects[i]),
                  ),
                  if (i < riskSubjects.length - 1)
                    Divider(color: tokens.hairline, height: 1, indent: 16, endIndent: 16),
                ],
              ],
            ),
          ),
          const SizedBox(height: 26),
        ] else if (safeSubjects.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: tokens.plate,
              borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
              border: Border.all(color: tokens.hairline),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: colors.healthy, shape: BoxShape.circle),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'All subjects are at or above $goal%',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(color: tokens.ink),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
        ],
        if (safeSubjects.isNotEmpty) ...[
          Row(
            children: [
              Text('On track', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: tokens.ink)),
              const SizedBox(width: 8),
              Text(
                '${safeSubjects.length}',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(color: tokens.inkMuted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Material(
            color: tokens.plate,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
              side: BorderSide(color: tokens.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < safeSubjects.length; i++) ...[
                  InkWell(
                    onTap: () => onTapSubject(safeSubjects[i]),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              safeSubjects[i].subjectName.isNotEmpty
                                  ? safeSubjects[i].subjectName
                                  : 'Unnamed subject',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    color: tokens.ink,
                                    fontWeight: FontWeight.w500,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            safeSubjects[i].percentage.displayValue,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: tokens.ink,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.chevron_right_rounded, size: 16, color: tokens.inkSubtle),
                        ],
                      ),
                    ),
                  ),
                  if (i < safeSubjects.length - 1)
                    Divider(color: tokens.hairline, height: 1, indent: 16, endIndent: 16),
                ],
              ],
            ),
          ),
        ] else if (riskSubjects.isEmpty)
          const _EmptySubjects(hasFilter: false),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// SHARED HOME SUBWIDGETS
// ---------------------------------------------------------------------------

class _SubjectsHeader extends StatelessWidget {
  const _SubjectsHeader({
    required this.count,
    required this.sortAtRiskFirst,
    this.onToggleSort,
  });

  final int count;
  final bool sortAtRiskFirst;
  final VoidCallback? onToggleSort;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    return Row(
      children: [
        Text(
          'Subjects',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: tokens.ink,
                letterSpacing: -0.35,
              ),
        ),
        if (count > 0) ...[
          const SizedBox(width: 8),
          Text(
            '$count',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(color: tokens.inkMuted),
          ),
        ],
        const Spacer(),
        if (onToggleSort != null)
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onToggleSort,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swap_vert_rounded, size: 15, color: tokens.inkMuted),
                  const SizedBox(width: 4),
                  Text(
                    sortAtRiskFirst ? 'Lowest' : 'A–Z',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: tokens.ink,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _QuietFilterRow extends StatelessWidget {
  const _QuietFilterRow({
    required this.selected,
    required this.totalCount,
    required this.riskCount,
    required this.safeCount,
    required this.goal,
    required this.onSelect,
  });

  final String selected;
  final int totalCount;
  final int riskCount;
  final int safeCount;
  final int goal;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        for (final chip in [
          ('all', 'All $totalCount'),
          ('risk', 'Below $goal% · $riskCount'),
          ('safe', 'On track · $safeCount'),
        ])
          Material(
            color: selected == chip.$1 ? scheme.onSurface : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => onSelect(chip.$1),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: selected == chip.$1 ? scheme.onSurface : tokens.hairline,
                  ),
                ),
                child: Text(
                  chip.$2,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: selected == chip.$1 ? scheme.surface : tokens.inkMuted,
                        fontWeight: selected == chip.$1 ? FontWeight.w700 : FontWeight.w600,
                      ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _LedgerMetric extends StatelessWidget {
  const _LedgerMetric({
    required this.value,
    required this.label,
    this.centered = false,
  });

  final int value;
  final String label;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    return Expanded(
      child: Column(
        crossAxisAlignment: centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          AnimatedNumberRoll(
            value: value.toDouble(),
            formatter: (v) => '${v.round()}',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: tokens.ink,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _SubjectLedgerRow extends StatelessWidget {
  const _SubjectLedgerRow({
    required this.subject,
    required this.goalPercentage,
    required this.onTap,
  });

  final SubjectAttendance subject;
  final int goalPercentage;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final colors = context.attendanceColors;
    final pctVal = subject.percentage.numericValue;
    final belowGoal = pctVal != null && pctVal < goalPercentage;
    final isCritical = pctVal != null && pctVal < (goalPercentage - 5);
    final accentColor = isCritical ? colors.critical : colors.borderline;

    final tGoal = AttendanceCalculator.calculateThreshold(
      subject.presentCount,
      subject.totalClasses,
      goalPercentage,
    );
    final verdict = subject.totalClasses <= 0
        ? ''
        : goalPercentage == 0
            ? 'Free'
            : goalPercentage == 100
                ? (subject.presentCount == subject.totalClasses ? 'Perfect' : 'Missed ${subject.absentCount}')
                : (tGoal.classesNeededToReach > 0
                    ? 'Need ${tGoal.classesNeededToReach}'
                    : (tGoal.canBunkWhileMaintaining > 0 ? 'Skip ${tGoal.canBunkWhileMaintaining}' : 'Exact'));

    final titleStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
          color: tokens.ink,
          fontWeight: FontWeight.w600,
        );
    final effectiveTitleStyle = DefaultTextStyle.of(context).style.merge(titleStyle);
    final lineMetricsPainter = TextPainter(
      text: TextSpan(text: 'Ag', style: effectiveTitleStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final firstLineHeight = lineMetricsPainter.height;
    lineMetricsPainter.dispose();

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (belowGoal)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: SizedBox(
                      height: firstLineHeight,
                      child: Center(
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(color: accentColor, shape: BoxShape.circle),
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: Text(
                    subject.subjectName.isNotEmpty ? subject.subjectName : 'Unnamed subject',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: titleStyle,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  subject.percentage.displayValue,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: tokens.ink,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.35,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ThresholdRail(
              percentage: pctVal,
              goalPercentage: goalPercentage,
              color: belowGoal ? accentColor : tokens.railFillNeutral,
              height: 4.5,
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  '${subject.presentCount} / ${subject.totalClasses} classes',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: tokens.inkMuted,
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
                const Spacer(),
                if (verdict.isNotEmpty)
                  Text(
                    verdict,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: belowGoal ? tokens.ink : tokens.inkMuted,
                          fontWeight: belowGoal ? FontWeight.w700 : FontWeight.w600,
                        ),
                  ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, size: 15, color: tokens.inkSubtle),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SubjectGridTile extends StatelessWidget {
  const _SubjectGridTile({
    required this.subject,
    required this.goalPercentage,
    required this.onTap,
  });

  final SubjectAttendance subject;
  final int goalPercentage;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final colors = context.attendanceColors;
    final pctVal = subject.percentage.numericValue;
    final belowGoal = pctVal != null && pctVal < goalPercentage;
    final isCritical = pctVal != null && pctVal < (goalPercentage - 5);
    final barColor = !belowGoal
        ? tokens.railFillNeutral
        : (isCritical ? colors.critical : colors.borderline);

    return Material(
      color: tokens.plate,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
        side: BorderSide(color: tokens.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      subject.percentage.displayValue,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            color: tokens.ink,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.7,
                          ),
                    ),
                  ),
                  if (belowGoal)
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(color: barColor, shape: BoxShape.circle),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                subject.subjectName.isNotEmpty ? subject.subjectName : 'Unnamed',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: tokens.ink,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
              ),
              const Spacer(),
              const SizedBox(height: 10),
              ThresholdRail(
                percentage: pctVal,
                goalPercentage: goalPercentage,
                color: barColor,
                height: 4,
              ),
              const SizedBox(height: 4),
              Text(
                '${subject.presentCount}/${subject.totalClasses}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: tokens.inkMuted,
                      fontSize: 10.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptySubjects extends ConsumerWidget {
  const _EmptySubjects({required this.hasFilter, this.onReset});
  final bool hasFilter;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isRefreshing = ref.watch(dashboardViewModelProvider.select((s) => s.isRefreshing));
    if (!hasFilter && isRefreshing) {
      return const Column(
        children: [
          SkeletonBlock(height: 76, radius: 18),
          SizedBox(height: 10),
          SkeletonBlock(height: 76, radius: 18),
          SizedBox(height: 10),
          SkeletonBlock(height: 76, radius: 18),
        ],
      );
    }
    return EmptyStateCard(
      icon: Icons.auto_stories_outlined,
      title: hasFilter ? 'No matching subjects' : 'No subjects yet',
      subtitle: hasFilter
          ? 'Switch filter to view all courses.'
          : 'Pull down to refresh once classes are marked.',
      actionLabel: hasFilter ? 'Show all' : null,
      onAction: hasFilter ? onReset : null,
    );
  }
}

class _EditorialSkeleton extends StatelessWidget {
  const _EditorialSkeleton();

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: tokens.plate,
            borderRadius: BorderRadius.circular(LloydBrand.radiusExtraLarge),
            border: Border.all(color: tokens.hairline),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBlock(height: 22, width: 78, radius: 999),
              SizedBox(height: 16),
              SkeletonBlock(height: 48, width: 138, radius: 12),
              SizedBox(height: 10),
              SkeletonBlock(height: 16, width: 152, radius: 8),
              SizedBox(height: 20),
              SkeletonBlock(height: 10, width: double.infinity, radius: 999),
              SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: SkeletonBlock(height: 36, radius: 10)),
                  SizedBox(width: 14),
                  Expanded(child: SkeletonBlock(height: 36, radius: 10)),
                  SizedBox(width: 14),
                  Expanded(child: SkeletonBlock(height: 36, radius: 10)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SkeletonBlock(height: 76, radius: 18),
        const SizedBox(height: 10),
        const SkeletonBlock(height: 76, radius: 18),
        const SizedBox(height: 10),
        const SkeletonBlock(height: 76, radius: 18),
        const SizedBox(height: 10),
        const SkeletonBlock(height: 76, radius: 18),
      ],
    );
  }
}
