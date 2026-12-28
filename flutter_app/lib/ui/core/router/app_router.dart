import 'dart:ui';

import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/services/fleet_api_service.dart';
import '../../../data/services/syllabus_asset_service.dart';
import '../../../domain/models/attendance_models.dart';
import '../../features/appearance/appearance_view.dart';
import '../../features/auth/login_view.dart';
import '../../features/calendar/calendar_view.dart';
import '../../features/dashboard/dashboard_view.dart';
import '../../features/feedback/feedback_view.dart';
import '../../features/latest/latest_attendance_view.dart';
import '../../features/lock/lock_views.dart';
import '../../features/onboarding/new_user_onboarding_view.dart';
import '../../features/profile/profile_view.dart';
import '../../features/receipts/fee_receipts_view.dart';
import '../../features/services/services_hub_view.dart';
import '../../features/simulation/simulation_view.dart';
import '../../features/subject/subject_detail_view.dart';
import '../../features/syllabus/syllabus_views.dart';
import '../../features/widget_studio/widget_studio_view.dart';
import '../haptics/lloyd_haptics.dart';
import '../motion/lloyd_motion.dart';
import '../providers.dart';
import '../theme/lloyd_theme.dart';
import '../widgets/immersive_splash.dart';

/// Shared-axis spatial route transition (subtle scale + fade + whisper vertical settle).
CustomTransitionPage<void> _smoothPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 210),
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
      final curved = animation.drive(CurveTween(curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.975, end: 1.0).animate(curved),
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
}

class _RouterRefreshNotifier extends ChangeNotifier {
  void trigger() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.onDispose(refreshNotifier.dispose);

  ref.listen(
    appSessionProvider.select((s) => (s.sessionStatus, s.introSeen, s.accessDecision)),
    (prev, next) {
      if (prev != next) refreshNotifier.trigger();
    },
  );

  final router = GoRouter(
    initialLocation: '/dashboard',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final session = ref.read(appSessionProvider);
      final loc = state.matchedLocation;
      if (session.accessDecision is AccessMaintenance ||
          session.accessDecision is AccessRevoked ||
          session.accessDecision is AccessOutdatedVersion) {
        return loc == '/lockout' ? null : '/lockout';
      }
      if (session.sessionStatus == AppSessionStatus.loading) {
        return loc == '/splash' ? null : '/splash';
      }
      if (session.sessionStatus == AppSessionStatus.unauthenticated) {
        if (!session.introSeen) {
          return loc == '/onboarding' ? null : '/onboarding';
        }
        return loc == '/login' ? null : '/login';
      }
      if (session.sessionStatus == AppSessionStatus.locked) {
        return loc == '/lock' ? null : '/lock';
      }
      if (!session.introSeen) {
        return loc == '/onboarding' ? null : '/onboarding';
      }
      if (loc == '/splash' || loc == '/login' || loc == '/lock' || loc == '/lockout' || loc == '/onboarding') {
        return '/dashboard';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        pageBuilder: (_, state) => _smoothPage(state, const ImmersiveSplashView()),
      ),
      GoRoute(path: '/onboarding', pageBuilder: (_, state) => _smoothPage(state, const NewUserOnboardingView())),
      GoRoute(path: '/login', pageBuilder: (_, state) => _smoothPage(state, const LoginView())),
      GoRoute(path: '/lock', pageBuilder: (_, state) => _smoothPage(state, const AppLockView())),
      GoRoute(
        path: '/lockout',
        pageBuilder: (_, state) => _smoothPage(
          state,
          AccessLockoutView(decision: ref.read(appSessionProvider).accessDecision),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => _MainShellScaffold(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/dashboard', builder: (_, _) => const DashboardView())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/calendar',
                builder: (_, state) => CalendarView(
                  initialDate: state.uri.queryParameters['date'],
                  initialRecordId: state.uri.queryParameters['recordId'],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/services', builder: (_, _) => const ServicesHubView())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfileView())],
          ),
        ],
      ),
      GoRoute(path: '/latest', pageBuilder: (_, state) => _smoothPage(state, const LatestAttendanceView())),
      GoRoute(
        path: '/subject',
        pageBuilder: (_, state) {
          final extra = state.extra;
          if (extra is SubjectAttendance) return _smoothPage(state, SubjectDetailView(subject: extra));
          return _smoothPage(state, const Scaffold(body: Center(child: Text('Subject details unavailable.'))));
        },
      ),
      GoRoute(
        path: '/simulation',
        pageBuilder: (_, state) => _smoothPage(
          state,
          SimulationView(
            subjectName: state.uri.queryParameters['name'] ?? 'Overall',
            baselinePresent: int.tryParse(state.uri.queryParameters['present'] ?? '') ?? 0,
            baselineTotal: int.tryParse(state.uri.queryParameters['total'] ?? '') ?? 0,
          ),
        ),
      ),
      GoRoute(path: '/syllabus', pageBuilder: (_, state) => _smoothPage(state, const SyllabusBrowserView())),
      GoRoute(
        path: '/syllabus/detail',
        pageBuilder: (_, state) {
          final extra = state.extra;
          if (extra is SyllabusCourse) return _smoothPage(state, SyllabusDetailView(course: extra));
          return _smoothPage(state, const SyllabusBrowserView());
        },
      ),
      GoRoute(
        path: '/syllabus/pdf',
        pageBuilder: (_, state) => _smoothPage(
          state,
          SyllabusPdfViewerView(
            initialPage: int.tryParse(state.uri.queryParameters['page'] ?? '') ?? 0,
          ),
        ),
      ),
      GoRoute(path: '/receipts', pageBuilder: (_, state) => _smoothPage(state, const FeeReceiptsView())),
      GoRoute(path: '/feedback', pageBuilder: (_, state) => _smoothPage(state, const FeedbackView())),
      GoRoute(path: '/appearance', pageBuilder: (_, state) => _smoothPage(state, const AppearanceView())),
      GoRoute(path: '/widget-studio', pageBuilder: (_, state) => _smoothPage(state, const WidgetStudioView())),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class _MainShellScaffold extends StatelessWidget {
  const _MainShellScaffold({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: FloatingNavDock(
        selectedIndex: navigationShell.currentIndex,
        onSelected: (idx) {
          LloydHaptics.selection();
          navigationShell.goBranch(
            idx,
            initialLocation: idx == navigationShell.currentIndex,
          );
        },
      ),
    );
  }
}

class _DockDestination {
  const _DockDestination(this.icon, this.selectedIcon, this.label);
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Editorial Floating Glass-Pill Bottom Dock with **elastic liquid capsule indicator**.
/// Leading edge springs ahead of the trailing edge so the capsule stretches fluidly
/// mid-transition, with crisp ink-inverted active styling in both Light & Obsidian Dark.
class FloatingNavDock extends StatefulWidget {
  const FloatingNavDock({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  State<FloatingNavDock> createState() => _FloatingNavDockState();
}

class _FloatingNavDockState extends State<FloatingNavDock> with TickerProviderStateMixin {
  static const List<_DockDestination> _items = [
    _DockDestination(Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, 'Home'),
    _DockDestination(Icons.calendar_month_outlined, Icons.calendar_month_rounded, 'Calendar'),
    _DockDestination(Icons.widgets_outlined, Icons.widgets_rounded, 'Services'),
    _DockDestination(Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
  ];

  late final AnimationController _leadCtrl;
  late final AnimationController _trailCtrl;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _leadCtrl = AnimationController.unbounded(vsync: this, value: widget.selectedIndex.toDouble());
    _trailCtrl = AnimationController.unbounded(vsync: this, value: widget.selectedIndex.toDouble());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  @override
  void didUpdateWidget(covariant FloatingNavDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex == widget.selectedIndex) return;
    final target = widget.selectedIndex.toDouble();
    if (_reduceMotion) {
      _leadCtrl.value = target;
      _trailCtrl.value = target;
      return;
    }
    final movingRight = target > _leadCtrl.value;
    final fast = LloydSprings.spatialFast;
    final slow = SpringDescription.withDampingRatio(mass: 1.15, stiffness: 320, ratio: 0.78);
    if (movingRight) {
      _leadCtrl.animateWith(SpringSimulation(fast, _leadCtrl.value, target, _leadCtrl.velocity));
      _trailCtrl.animateWith(SpringSimulation(slow, _trailCtrl.value, target, _trailCtrl.velocity));
    } else {
      _trailCtrl.animateWith(SpringSimulation(fast, _trailCtrl.value, target, _trailCtrl.velocity));
      _leadCtrl.animateWith(SpringSimulation(slow, _leadCtrl.value, target, _leadCtrl.velocity));
    }
  }

  @override
  void dispose() {
    _leadCtrl.dispose();
    _trailCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final animDuration = _reduceMotion ? Duration.zero : const Duration(milliseconds: 220);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
        child: RepaintBoundary(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                height: 64,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: tokens.dockFill,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: tokens.dockBorder, width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.08),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final slotWidth = constraints.maxWidth / _items.length;
                    return Stack(
                      children: [
                        AnimatedBuilder(
                          animation: Listenable.merge([_leadCtrl, _trailCtrl]),
                          builder: (_, _) {
                            final leftIdx = (_trailCtrl.value < _leadCtrl.value ? _trailCtrl.value : _leadCtrl.value)
                                .clamp(0.0, _items.length - 1.0);
                            final rightIdx = (_trailCtrl.value > _leadCtrl.value ? _trailCtrl.value : _leadCtrl.value)
                                .clamp(0.0, _items.length - 1.0);
                            final leftPx = leftIdx * slotWidth;
                            final widthPx = (rightIdx - leftIdx + 1.0) * slotWidth;
                            return Positioned(
                              left: leftPx,
                              top: 0,
                              bottom: 0,
                              width: widthPx,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: tokens.dockActivePill,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            );
                          },
                        ),
                        Row(
                          children: List.generate(_items.length, (i) {
                            final item = _items[i];
                            final active = i == widget.selectedIndex;
                            return Expanded(
                              child: Semantics(
                                button: true,
                                selected: active,
                                label: item.label,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => widget.onSelected(i),
                                  child: Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        AnimatedScale(
                                          scale: active ? 1.08 : 1.0,
                                          duration: animDuration,
                                          curve: Curves.easeOutBack,
                                          child: Icon(
                                            active ? item.selectedIcon : item.icon,
                                            size: 20,
                                            color: active ? tokens.dockActiveInk : tokens.inkMuted,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        AnimatedDefaultTextStyle(
                                          duration: animDuration,
                                          style: TextStyle(
                                            fontFamily: 'SchibstedGrotesk',
                                            fontSize: 10.5,
                                            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                            color: active ? tokens.dockActiveInk : tokens.inkMuted,
                                            letterSpacing: -0.1,
                                          ),
                                          child: Text(item.label, maxLines: 1),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
