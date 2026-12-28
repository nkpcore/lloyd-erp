import 'dart:ui' show lerpDouble;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../data/services/erp_api_service.dart';
import '../../../data/services/fleet_api_service.dart';
import '../../../data/services/report_export_service.dart';
import '../../../domain/models/attendance_models.dart';
import '../../core/haptics/lloyd_haptics.dart';
import '../../core/providers.dart';
import '../../core/theme/lloyd_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/shared_widgets.dart';
import '../dashboard/dashboard_view_model.dart';

class ProfileView extends ConsumerStatefulWidget {
  const ProfileView({super.key});

  @override
  ConsumerState<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends ConsumerState<ProfileView> with SingleTickerProviderStateMixin {
  bool _appLock = false;
  bool _notifEnabled = true;
  bool _osNotifGranted = false;
  bool _isRefreshingProfile = false;
  bool _detailsExpanded = false;
  String _versionLabel = 'v2.0.0';
  String? _authToken;
  UserProfileInfo _profile = const UserProfileInfo();
  late final AnimationController _detailsCtrl;
  late final CurvedAnimation _detailsCurve;
  late final Animation<double> _detailsOpacity;

  @override
  void initState() {
    super.initState();
    _detailsCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
      reverseDuration: const Duration(milliseconds: 260),
    );
    _detailsCurve = CurvedAnimation(
      parent: _detailsCtrl,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _detailsOpacity = _detailsCurve.drive(
      CurveTween(curve: const Interval(0.12, 1.0)),
    );
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _detailsCurve.dispose();
    _detailsCtrl.dispose();
    super.dispose();
  }

  void _toggleDetails() {
    LloydHaptics.selection();
    final next = !_detailsExpanded;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    setState(() => _detailsExpanded = next);
    if (reduceMotion) {
      _detailsCtrl.value = next ? 1.0 : 0.0;
      return;
    }
    if (next) {
      _detailsCtrl.forward();
    } else {
      _detailsCtrl.reverse();
    }
  }

  Future<void> _load({bool forceRemote = false}) async {
    final auth = ref.read(authRepositoryProvider);
    final db = ref.read(appDatabaseProvider);
    final repo = ref.read(attendanceRepositoryProvider);

    final results = await Future.wait<Object?>([
      repo.loadCachedProfile(),
      PackageInfo.fromPlatform(),
      auth.isAppLockEnabled(),
      db.getMeta('notification_enabled'),
      ref.read(notificationServiceProvider).hasPermission(),
      ref.read(erpApiServiceProvider).getAccessToken(),
    ]);
    final cached = results[0]! as UserProfileInfo;
    final pkg = results[1]! as PackageInfo;
    final appLock = results[2]! as bool;
    final notif = (results[3] as String?) != 'false';
    final granted = results[4]! as bool;
    final token = results[5] as String?;

    if (mounted) {
      setState(() {
        _profile = cached;
        _appLock = appLock;
        _notifEnabled = notif;
        _osNotifGranted = granted;
        _authToken = token;
        _versionLabel = 'v${pkg.version} (${pkg.buildNumber})';
      });
    }

    if (forceRemote || cached.photoUrl.isEmpty || cached.course.isEmpty || cached.rollNo.isEmpty) {
      if (_isRefreshingProfile) return;
      if (mounted) setState(() => _isRefreshingProfile = true);
      try {
        final fresh = await ref.read(erpApiServiceProvider).fetchProfile();
        await repo.saveProfile(fresh);
        final updated = await repo.loadCachedProfile();
        final latestToken = await ref.read(erpApiServiceProvider).getAccessToken();
        if (mounted) {
          setState(() {
            _profile = updated;
            _authToken = latestToken;
          });
        }
      } on ErpException {
        // Keep cached dossier silently on offline pull.
      } finally {
        if (mounted) setState(() => _isRefreshingProfile = false);
      }
    }
  }

  Future<void> _checkUpdates() async {
    final pkg = await PackageInfo.fromPlatform();
    final info = await ref.read(fleetApiServiceProvider).checkForUpdates(currentVersion: pkg.version);
    if (!mounted) return;
    if (!info.hasUpdate) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(info.releaseNotes.isNotEmpty ? info.releaseNotes : 'You are running the latest version.'),
        ),
      );
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text('Update available · v${info.latestVersion}'),
        content: Text(info.releaseNotes.isNotEmpty ? info.releaseNotes : 'Verified release ready to install.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dlgCtx).pop(), child: const Text('Later')),
          FilledButton(
            onPressed: () async {
              Navigator.of(dlgCtx).pop();
              if (info.downloadUrl == null ||
                  info.expectedSha256 == null ||
                  !FleetApiService.validateDownloadUrl(info.downloadUrl)) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Update link or checksum invalid; blocked for safety.')),
                  );
                }
                return;
              }
              try {
                await ref.read(otaPlatformServiceProvider).downloadAndInstall(
                      downloadUrl: info.downloadUrl!,
                      expectedSha256: info.expectedSha256!,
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

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final overall = ref.watch(dashboardViewModelProvider).overall;
    final palette = ref.watch(appPaletteProvider);
    final useDynamic = ref.watch(dynamicColorProvider);
    final targetGoal = ref.watch(targetGoalProvider);
    final scheme = Theme.of(context).colorScheme;
    final tokens = context.surfaceTokens;

    final displayName = _profile.name.isNotEmpty
        ? _profile.name
        : (overall.studentName.isNotEmpty ? overall.studentName : session.studentName);
    final headlineSub = [
      if (_profile.admissionNo.isNotEmpty) _profile.admissionNo,
      if (_profile.section.isNotEmpty) 'Section ${_profile.section}',
    ].join(' · ');

    final studentId = _profile.studentId > 0 ? _profile.studentId : overall.studentId;
    final academicRows = <Widget>[
      if (studentId > 0) _DossierRow(label: 'Student ID', value: '$studentId', tabular: true),
      if (_profile.admissionNo.isNotEmpty)
        _DossierRow(label: 'Admission no.', value: _profile.admissionNo, tabular: true),
      if (_profile.rollNo.isNotEmpty) _DossierRow(label: 'Roll no.', value: _profile.rollNo, tabular: true),
      if (_profile.registrationNo.isNotEmpty)
        _DossierRow(label: 'Registration no.', value: _profile.registrationNo, tabular: true),
      if (_profile.course.isNotEmpty) _DossierRow(label: 'Course / Class', value: _profile.course),
      if (_profile.branch.isNotEmpty) _DossierRow(label: 'Branch', value: _profile.branch),
      if (_profile.semester.isNotEmpty) _DossierRow(label: 'Semester', value: _profile.semester),
      if (_profile.section.isNotEmpty) _DossierRow(label: 'Section', value: _profile.section),
      if (_profile.role.isNotEmpty) _DossierRow(label: 'Role', value: _profile.role),
    ];

    final personalRows = <Widget>[
      if (_profile.email.isNotEmpty) _DossierRow(label: 'Email', value: _profile.email),
      if (_profile.phone.isNotEmpty) _DossierRow(label: 'Phone', value: _profile.phone, tabular: true),
      if (_profile.dob.isNotEmpty)
        _DossierRow(label: 'Date of birth', value: ErpApiService.formatToIndianDate(_profile.dob), tabular: true),
      if (_profile.gender.isNotEmpty) _DossierRow(label: 'Gender', value: _profile.gender),
      if (_profile.bloodGroup.isNotEmpty) _DossierRow(label: 'Blood group', value: _profile.bloodGroup),
    ];
    final hasExtraDetails = academicRows.isNotEmpty || personalRows.isNotEmpty;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Refresh profile',
            onPressed: _isRefreshingProfile
                ? null
                : () {
                    LloydHaptics.tap();
                    _load(forceRemote: true);
                  },
            icon: _isRefreshingProfile
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        color: tokens.ink,
        backgroundColor: tokens.plate,
        onRefresh: () {
          LloydHaptics.confirm();
          return _load(forceRemote: true);
        },
        child: Scrollbar(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              8,
              20,
              BottomPadding.of(context, extra: 108),
            ),
            children: [
              // Compact Editorial Student Dossier Card (expands smoothly with zoom-out reveal)
              AnimatedBuilder(
                animation: _detailsCurve,
                builder: (context, _) {
                  final t = _detailsCurve.value;
                  final revealScale = lerpDouble(1.07, 1.0, t)!;
                  final borderColor = Color.lerp(
                    tokens.hairline,
                    tokens.hairlineStrong.withValues(alpha: 0.72),
                    t,
                  )!;
                  final detailCount = academicRows.length + personalRows.length;
                  final academicLabel = academicRows.length == 1 ? '1 field' : '${academicRows.length} fields';
                  final personalLabel = personalRows.length == 1 ? '1 field' : '${personalRows.length} fields';
                  final detailSummary = academicRows.isNotEmpty && personalRows.isNotEmpty
                      ? 'Academic & personal · $detailCount fields'
                      : academicRows.isNotEmpty
                          ? 'Academic · $academicLabel'
                          : 'Personal · $personalLabel';

                  return Container(
                    decoration: BoxDecoration(
                      color: tokens.plate,
                      borderRadius: BorderRadius.circular(LloydBrand.radiusExtraLarge),
                      border: Border.all(color: borderColor, width: lerpDouble(1.0, 1.15, t)!),
                      boxShadow: [
                        ...context.pulseGradients.depthShadow,
                        if (t > 0.01)
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: (Theme.of(context).brightness == Brightness.dark ? 0.28 : 0.05) * t,
                            ),
                            blurRadius: lerpDouble(8, 22, t)!,
                            offset: Offset(0, lerpDouble(2, 10, t)!),
                          ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  StudentAvatar(
                                    name: displayName,
                                    photoUrl: _profile.photoUrl,
                                    authToken: _authToken,
                                    size: 64,
                                    borderRadius: 18,
                                  ),
                                  const SizedBox(width: 15),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if (displayName.isEmpty && _isRefreshingProfile) ...[
                                          const SkeletonBlock(height: 22, width: 148, radius: 8),
                                          const SizedBox(height: 6),
                                          const SkeletonBlock(height: 14, width: 112, radius: 6),
                                        ] else ...[
                                          Text(
                                            displayName.isNotEmpty ? displayName : '--',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                                  color: tokens.ink,
                                                  letterSpacing: -0.5,
                                                ),
                                          ),
                                          if (headlineSub.isNotEmpty) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              headlineSub,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                                    color: tokens.inkMuted,
                                                    fontFeatures: const [FontFeature.tabularFigures()],
                                                  ),
                                            ),
                                          ],
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (overall.totalClasses > 0) ...[
                                const SizedBox(height: 16),
                                Divider(color: tokens.hairline, height: 1),
                                const SizedBox(height: 13),
                                IntrinsicHeight(
                                  child: Row(
                                    children: [
                                      _HeroStat(value: overall.percentage.displayValue, label: 'Overall'),
                                      VerticalDivider(color: tokens.hairline, width: 18),
                                      _HeroStat(
                                        value: '${overall.totalPresent}/${overall.totalClasses}',
                                        label: 'Classes',
                                        tabular: true,
                                      ),
                                      VerticalDivider(color: tokens.hairline, width: 18),
                                      _HeroStat(
                                        value: '${overall.subjects.length}',
                                        label: 'Subjects',
                                        tabular: true,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (hasExtraDetails) ...[
                          Divider(color: tokens.hairline, height: 1),
                          Semantics(
                            button: true,
                            expanded: _detailsExpanded,
                            label: _detailsExpanded ? 'Hide student details' : 'Show student details',
                            child: Material(
                              color: tokens.plateSubtle.withValues(alpha: lerpDouble(0.35, 0.70, t)!),
                              child: InkWell(
                                onTap: _toggleDetails,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(minHeight: 50),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                    child: Row(
                                      children: [
                                        Icon(Icons.badge_outlined, size: 17, color: tokens.inkMuted),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            _detailsExpanded ? 'Student details' : detailSummary,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                                  color: tokens.inkMuted,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          _detailsExpanded ? 'Hide' : 'Details',
                                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                                color: tokens.ink,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        const SizedBox(width: 2),
                                        AnimatedRotation(
                                          turns: _detailsExpanded ? 0.5 : 0.0,
                                          duration: reduceMotion
                                              ? Duration.zero
                                              : const Duration(milliseconds: 280),
                                          curve: Curves.easeOutCubic,
                                          child: Icon(
                                            Icons.keyboard_arrow_down_rounded,
                                            size: 19,
                                            color: tokens.ink,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (t > 0.001 || _detailsExpanded)
                            ClipRect(
                              child: Align(
                                alignment: Alignment.topCenter,
                                heightFactor: t.clamp(0.0, 1.0),
                                child: ExcludeSemantics(
                                  excluding: !_detailsExpanded && t < 0.05,
                                  child: FadeTransition(
                                    opacity: _detailsOpacity,
                                    child: RepaintBoundary(
                                      child: Transform.scale(
                                        scale: revealScale,
                                        alignment: Alignment.topCenter,
                                        child: Container(
                                          margin: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                                          decoration: BoxDecoration(
                                            color: tokens.recessed.withValues(alpha: 0.72),
                                            borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
                                            border: Border.all(color: tokens.hairline),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.stretch,
                                            children: [
                                              if (academicRows.isNotEmpty) ...[
                                                const _EmbeddedSectionHeader(title: 'Academic'),
                                                _EmbeddedDossierGroup(children: academicRows),
                                              ],
                                              if (academicRows.isNotEmpty && personalRows.isNotEmpty)
                                                Divider(color: tokens.hairline, height: 1),
                                              if (personalRows.isNotEmpty) ...[
                                                const _EmbeddedSectionHeader(title: 'Personal'),
                                                _EmbeddedDossierGroup(children: personalRows),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 22),
              const SectionLabel(title: 'Attendance goal'),
              _CleanGoalPicker(
                goal: targetGoal,
                onChanged: (next) => ref.read(targetGoalProvider.notifier).setGoal(next),
                onCommitted: (next) => ref.read(widgetSyncServiceProvider).pushSnapshot(
                      overall: overall,
                      targetGoal: next,
                    ),
              ),

              const SizedBox(height: 22),
              const SectionLabel(title: 'Personalize'),
              _RuledSectionPlate(
                children: [
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: Icon(Icons.palette_outlined, color: tokens.ink),
                    title: const Text('Appearance & feel'),
                    subtitle: Text(
                      useDynamic ? 'Dynamic Material You · Haptics' : '${palette.label} · Brightness & haptics',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(color: palette.swatchPrimary, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(color: palette.swatchAccent, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.chevron_right_rounded, size: 18, color: tokens.inkSubtle),
                      ],
                    ),
                    onTap: () {
                      LloydHaptics.tap();
                      context.push('/appearance');
                    },
                  ),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: Icon(Icons.widgets_outlined, color: tokens.ink),
                    title: const Text('Widget studio'),
                    subtitle: const Text('Minimal glass-gradient home widget'),
                    trailing: Icon(Icons.chevron_right_rounded, size: 18, color: tokens.inkSubtle),
                    onTap: () {
                      LloydHaptics.tap();
                      context.push('/widget-studio');
                    },
                  ),
                ],
              ),

              const SizedBox(height: 22),
              const SectionLabel(title: 'Security & notifications'),
              _RuledSectionPlate(
                children: [
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    title: const Text('Biometric app lock'),
                    subtitle: const Text('Prompt fingerprint or face automatically on launch'),
                    value: _appLock,
                    onChanged: (v) async {
                      LloydHaptics.tap();
                      setState(() => _appLock = v);
                      await ref.read(authRepositoryProvider).setAppLockEnabled(v);
                    },
                  ),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: Icon(Icons.fingerprint_rounded, color: tokens.ink),
                    title: const Text('Forget saved biometric login'),
                    onTap: () async {
                      LloydHaptics.warning();
                      await ref.read(authRepositoryProvider).forgetBiometricCredentials();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Saved biometric sign-in removed.')),
                        );
                      }
                    },
                  ),
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    title: const Text('Attendance alerts'),
                    subtitle: Text(
                      _osNotifGranted
                          ? 'Same-day Present & Absent notifications enabled.'
                          : 'Tap to allow notifications.',
                    ),
                    value: _notifEnabled && _osNotifGranted,
                    onChanged: (v) async {
                      LloydHaptics.tap();
                      if (v && !_osNotifGranted) {
                        final granted = await ref.read(notificationServiceProvider).requestPermission();
                        setState(() {
                          _osNotifGranted = granted;
                          _notifEnabled = granted;
                        });
                        await ref
                            .read(appDatabaseProvider)
                            .setMeta('notification_enabled', granted ? 'true' : 'false');
                        if (!granted && context.mounted) {
                          await openAppSettings();
                        }
                        return;
                      }
                      setState(() => _notifEnabled = v);
                      await ref.read(appDatabaseProvider).setMeta('notification_enabled', v ? 'true' : 'false');
                    },
                  ),
                ],
              ),

              const SizedBox(height: 22),
              const SectionLabel(title: 'Reports & app'),
              _RuledSectionPlate(
                children: [
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: Icon(Icons.share_rounded, color: tokens.ink),
                    title: const Text('Share attendance summary'),
                    onTap: () => ReportExportService.shareTextReport(
                      overall,
                      targetGoal: targetGoal,
                    ),
                  ),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: Icon(Icons.table_view_outlined, color: tokens.ink),
                    title: const Text('Export attendance CSV'),
                    onTap: () async {
                      final dir = await getTemporaryDirectory();
                      await ReportExportService.shareCsvFile(
                        overall,
                        dir,
                        targetGoal: targetGoal,
                      );
                    },
                  ),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: Icon(Icons.system_update_rounded, color: tokens.ink),
                    title: const Text('Check for updates'),
                    subtitle: Text(_versionLabel),
                    onTap: _checkUpdates,
                  ),
                ],
              ),

              const SizedBox(height: 22),
              OutlinedButton.icon(
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dlgCtx) => AlertDialog(
                      title: const Text('Sign out?'),
                      content: const Text('Local attendance cache and session tokens will be cleared.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.of(dlgCtx).pop(false), child: const Text('Cancel')),
                        FilledButton(onPressed: () => Navigator.of(dlgCtx).pop(true), child: const Text('Sign out')),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    await ref.read(appSessionProvider.notifier).signOut();
                  }
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: scheme.error,
                  side: BorderSide(color: scheme.error.withValues(alpha: 0.45)),
                  minimumSize: const Size.fromHeight(50),
                ),
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Sign out'),
              ),
              const SizedBox(height: 28),
              // Static attribution strictly isolated to Profile footer (AGENTS.md §2).
              Text(
                'Crafted by Nikhil Pandey · $_versionLabel',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.inkMuted),
              ),
              const SizedBox(height: 6),
              Text(
                'Your ERP password is never stored in plain text. Attendance and tokens stay encrypted on your device and are never sold or shared.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: tokens.inkMuted.withValues(alpha: 0.85),
                      fontSize: 11.5,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RuledSectionPlate extends StatelessWidget {
  const _RuledSectionPlate({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    return Material(
      color: tokens.plate,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
        side: BorderSide(color: tokens.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              Divider(color: tokens.hairline, height: 1, indent: 16, endIndent: 16),
          ],
        ],
      ),
    );
  }
}

/// Clean, meme-free 0%–100% goal picker with tactile stepper, calibrated ruler, slider, and presets.
class _CleanGoalPicker extends StatelessWidget {
  const _CleanGoalPicker({
    required this.goal,
    required this.onChanged,
    required this.onCommitted,
  });

  final int goal;
  final ValueChanged<int> onChanged;
  final ValueChanged<int> onCommitted;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final summary = goal == 0
        ? 'Alerts paused — no minimum threshold'
        : goal < 60
            ? 'Below typical university criteria'
            : goal < 75
                ? 'Condonation buffer range'
                : goal == 75
                    ? 'Standard 75% requirement'
                    : goal < 100
                        ? 'Extra safety margin above standard'
                        : 'Perfect attendance — zero misses allowed';

    void step(int delta) {
      final next = (goal + delta).clamp(0, 100);
      if (next == goal) return;
      LloydHaptics.selection();
      onChanged(next);
      onCommitted(next);
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tokens.plate,
        borderRadius: BorderRadius.circular(LloydBrand.radiusExtraLarge),
        border: Border.all(color: tokens.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Decrease goal',
                onPressed: goal > 0 ? () => step(-1) : null,
                icon: const Icon(Icons.remove_rounded, size: 19),
                style: IconButton.styleFrom(
                  backgroundColor: tokens.recessed,
                  foregroundColor: tokens.ink,
                  side: BorderSide(color: tokens.hairline),
                  minimumSize: const Size(44, 44),
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    AnimatedSwitcher(
                      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
                      child: Text(
                        '$goal%',
                        key: ValueKey(goal),
                        style: Theme.of(context).textTheme.displaySmall?.copyWith(
                              color: tokens.ink,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      summary,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.inkMuted),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Increase goal',
                onPressed: goal < 100 ? () => step(1) : null,
                icon: const Icon(Icons.add_rounded, size: 19),
                style: IconButton.styleFrom(
                  backgroundColor: tokens.recessed,
                  foregroundColor: tokens.ink,
                  side: BorderSide(color: tokens.hairline),
                  minimumSize: const Size(44, 44),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Slider(
            value: goal.toDouble(),
            min: 0,
            max: 100,
            divisions: 100,
            label: '$goal%',
            onChanged: (v) {
              final next = v.round();
              if (next != goal && next % 5 == 0) LloydHaptics.selection();
              onChanged(next);
            },
            onChangeEnd: (v) {
              LloydHaptics.confirm();
              onCommitted(v.round());
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [0, 50, 65, 75, 85, 90, 100].map((preset) {
              return ChoiceChip(
                label: Text('$preset%'),
                selected: goal == preset,
                visualDensity: VisualDensity.compact,
                onSelected: (_) {
                  LloydHaptics.selection();
                  onChanged(preset);
                  onCommitted(preset);
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _EmbeddedSectionHeader extends StatelessWidget {
  const _EmbeddedSectionHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: tokens.inkMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.65,
            ),
      ),
    );
  }
}

class _EmbeddedDossierGroup extends StatelessWidget {
  const _EmbeddedDossierGroup({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    return Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          children[i],
          if (i < children.length - 1)
            Divider(color: tokens.hairline.withValues(alpha: 0.7), height: 1, indent: 16, endIndent: 16),
        ],
      ],
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.value, required this.label, this.tabular = false});
  final String value;
  final String label;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: tokens.ink,
                  fontWeight: FontWeight.w800,
                  fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _DossierRow extends StatelessWidget {
  const _DossierRow({
    required this.label,
    required this.value,
    this.tabular = false,
  });

  final String label;
  final String value;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: tokens.ink,
                    fontWeight: FontWeight.w600,
                    fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
