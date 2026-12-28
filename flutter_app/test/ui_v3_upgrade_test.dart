import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lloyd_attendance/data/database/app_database.dart';
import 'package:lloyd_attendance/data/repositories/attendance_repository.dart';
import 'package:lloyd_attendance/data/repositories/auth_repository.dart';
import 'package:lloyd_attendance/data/services/erp_api_service.dart';
import 'package:lloyd_attendance/data/services/notification_service.dart';
import 'package:lloyd_attendance/domain/models/attendance_models.dart';
import 'package:lloyd_attendance/ui/core/motion/lloyd_motion.dart';
import 'package:lloyd_attendance/ui/core/providers.dart';
import 'package:lloyd_attendance/ui/core/router/app_router.dart';
import 'package:lloyd_attendance/ui/core/theme/lloyd_theme.dart';
import 'package:lloyd_attendance/ui/core/widgets/shared_widgets.dart';
import 'package:lloyd_attendance/ui/features/dashboard/dashboard_view_model.dart';
import 'package:lloyd_attendance/ui/features/dashboard/home_layout_picker.dart';
import 'package:lloyd_attendance/ui/features/profile/profile_view.dart';
import 'package:lloyd_attendance/ui/features/receipts/fee_receipts_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';

class _MemHomeLayoutNotifier extends HomeLayoutNotifier {
  @override
  HomeLayout build() => HomeLayout.editorial;

  @override
  Future<void> setLayout(HomeLayout layout) async => state = layout;
}

class _FixedDashboardNotifier extends DashboardViewModel {
  _FixedDashboardNotifier(this._overall);
  final OverallAttendance _overall;

  @override
  DashboardState build() => DashboardState(isLoading: false, overall: _overall);

  @override
  Future<void> refresh() async {}
}

class _FixedSession extends AppSessionNotifier {
  @override
  AppBootstrapState build() => const AppBootstrapState(
        sessionStatus: AppSessionStatus.authenticated,
        studentName: 'Sample Student',
        admissionNo: 'S0001',
      );
}

class _MockAppDatabase extends Mock implements AppDatabase {}
class _MockAttendanceRepo extends Mock implements AttendanceRepository {}
class _MockAuthRepo extends Mock implements AuthRepository {}
class _MockErpApi extends Mock implements ErpApiService {}
class _MockNotificationService extends Mock implements NotificationService {}

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final hi = math.max(l1, l2);
  final lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  setUpAll(() {
    registerFallbackValue(const UserProfileInfo());
  });

  test('All 6 palettes meet WCAG AA (>=4.5:1) contrast for primary and muted ink in Light & Obsidian Dark', () {
    for (final p in AppPalette.values) {
      for (final theme in [LloydTheme.light(p), LloydTheme.dark(p)]) {
        final s = theme.colorScheme;
        final tokens = theme.extension<LloydSurfaceTokens>()!;
        expect(
          _contrastRatio(s.onSurface, s.surface),
          greaterThanOrEqualTo(4.5),
          reason: '${p.id} ${s.brightness} onSurface/surface contrast',
        );
        expect(
          _contrastRatio(s.onSurfaceVariant, s.surface),
          greaterThanOrEqualTo(4.5),
          reason: '${p.id} ${s.brightness} onSurfaceVariant/surface contrast',
        );
        expect(
          _contrastRatio(s.onSurfaceVariant, tokens.plate),
          greaterThanOrEqualTo(4.5),
          reason: '${p.id} ${s.brightness} onSurfaceVariant/plate contrast',
        );
        expect(
          _contrastRatio(tokens.dockActiveInk, tokens.dockActivePill),
          greaterThanOrEqualTo(7.0),
          reason: '${p.id} ${s.brightness} floating dock active pill contrast',
        );
        // Dark mode stays neutral obsidian (low chroma, deep black ground).
        if (s.brightness == Brightness.dark) {
          expect(s.surface.computeLuminance(), lessThan(0.01));
        }
      }
    }
  });

  test('FeeReceiptsView countSummary uses clean singular and plural grammar', () {
    expect(FeeReceiptsView.countSummary(1, isReceipts: true), equals('Verified across 1 receipt'));
    expect(FeeReceiptsView.countSummary(2, isReceipts: true), equals('Verified across 2 receipts'));
    expect(FeeReceiptsView.countSummary(1, isReceipts: false), equals('Recorded across 1 payment'));
    expect(FeeReceiptsView.countSummary(3, isReceipts: false), equals('Recorded across 3 payments'));
  });

  test('Display type styles omit tnum so SchibstedGrotesk punctuation stays tightly kerned', () {
    final light = LloydTheme.light(AppPalette.honeyLinen).textTheme;
    final dark = LloydTheme.dark(AppPalette.honeyLinen).textTheme;
    expect(light.displayLarge?.fontFeatures, isNull);
    expect(light.displaySmall?.fontFeatures, isNull);
    expect(dark.displayLarge?.fontFeatures, isNull);
    expect(dark.displaySmall?.fontFeatures, isNull);
  });

  testWidgets('AttendanceRhythmStrip handles 1, 4, and 12 subjects including 0% and 100% bounds', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LloydTheme.light(AppPalette.honeyLinen),
        home: const Scaffold(
          body: SizedBox(
            width: 353,
            child: Column(
              children: [
                AttendanceRhythmStrip(percentages: [100.0], goalPercentage: 75, height: 36),
                AttendanceRhythmStrip(percentages: [60.0, 70.8, 87.5, 95.0], goalPercentage: 75, height: 36),
                AttendanceRhythmStrip(
                  percentages: [0, 12, 35, 50, 65, 70, 75, 80, 85, 90, 95, 100],
                  goalPercentage: 75,
                  height: 36,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AttendanceRhythmStrip), findsNWidgets(3));
  });

  testWidgets('ProjectionCurveChart safely renders boundary goals (0%, 100%) and empty 0/0 baselines', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LloydTheme.dark(AppPalette.inkStone),
        home: const Scaffold(
          body: Column(
            children: [
              ProjectionCurveChart(baselinePresent: 0, baselineTotal: 0, addPresent: 0, addAbsent: 0, goalPercentage: 0),
              ProjectionCurveChart(baselinePresent: 0, baselineTotal: 20, addPresent: 5, addAbsent: 5, goalPercentage: 100),
              ProjectionCurveChart(baselinePresent: 20, baselineTotal: 20, addPresent: 0, addAbsent: 10, goalPercentage: 100),
              ProjectionCurveChart(baselinePresent: 15, baselineTotal: 20, addPresent: 4, addAbsent: 2, goalPercentage: 75),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ProjectionCurveChart), findsNWidgets(4));
  });

  testWidgets('FloatingNavDock animates elastic capsule between tabs and fires selection callback', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => MaterialApp(
          theme: LloydTheme.dark(AppPalette.honeyLinen),
          home: Scaffold(
            bottomNavigationBar: FloatingNavDock(
              selectedIndex: selected,
              onSelected: (i) => setState(() => selected = i),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Services'));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpAndSettle();
    expect(selected, equals(2));

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(selected, equals(3));
  });

  test('HomeLayout.fromId resolves all 4 variants and falls back safely to editorial', () {
    for (final layout in HomeLayout.values) {
      expect(HomeLayout.fromId(layout.id), equals(layout));
    }
    expect(HomeLayout.fromId('unknown'), equals(HomeLayout.editorial));
    expect(HomeLayout.fromId(null), equals(HomeLayout.editorial));
  });

  testWidgets('HomeLayoutSelectorGrid renders all 4 options and updates selected layout', (tester) async {
    HomeLayout? picked;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [homeLayoutProvider.overrideWith(_MemHomeLayoutNotifier.new)],
        child: MaterialApp(
          theme: LloydTheme.light(AppPalette.honeyLinen),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: HomeLayoutSelectorGrid(onPicked: (l) => picked = l),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Editorial'), findsOneWidget);
    expect(find.text('Minimal'), findsOneWidget);
    expect(find.text('Dial'), findsOneWidget);
    expect(find.text('Focus'), findsOneWidget);

    await tester.tap(find.text('Minimal'));
    await tester.pumpAndSettle();
    expect(picked, equals(HomeLayout.minimal));

    await tester.tap(find.text('Dial'));
    await tester.pumpAndSettle();
    expect(picked, equals(HomeLayout.dial));

    await tester.tap(find.text('Focus'));
    await tester.pumpAndSettle();
    expect(picked, equals(HomeLayout.focus));
  });

  testWidgets('ProfileView starts collapsed, expands with smooth scale transition, and collapses again', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'Lloyd Attendance',
      packageName: 'com.lloyd.attendance',
      version: '2.0.0',
      buildNumber: '1081',
      buildSignature: '',
    );

    final mockDb = _MockAppDatabase();
    final mockRepo = _MockAttendanceRepo();
    final mockAuth = _MockAuthRepo();
    final mockErp = _MockErpApi();
    final mockNotif = _MockNotificationService();

    const sampleProfile = UserProfileInfo(
      studentId: 42,
      name: 'Sample Student',
      admissionNo: 'S0001',
      rollNo: '01',
      registrationNo: 'REG-001',
      course: 'Sample Course',
      branch: 'Sample Branch',
      semester: 'Sem 1',
      section: 'S-1',
      role: 'student',
      email: 'sample@example.edu',
      phone: '9999900000',
      dob: '2004-05-10',
      gender: 'Unspecified',
      bloodGroup: 'O+',
    );
    final sampleOverall = OverallAttendance(
      studentId: 42,
      studentName: 'Sample Student',
      rollNumber: '01',
      section: 'S-1',
      totalPresent: 76,
      totalAbsent: 20,
      totalClasses: 96,
      percentage: AttendancePercentage.of(76, 96),
      health: AttendanceHealth.healthy,
      thresholds: const {},
      subjects: const [],
      isHistoryComplete: true,
      lastUpdatedMillis: 1,
    );

    when(() => mockDb.getMeta(any())).thenAnswer((_) async => null);
    when(() => mockRepo.loadCachedProfile()).thenAnswer((_) async => sampleProfile);
    when(() => mockAuth.isAppLockEnabled()).thenAnswer((_) async => false);
    when(() => mockNotif.hasPermission()).thenAnswer((_) async => true);
    when(() => mockErp.getAccessToken()).thenAnswer((_) async => null);
    when(() => mockErp.fetchProfile()).thenAnswer((_) async => sampleProfile);
    when(() => mockRepo.saveProfile(any())).thenAnswer((_) async {});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(mockDb),
          attendanceRepositoryProvider.overrideWithValue(mockRepo),
          authRepositoryProvider.overrideWithValue(mockAuth),
          erpApiServiceProvider.overrideWithValue(mockErp),
          notificationServiceProvider.overrideWithValue(mockNotif),
          appSessionProvider.overrideWith(_FixedSession.new),
          dashboardViewModelProvider.overrideWith(() => _FixedDashboardNotifier(sampleOverall)),
        ],
        child: MaterialApp(
          theme: LloydTheme.light(AppPalette.honeyLinen),
          home: const ProfileView(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Initially collapsed: header visible, detailed academic/personal fields hidden.
    expect(find.text('Sample Student'), findsOneWidget);
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('sample@example.edu'), findsNothing);
    expect(find.text('REG-001'), findsNothing);
    expect(find.text('9999900000'), findsNothing);
    expect(find.text('Attendance goal'), findsOneWidget);

    // Expand card and verify zoom-out settle animates mid-flight and reveals details.
    await tester.tap(find.text('Details'));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.byType(Transform), findsWidgets);
    await tester.pumpAndSettle();
    expect(find.text('Hide'), findsOneWidget);
    expect(find.text('sample@example.edu'), findsOneWidget);
    expect(find.text('REG-001'), findsOneWidget);
    expect(find.text('9999900000'), findsOneWidget);

    // Collapse card cleanly.
    await tester.tap(find.text('Hide'));
    await tester.pumpAndSettle();
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('sample@example.edu'), findsNothing);
    expect(find.text('REG-001'), findsNothing);
  });

  testWidgets('ProfileView honors disableAnimations when toggling details card', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'Lloyd Attendance',
      packageName: 'com.lloyd.attendance',
      version: '2.0.0',
      buildNumber: '1081',
      buildSignature: '',
    );

    final mockDb = _MockAppDatabase();
    final mockRepo = _MockAttendanceRepo();
    final mockAuth = _MockAuthRepo();
    final mockErp = _MockErpApi();
    final mockNotif = _MockNotificationService();

    const sampleProfile = UserProfileInfo(
      studentId: 7,
      name: 'Motion Check',
      admissionNo: 'S0007',
      email: 'check@example.edu',
    );
    when(() => mockDb.getMeta(any())).thenAnswer((_) async => null);
    when(() => mockRepo.loadCachedProfile()).thenAnswer((_) async => sampleProfile);
    when(() => mockAuth.isAppLockEnabled()).thenAnswer((_) async => false);
    when(() => mockNotif.hasPermission()).thenAnswer((_) async => false);
    when(() => mockErp.getAccessToken()).thenAnswer((_) async => null);
    when(() => mockErp.fetchProfile()).thenAnswer((_) async => sampleProfile);
    when(() => mockRepo.saveProfile(any())).thenAnswer((_) async {});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(mockDb),
          attendanceRepositoryProvider.overrideWithValue(mockRepo),
          authRepositoryProvider.overrideWithValue(mockAuth),
          erpApiServiceProvider.overrideWithValue(mockErp),
          notificationServiceProvider.overrideWithValue(mockNotif),
          appSessionProvider.overrideWith(_FixedSession.new),
          dashboardViewModelProvider.overrideWith(() => _FixedDashboardNotifier(OverallAttendance.empty)),
        ],
        child: MaterialApp(
          theme: LloydTheme.dark(AppPalette.honeyLinen),
          home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: ProfileView(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('check@example.edu'), findsNothing);
    await tester.tap(find.text('Details'));
    await tester.pump(); // Single frame snap under reduced motion.
    expect(find.text('check@example.edu'), findsOneWidget);
    expect(find.text('Hide'), findsOneWidget);
  });

  testWidgets('showQuickActionsSheet renders 10 tiles without overflow on 360x800 at 1.3x text scale', (tester) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: LloydTheme.light(AppPalette.honeyLinen),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(1.3),
          ),
          child: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showQuickActionsSheet(
                  context: context,
                  actions: List.generate(
                    10,
                    (i) => QuickActionItem(
                      icon: Icons.widgets_outlined,
                      label: 'Action ${i + 1}',
                      subtitle: 'Subtitle text',
                      onTap: () {},
                    ),
                  ),
                ),
                child: const Text('Open sheet'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    expect(find.text('Action 1'), findsOneWidget);
    expect(find.text('Action 10'), findsOneWidget);
  });
}
