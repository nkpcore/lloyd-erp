import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lloyd_attendance/domain/models/attendance_models.dart';
import 'package:lloyd_attendance/ui/core/providers.dart';
import 'package:lloyd_attendance/ui/core/theme/lloyd_theme.dart';
import 'package:lloyd_attendance/ui/core/widgets/shared_widgets.dart';
import 'package:lloyd_attendance/ui/core/widgets/immersive_splash.dart';
import 'package:lloyd_attendance/ui/features/appearance/appearance_view.dart';
import 'package:lloyd_attendance/ui/features/calendar/calendar_view_model.dart';
import 'package:lloyd_attendance/ui/features/onboarding/new_user_onboarding_view.dart';
import 'package:lloyd_attendance/ui/features/simulation/simulation_view.dart';
import 'package:material_ui/material_ui.dart';

class _FixedGoalNotifier extends TargetGoalNotifier {
  _FixedGoalNotifier(this._initial);
  final int _initial;

  @override
  int build() => _initial;

  @override
  Future<void> setGoal(int value) async {
    state = value.clamp(0, 100);
  }
}

void main() {
  testWidgets('AttendanceRingGauge shows NoData dash for 0/0', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LloydTheme.light(),
        home: const Scaffold(
          body: AttendanceRingGauge(
            percentage: NoAttendanceData(),
            health: AttendanceHealth.unrecorded,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('--.-%'), findsOneWidget);
  });

  testWidgets('QuickActionsSheet renders tactile grid items and invokes callback', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: LloydTheme.dark(),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showQuickActionsSheet(
                  context: context,
                  actions: [
                    QuickActionItem(
                      icon: Icons.calendar_month_rounded,
                      label: 'Calendar',
                      subtitle: 'Heatmap & search',
                      onTap: () => tapped = true,
                    ),
                  ],
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Quick actions'), findsOneWidget);
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    expect(tapped, isTrue);
  });

  testWidgets('SimulationView allows switching target threshold chips and honors custom goal', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          targetGoalProvider.overrideWith(() => _FixedGoalNotifier(65)),
        ],
        child: MaterialApp(
          theme: LloydTheme.light(),
          home: const SimulationView(
            subjectName: 'Overall',
            baselinePresent: 30,
            baselineTotal: 40,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('75.0%'), findsOneWidget);
    expect(find.text('65%'), findsOneWidget);
    expect(find.text('Safe to skip 6 classes'), findsOneWidget);
    expect(find.textContaining('at or above 65%'), findsOneWidget);
    await tester.tap(find.text('80%'));
    await tester.pumpAndSettle();
    expect(find.textContaining('80%'), findsWidgets);
  });

  testWidgets('SimulationView handles 0% free-pass and 100% locked-out / perfect streak goals', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [targetGoalProvider.overrideWith(() => _FixedGoalNotifier(0))],
        child: MaterialApp(
          theme: LloydTheme.light(),
          home: const SimulationView(subjectName: 'Math', baselinePresent: 10, baselineTotal: 20),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Skip literally anything'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('locked-100'),
        overrides: [targetGoalProvider.overrideWith(() => _FixedGoalNotifier(100))],
        child: MaterialApp(
          theme: LloydTheme.light(),
          home: const SimulationView(subjectName: 'Math', baselinePresent: 19, baselineTotal: 20),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('100% is mathematically locked out'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('perfect-100'),
        overrides: [targetGoalProvider.overrideWith(() => _FixedGoalNotifier(100))],
        child: MaterialApp(
          theme: LloydTheme.light(),
          home: const SimulationView(subjectName: 'Math', baselinePresent: 20, baselineTotal: 20),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Perfect streak intact'), findsOneWidget);
  });

  test('CalendarViewModel converts UTC ISO timestamps to IST and resets filters/today', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(calendarViewModelProvider.notifier);
    // 2026-12-25T20:30:00Z == 2026-12-26 02:00 IST
    notifier.jumpToDateString('2026-12-25T20:30:00Z', recordId: '77');
    expect(container.read(calendarViewModelProvider).selectedDateKey, equals('2026-12-26'));
    expect(container.read(calendarViewModelProvider).highlightedRecordId, equals('77'));

    notifier.setSearchQuery('Physics');
    notifier.setStatusFilter('absent');
    notifier.clearFilters();
    expect(container.read(calendarViewModelProvider).searchQuery, isEmpty);
    expect(container.read(calendarViewModelProvider).statusFilter, equals('all'));

    notifier.goToToday(now: DateTime(2026, 11, 5));
    expect(container.read(calendarViewModelProvider).selectedDateKey, equals('2026-11-05'));
    expect(container.read(calendarViewModelProvider).highlightedRecordId, isNull);
  });

  test('ThemeMode defaults light-first and all AppPalette dark themes have white base text & high contrast', () {
    for (final palette in AppPalette.values) {
      final light = LloydTheme.light(palette);
      final dark = LloydTheme.dark(palette);
      expect(light.brightness, equals(Brightness.light));
      expect(dark.brightness, equals(Brightness.dark));
      expect(light.colorScheme.onSurface.computeLuminance(), lessThan(0.15));
      expect(dark.colorScheme.onSurface.computeLuminance(), greaterThan(0.75));
      expect(dark.scaffoldBackgroundColor.computeLuminance(), lessThan(0.05));
    }
    expect(AppPalette.fromId('unknown'), equals(AppPalette.honeyLinen));
    expect(AppPalette.fromId('cobalt_ink'), equals(AppPalette.cobaltInk));
  });

  testWidgets('ThresholdRail renders pin labels and handles null/0/100 cleanly with SchibstedGrotesk', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LloydTheme.light(AppPalette.honeyLinen),
        home: const Scaffold(
          body: Column(
            children: [
              ThresholdRail(percentage: null, goalPercentage: 75, color: Colors.grey, showPinLabel: true),
              ThresholdRail(percentage: 0, goalPercentage: 0, color: Colors.green, showPinLabel: true),
              ThresholdRail(percentage: 100, goalPercentage: 100, color: Colors.teal, showPinLabel: true),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Goal 75%'), findsOneWidget);
    expect(find.text('Goal 0%'), findsOneWidget);
    expect(find.text('Goal 100%'), findsOneWidget);
    expect(LloydTheme.light().textTheme.displayLarge?.fontFamily, equals('SchibstedGrotesk'));
  });

  testWidgets('ImmersiveSplashView renders LloydBrandMark without spinner or orbit', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LloydTheme.light(AppPalette.honeyLinen),
        home: const ImmersiveSplashView(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(LloydBrandMark), findsOneWidget);
    expect(find.text('Lloyd Attendance'), findsOneWidget);
    expect(find.text('Encrypted student workspace'), findsOneWidget);
    expect(find.textContaining('orbit', findRichText: true), findsNothing);
  });

  testWidgets('AppearanceView renders live preview, brightness, Dynamic You toggle, palettes, and haptics', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: LloydTheme.light(AppPalette.honeyLinen),
          home: const AppearanceView(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.byType(AttendanceRingGauge), findsOneWidget);
    expect(find.byType(ThresholdRail), findsOneWidget);
    expect(find.text('Live theme preview'), findsOneWidget);
    expect(find.text('Home layout'), findsOneWidget);
    expect(find.textContaining('orbit', findRichText: true), findsNothing);
    await tester.scrollUntilVisible(find.text('Dynamic Material You'), 250);
    expect(find.text('Dynamic Material You'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Honey Linen'), 250);
    expect(find.text('Honey Linen'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Haptic feedback'), 250);
    expect(find.text('Haptic feedback'), findsOneWidget);
  });

  testWidgets('NewUserOnboardingView transitions warmly across 3 steps with Skip, Back, and live goal controls', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [targetGoalProvider.overrideWith(() => _FixedGoalNotifier(80))],
        child: MaterialApp(
          theme: LloydTheme.light(AppPalette.honeyLinen),
          home: const NewUserOnboardingView(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('See where you stand, instantly.'), findsOneWidget);
    expect(find.text('At a glance'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Pick your own target.'), findsOneWidget);
    expect(find.text('Save 80% target'), findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);

    await tester.tap(find.text('85%'));
    await tester.pumpAndSettle();
    expect(find.text('Save 85% target'), findsOneWidget);

    await tester.tap(find.text('Save 85% target'));
    await tester.pumpAndSettle();
    expect(find.text('Only get tapped when it matters.'), findsOneWidget);
    expect(find.text('Allow alerts & sign in'), findsOneWidget);
    expect(find.text('Not now, go to sign in'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Pick your own target.'), findsOneWidget);
  });

  testWidgets('FadeSlideIn cancels delayed timer cleanly when disposed early', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LloydTheme.light(AppPalette.honeyLinen),
        home: const Scaffold(
          body: FadeSlideIn(
            delay: Duration(milliseconds: 500),
            child: Text('Delayed item'),
          ),
        ),
      ),
    );
    expect(find.text('Delayed item'), findsOneWidget);
    // Dispose immediately before the 500ms delay fires; test framework asserts no pending timers.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('StudentAvatar preserves aspect ratio (memCacheHeight null) and builds ERP asset fallbacks', (tester) async {
    expect(
      StudentAvatar.buildCandidateUrls('https://erp.lloydcollege.in/api/assets/teachers/12.webp'),
      equals([
        'https://erp.lloydcollege.in/api/assets/teachers/12.webp',
        'https://erp.lloydcollege.in/assets/teachers/12.webp',
      ]),
    );
    expect(
      StudentAvatar.buildCandidateUrls('https://erp.lloydcollege.in/uploads/students/5.jpg'),
      equals([
        'https://erp.lloydcollege.in/uploads/students/5.jpg',
        'https://erp.lloydcollege.in/api/assets/uploads/students/5.jpg',
      ]),
    );
    expect(
      StudentAvatar.buildCandidateUrls('http://erp.lloydcollege.in/a.jpg'),
      isEmpty,
    );
    expect(
      StudentAvatar.shouldAttachBearerHeader('https://erp.lloydcollege.in/api/assets/students/1.jpg'),
      isTrue,
    );
    expect(
      StudentAvatar.shouldAttachBearerHeader('https://erp.lloydcollege.in/api/assets/students/1.jpg?token=abc&exp=999'),
      isFalse,
    );
    expect(
      StudentAvatar.shouldAttachBearerHeader('https://cdn.example.com/photo.jpg'),
      isFalse,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: LloydTheme.light(AppPalette.honeyLinen),
        home: const Scaffold(
          body: Center(
            child: StudentAvatar(
              name: 'Test Student',
              photoUrl: 'https://erp.lloydcollege.in/api/assets/students/1.jpg',
              size: 76,
            ),
          ),
        ),
      ),
    );
    final img = tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage));
    expect(img.memCacheWidth, isNotNull);
    expect(img.memCacheHeight, isNull);
    expect(img.alignment, equals(Alignment.topCenter));
  });
}
