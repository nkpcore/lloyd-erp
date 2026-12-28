import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics/lloyd_haptics.dart';
import '../../core/providers.dart';
import '../../core/theme/lloyd_theme.dart';
import '../../core/widgets/shared_widgets.dart';

/// Warm, human-feeling 3-step onboarding flow before sign-in.
///
/// Design ethos:
/// - Soft warm Material 3 tones (Honey Bronze, Muted Teal, Cotton Rose on Linen/Warm Charcoal).
/// - Zero mechanical CAD ticks, zero spinning lines over text, zero blank mid-swipe gaps.
/// - All three story cards stay alive and smoothly parallax with gentle scale + depth settle
///   while a warm breathing tonal glow drifts behind them directly from `PageController`.
/// - Zero fake student identities, zero memes, zero mascot/orbit.
class NewUserOnboardingView extends ConsumerStatefulWidget {
  const NewUserOnboardingView({super.key});

  @override
  ConsumerState<NewUserOnboardingView> createState() => _NewUserOnboardingViewState();
}

class _NewUserOnboardingViewState extends ConsumerState<NewUserOnboardingView>
    with SingleTickerProviderStateMixin {
  final PageController _pageCtrl = PageController();
  late final AnimationController _entranceCtrl;
  late final CurvedAnimation _arrive;
  int _activeIndex = 0;
  bool _entranceStarted = false;

  @override
  void initState() {
    super.initState();
    _entranceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _arrive = CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Cubic(0.16, 1.0, 0.3, 1.0),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entranceStarted) return;
    _entranceStarted = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _entranceCtrl.value = 1.0;
    } else {
      _entranceCtrl.forward();
    }
  }

  @override
  void dispose() {
    _arrive.dispose();
    _entranceCtrl.dispose();
    _pageCtrl.dispose();
    super.dispose();
  }

  double _readPage() {
    if (_pageCtrl.hasClients && _pageCtrl.position.haveDimensions) {
      return (_pageCtrl.page ?? _activeIndex.toDouble()).clamp(0.0, 2.0);
    }
    return _activeIndex.toDouble();
  }

  Future<void> _finish({required bool enableNotifications}) async {
    LloydHaptics.confirm();
    await ref.read(appSessionProvider.notifier).completeIntroScreens(
          enableNotifications: enableNotifications,
        );
  }

  void _animateTo(int target) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _pageCtrl.jumpToPage(target);
      if (_activeIndex != target) setState(() => _activeIndex = target);
      return;
    }
    _pageCtrl.animateToPage(
      target,
      duration: const Duration(milliseconds: 460),
      curve: Curves.easeOutCubic,
    );
  }

  void _back() {
    if (_activeIndex <= 0) return;
    LloydHaptics.selection();
    _animateTo(_activeIndex - 1);
  }

  void _next() {
    LloydHaptics.tap();
    if (_activeIndex < 2) {
      _animateTo(_activeIndex + 1);
    } else {
      _finish(enableNotifications: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final goal = ref.watch(targetGoalProvider);
    final isSignedIn = ref.watch(
      appSessionProvider.select((s) => s.sessionStatus == AppSessionStatus.authenticated),
    );
    final colors = context.attendanceColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final isShort = MediaQuery.sizeOf(context).height < 700;

    // Warm, calm M3 Expressive tones (never cold black/grey or harsh traffic-light washes).
    final baseGround = isDark ? const Color(0xFF151412) : const Color(0xFFFBF6EE);
    final cardSurface = isDark ? const Color(0xFF1F1D19) : const Color(0xFFFFFFFF);
    final softWell = isDark ? const Color(0xFF282520) : const Color(0xFFF5EFE6);
    final subtleBorder = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFF3E3427).withValues(alpha: 0.08);
    final tealAccent = isDark ? const Color(0xFF8BC4B6) : const Color(0xFF3B6F63);
    final honeyAccent = isDark ? const Color(0xFFF2C16D) : const Color(0xFFF0B44C);
    final roseAccent = isDark ? const Color(0xFFE7A9A1) : const Color(0xFFE9AFA7);
    final coralDot = colors.critical;
    final ink = isDark ? const Color(0xFFF4EFE8) : const Color(0xFF211E19);
    final inkMuted = isDark ? const Color(0xFFAFA79B) : const Color(0xFF6B6358);
    final ctaBg = tealAccent;
    final ctaFg = isDark ? const Color(0xFF0E2520) : Colors.white;

    return Scaffold(
      backgroundColor: baseGround,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Soft living M3 ambient glow drifting smoothly behind the story cards as you swipe.
          IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _pageCtrl,
                builder: (_, _) => CustomPaint(
                  painter: _WarmAmbientAuraPainter(
                    t: _readPage(),
                    isDark: isDark,
                    honey: honeyAccent,
                    teal: tealAccent,
                    rose: roseAccent,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Calm, approachable header with Hero brand mark connecting splash -> login.
                Padding(
                  padding: EdgeInsets.fromLTRB(22, isShort ? 8 : 14, 14, 4),
                  child: Row(
                    children: [
                      const Hero(
                        tag: 'lloyd-brand-mark',
                        child: LloydBrandMark(size: 34),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Lloyd Attendance',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: ink,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.25,
                            ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => _finish(enableNotifications: false),
                        style: TextButton.styleFrom(foregroundColor: inkMuted),
                        child: const Text('Skip'),
                      ),
                    ],
                  ),
                ),
                // Main swipeable story cards — every card stays rich & visible mid-swipe!
                Expanded(
                  child: FadeTransition(
                    opacity: reduce ? const AlwaysStoppedAnimation(1.0) : _arrive,
                    child: AnimatedBuilder(
                      animation: _arrive,
                      builder: (_, child) {
                        final a = reduce ? 1.0 : _arrive.value;
                        return Transform.translate(
                          offset: Offset(0, (1.0 - a) * 16.0),
                          child: child,
                        );
                      },
                      child: RepaintBoundary(
                        child: PageView(
                      controller: _pageCtrl,
                      physics: const BouncingScrollPhysics(),
                      onPageChanged: (idx) {
                        LloydHaptics.selection();
                        if (_activeIndex != idx) setState(() => _activeIndex = idx);
                      },
                      children: [
                        _StoryPageFrame(
                          pageCtrl: _pageCtrl,
                          pageIndex: 0,
                          reduceMotion: reduce,
                          compact: isShort,
                          title: 'See where you stand, instantly.',
                          subtitle:
                              'One calm view for your attendance, safe skips, and history — kept private on your phone.',
                          ink: ink,
                          inkMuted: inkMuted,
                          card: _OverviewStoryCard(
                            goal: goal,
                            compact: isShort,
                            cardSurface: cardSurface,
                            softWell: softWell,
                            border: subtleBorder,
                            teal: tealAccent,
                            honey: honeyAccent,
                            ink: ink,
                            inkMuted: inkMuted,
                            isDark: isDark,
                          ),
                        ),
                        _StoryPageFrame(
                          pageCtrl: _pageCtrl,
                          pageIndex: 1,
                          reduceMotion: reduce,
                          compact: isShort,
                          title: 'Pick your own target.',
                          subtitle:
                              'Slide anywhere from 0% to 100%. Every warning and widget adapts to the pace you choose.',
                          ink: ink,
                          inkMuted: inkMuted,
                          card: _GoalStoryCard(
                            goal: goal,
                            compact: isShort,
                            cardSurface: cardSurface,
                            softWell: softWell,
                            border: subtleBorder,
                            teal: tealAccent,
                            honey: honeyAccent,
                            coral: coralDot,
                            ink: ink,
                            inkMuted: inkMuted,
                            isDark: isDark,
                            onChanged: (v) {
                              LloydHaptics.selection();
                              ref.read(targetGoalProvider.notifier).setGoal(v);
                            },
                          ),
                        ),
                        _StoryPageFrame(
                          pageCtrl: _pageCtrl,
                          pageIndex: 2,
                          reduceMotion: reduce,
                          compact: isShort,
                          title: 'Only get tapped when it matters.',
                          subtitle:
                              'Present marks stay quiet. Absent marks let you know right away so nothing catches you off guard.',
                          ink: ink,
                          inkMuted: inkMuted,
                          card: _AlertsStoryCard(
                            compact: isShort,
                            cardSurface: cardSurface,
                            softWell: softWell,
                            border: subtleBorder,
                            teal: tealAccent,
                            coral: coralDot,
                            ink: ink,
                            inkMuted: inkMuted,
                            isDark: isDark,
                          ),
                        ),
                      ],
                    ),
                        ),
                      ),
                    ),
                  ),
                // Soft morphing dot-pill indicator (human, intuitive, zero mechanical clutter).
                Padding(
                  padding: EdgeInsets.only(bottom: isShort ? 10 : 16, top: 4),
                  child: Center(
                    child: Semantics(
                      label: 'Step ${_activeIndex + 1} of 3',
                      child: AnimatedBuilder(
                        animation: _pageCtrl,
                        builder: (_, _) => _SoftPillDots(
                          t: _readPage(),
                          activeColor: tealAccent,
                          inactiveColor: ink.withValues(alpha: isDark ? 0.20 : 0.14),
                        ),
                      ),
                    ),
                  ),
                ),
                // Warm rounded action buttons with Back freedom & smooth label settle.
                Padding(
                  padding: EdgeInsets.fromLTRB(24, 0, 24, isShort ? 12 : 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          AnimatedContainer(
                            duration: reduce ? Duration.zero : const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            clipBehavior: Clip.hardEdge,
                            decoration: const BoxDecoration(),
                            width: _activeIndex > 0 ? 54 : 0,
                            margin: EdgeInsets.only(right: _activeIndex > 0 ? 10 : 0),
                            child: _activeIndex > 0
                                ? _GentlePressScale(
                                    pressedScale: 0.93,
                                    child: IconButton(
                                      tooltip: 'Back',
                                      onPressed: _back,
                                      style: IconButton.styleFrom(
                                        backgroundColor: softWell,
                                        foregroundColor: ink,
                                        minimumSize: const Size(54, 54),
                                        shape: const CircleBorder(),
                                      ),
                                      icon: const Icon(Icons.arrow_back_rounded, size: 20),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                          Expanded(
                            child: _GentlePressScale(
                              pressedScale: 0.975,
                              child: FilledButton(
                                onPressed: _next,
                                style: FilledButton.styleFrom(
                                  backgroundColor: ctaBg,
                                  foregroundColor: ctaFg,
                                  minimumSize: const Size.fromHeight(54),
                                  shape: const StadiumBorder(),
                                  textStyle: const TextStyle(
                                    fontFamily: 'SchibstedGrotesk',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                child: AnimatedBuilder(
                                  animation: _pageCtrl,
                                  builder: (_, _) {
                                    final t = _readPage();
                                    final labels = [
                                      'Continue',
                                      'Save $goal% target',
                                      isSignedIn
                                          ? 'Allow alerts & continue'
                                          : 'Allow alerts & sign in',
                                    ];
                                    final activeIdx = t.round().clamp(0, 2);
                                    final dist = (t - activeIdx).abs().clamp(0.0, 0.5);
                                    final op = Curves.easeOutCubic.transform(1.0 - (dist / 0.5) * 0.40);
                                    return Opacity(
                                      opacity: op,
                                      child: Text(
                                        labels[activeIdx],
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Builder(builder: (_) {
                        final skipAlerts = SizedBox(
                          height: _activeIndex == 2 ? (isShort ? 42 : 48) : 6,
                          child: _activeIndex == 2
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Center(
                                    child: TextButton(
                                      onPressed: () => _finish(enableNotifications: false),
                                      style: TextButton.styleFrom(foregroundColor: inkMuted),
                                      child: Text(
                                        isSignedIn
                                            ? 'Not now, open app'
                                            : 'Not now, go to sign in',
                                      ),
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        );
                        if (reduce) return skipAlerts;
                        return AnimatedSize(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          child: skipAlerts,
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Soft breathing Material 3 radial aura drifting smoothly across Honey → Teal → Cotton Rose.
class _WarmAmbientAuraPainter extends CustomPainter {
  const _WarmAmbientAuraPainter({
    required this.t,
    required this.isDark,
    required this.honey,
    required this.teal,
    required this.rose,
  });

  final double t;
  final bool isDark;
  final Color honey;
  final Color teal;
  final Color rose;

  @override
  void paint(Canvas canvas, Size size) {
    final p = (t / 2.0).clamp(0.0, 1.0);
    final c1 = Color.lerp(
      Color.lerp(honey, teal, (t).clamp(0.0, 1.0))!,
      rose,
      (t - 1.0).clamp(0.0, 1.0),
    )!;
    final c2 = Color.lerp(
      Color.lerp(teal, rose, (t).clamp(0.0, 1.0))!,
      honey,
      (t - 1.0).clamp(0.0, 1.0),
    )!;

    final a1 = Offset(size.width * (0.20 + p * 0.58), size.height * (0.24 + math.sin(p * math.pi) * 0.06));
    final a2 = Offset(size.width * (0.82 - p * 0.55), size.height * (0.56 - math.sin(p * math.pi) * 0.08));
    final r1 = size.width * 0.78;
    final r2 = size.width * 0.68;

    canvas.drawCircle(
      a1,
      r1,
      Paint()
        ..shader = RadialGradient(
          colors: [
            c1.withValues(alpha: isDark ? 0.20 : 0.28),
            c1.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: a1, radius: r1)),
    );
    canvas.drawCircle(
      a2,
      r2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            c2.withValues(alpha: isDark ? 0.14 : 0.22),
            c2.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: a2, radius: r2)),
    );
  }

  @override
  bool shouldRepaint(covariant _WarmAmbientAuraPainter old) =>
      old.t != t ||
      old.isDark != isDark ||
      old.honey != honey ||
      old.teal != teal ||
      old.rose != rose;
}

/// Smooth soft dot-to-pill pagination indicator driven directly by `PageController`.
class _SoftPillDots extends StatelessWidget {
  const _SoftPillDots({
    required this.t,
    required this.activeColor,
    required this.inactiveColor,
  });

  final double t;
  final Color activeColor;
  final Color inactiveColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) {
        final prox = (1.0 - (t - i).abs()).clamp(0.0, 1.0);
        final w = 7.0 + prox * 19.0;
        final color = Color.lerp(inactiveColor, activeColor, prox)!;
        return Container(
          width: w,
          height: 7.0,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(999),
          ),
        );
      }),
    );
  }
}

/// Wraps each story card + title with natural depth scale, subtle tilt, and gentle parallax.
/// Because all 3 cards remain rendered side-by-side inside `PageView`, there is NEVER an empty frame!
class _StoryPageFrame extends StatelessWidget {
  const _StoryPageFrame({
    required this.pageCtrl,
    required this.pageIndex,
    required this.reduceMotion,
    required this.compact,
    required this.title,
    required this.subtitle,
    required this.ink,
    required this.inkMuted,
    required this.card,
  });

  final PageController pageCtrl;
  final int pageIndex;
  final bool reduceMotion;
  final bool compact;
  final String title;
  final String subtitle;
  final Color ink;
  final Color inkMuted;
  final Widget card;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pageCtrl,
      builder: (_, child) {
        final p = pageCtrl.hasClients && pageCtrl.position.haveDimensions
            ? (pageCtrl.page ?? pageIndex.toDouble())
            : pageIndex.toDouble();
        final delta = (p - pageIndex).clamp(-1.0, 1.0);
        final absD = delta.abs();
        final cardScale = reduceMotion ? 1.0 : (1.0 - absD * 0.085);
        final cardOpacity = (1.0 - absD * 0.42).clamp(0.45, 1.0);
        final textShift = reduceMotion ? 0.0 : -delta * 26.0;
        final textOpacity = (1.0 - absD * 0.85).clamp(0.0, 1.0);
        final tilt = reduceMotion ? 0.0 : (delta * 0.024);

        return Padding(
          padding: EdgeInsets.symmetric(horizontal: 22, vertical: compact ? 4 : 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Center(
                  child: Opacity(
                    opacity: cardOpacity,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..rotateZ(tilt)
                        ..scaleByDouble(cardScale, cardScale, 1.0, 1.0),
                      child: RepaintBoundary(child: child),
                    ),
                  ),
                ),
              ),
              SizedBox(height: compact ? 14 : 24),
              Opacity(
                opacity: textOpacity,
                child: Transform.translate(
                  offset: Offset(textShift, 0),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                color: ink,
                                fontSize: compact ? 22 : 27,
                                height: 1.12,
                                letterSpacing: -0.6,
                              ),
                        ),
                        SizedBox(height: compact ? 6 : 9),
                        Text(
                          subtitle,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: inkMuted,
                                fontSize: compact ? 13.5 : 14.5,
                                height: 1.44,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
      child: card,
    );
  }
}

/// Step 1 card: Warm, approachable live overview preview (illustrative numbers, zero fake names).
class _OverviewStoryCard extends StatelessWidget {
  const _OverviewStoryCard({
    required this.goal,
    required this.compact,
    required this.cardSurface,
    required this.softWell,
    required this.border,
    required this.teal,
    required this.honey,
    required this.ink,
    required this.inkMuted,
    required this.isDark,
  });

  final int goal;
  final bool compact;
  final Color cardSurface;
  final Color softWell;
  final Color border;
  final Color teal;
  final Color honey;
  final Color ink;
  final Color inkMuted;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final onTrack = 84 >= goal;
    final ringColor = onTrack ? teal : honey;
    final statusBg = ringColor.withValues(alpha: isDark ? 0.22 : 0.16);
    final statusFg = onTrack ? teal : (isDark ? honey : const Color(0xFF7B5100));

    return Container(
      width: double.infinity,
      constraints: BoxConstraints(maxHeight: compact ? 300 : 372),
      padding: EdgeInsets.all(compact ? 18 : 24),
      decoration: BoxDecoration(
        color: cardSurface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : const Color(0xFF3E3427)).withValues(alpha: isDark ? 0.36 : 0.08),
            blurRadius: isDark ? 28 : 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'At a glance',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(color: inkMuted),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  onTrack ? 'Right on track' : 'Below $goal%',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: statusFg,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Row(
            children: [
              SizedBox(
                width: compact ? 84 : 108,
                height: compact ? 84 : 108,
                child: CustomPaint(
                  painter: _SoftArcRingPainter(
                    value: 0.84,
                    goal: goal / 100.0,
                    activeColor: ringColor,
                    trackColor: softWell,
                    pinColor: ink.withValues(alpha: 0.55),
                  ),
                  child: Center(
                    child: Text(
                      '84%',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            color: ink,
                            fontSize: compact ? 22 : 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                          ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: compact ? 16 : 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      onTrack ? 'Breathing room' : 'Catch up soon',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: ink,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      onTrack
                          ? 'You can skip a few classes and stay above $goal%.'
                          : 'A few more classes puts you comfortably back on pace.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: inkMuted,
                            height: 1.4,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Spacer(),
          Container(
            padding: EdgeInsets.all(compact ? 11 : 14),
            decoration: BoxDecoration(
              color: softWell,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                _SoftSampleBar(color: teal, fraction: 0.90, pillLabel: 'Comfortable', inkMuted: inkMuted),
                SizedBox(height: compact ? 8 : 11),
                _SoftSampleBar(color: honey, fraction: 0.72, pillLabel: 'Keep an eye on', inkMuted: inkMuted),
                SizedBox(height: compact ? 8 : 11),
                _SoftSampleBar(
                  color: teal.withValues(alpha: 0.72),
                  fraction: 0.85,
                  pillLabel: 'Steady',
                  inkMuted: inkMuted,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SoftSampleBar extends StatelessWidget {
  const _SoftSampleBar({
    required this.color,
    required this.fraction,
    required this.pillLabel,
    required this.inkMuted,
  });

  final Color color;
  final double fraction;
  final String pillLabel;
  final Color inkMuted;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 8,
              child: Stack(
                children: [
                  ColoredBox(color: color.withValues(alpha: 0.16), child: const SizedBox.expand()),
                  FractionallySizedBox(
                    widthFactor: fraction,
                    heightFactor: 1.0,
                    alignment: Alignment.centerLeft,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 96,
          child: Text(
            pillLabel,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: inkMuted),
          ),
        ),
      ],
    );
  }
}

class _SoftArcRingPainter extends CustomPainter {
  const _SoftArcRingPainter({
    required this.value,
    required this.goal,
    required this.activeColor,
    required this.trackColor,
    required this.pinColor,
  });

  final double value;
  final double goal;
  final Color activeColor;
  final Color trackColor;
  final Color pinColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final stroke = size.width * 0.10;
    final radius = (size.width - stroke) / 2 - 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * value.clamp(0.0, 1.0),
      false,
      Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
    final gAngle = -math.pi / 2 + math.pi * 2 * goal.clamp(0.0, 1.0);
    canvas.drawCircle(
      Offset(center.dx + math.cos(gAngle) * radius, center.dy + math.sin(gAngle) * radius),
      stroke * 0.34,
      Paint()..color = pinColor,
    );
  }

  @override
  bool shouldRepaint(covariant _SoftArcRingPainter old) =>
      old.value != value || old.goal != goal || old.activeColor != activeColor;
}

/// Step 2 card: Friendly, tactile 0–100% target picker with warm live progress arc & human feedback.
class _GoalStoryCard extends StatelessWidget {
  const _GoalStoryCard({
    required this.goal,
    required this.compact,
    required this.cardSurface,
    required this.softWell,
    required this.border,
    required this.teal,
    required this.honey,
    required this.coral,
    required this.ink,
    required this.inkMuted,
    required this.isDark,
    required this.onChanged,
  });

  final int goal;
  final bool compact;
  final Color cardSurface;
  final Color softWell;
  final Color border;
  final Color teal;
  final Color honey;
  final Color coral;
  final Color ink;
  final Color inkMuted;
  final bool isDark;
  final ValueChanged<int> onChanged;

  Color get _tone {
    if (goal <= 55) return teal;
    if (goal <= 80) return teal;
    if (goal <= 90) return honey;
    return coral;
  }

  String get _friendlyNote {
    if (goal == 0) return 'Just tracking classes, no pressure.';
    if (goal < 65) return 'Relaxed pace with lots of room.';
    if (goal <= 75) return 'The sweet spot most students pick.';
    if (goal <= 85) return 'Steady cushion for exams & trips.';
    if (goal < 100) return 'Strict target — every class counts.';
    return 'Aiming for a spotless streak.';
  }

  @override
  Widget build(BuildContext context) {
    final tone = _tone;
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(maxHeight: compact ? 300 : 372),
      padding: EdgeInsets.all(compact ? 18 : 24),
      decoration: BoxDecoration(
        color: cardSurface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : const Color(0xFF3E3427)).withValues(alpha: isDark ? 0.36 : 0.08),
            blurRadius: isDark ? 28 : 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          const Spacer(),
          Text(
            '$goal%',
            style: Theme.of(context).textTheme.displayLarge?.copyWith(
                  color: ink,
                  fontSize: compact ? 52 : 68,
                  letterSpacing: -2.2,
                  fontFeatures: const [],
                ),
          ),
          const SizedBox(height: 6),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: Text(
              _friendlyNote,
              key: ValueKey(_friendlyNote),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: inkMuted),
            ),
          ),
          SizedBox(height: compact ? 14 : 22),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 10,
              width: double.infinity,
              child: Stack(
                children: [
                  ColoredBox(color: softWell, child: const SizedBox.expand()),
                  AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 140),
                    alignment: Alignment.centerLeft,
                    widthFactor: (goal / 100.0).clamp(0.0, 1.0),
                    heightFactor: 1.0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: tone,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          Row(
            children: [
              _SoftStepButton(
                icon: Icons.remove_rounded,
                label: 'Decrease goal',
                bg: softWell,
                fg: ink,
                onTap: goal > 0 ? () => onChanged(goal - 1) : null,
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: tone,
                    inactiveTrackColor: softWell,
                    thumbColor: tone,
                    overlayColor: tone.withValues(alpha: 0.16),
                    trackHeight: 5,
                  ),
                  child: Slider(
                    value: goal.toDouble(),
                    min: 0,
                    max: 100,
                    divisions: 100,
                    onChanged: (v) => onChanged(v.round()),
                  ),
                ),
              ),
              _SoftStepButton(
                icon: Icons.add_rounded,
                label: 'Increase goal',
                bg: softWell,
                fg: ink,
                onTap: goal < 100 ? () => onChanged(goal + 1) : null,
              ),
            ],
          ),
          SizedBox(height: compact ? 8 : 12),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            alignment: WrapAlignment.center,
            children: [50, 65, 75, 80, 85, 90].map((p) {
              final selected = goal == p;
              return _GentlePressScale(
                pressedScale: 0.94,
                child: ChoiceChip(
                  label: Text('$p%'),
                  selected: selected,
                  showCheckmark: false,
                  selectedColor: tone.withValues(alpha: isDark ? 0.30 : 0.20),
                  backgroundColor: softWell,
                  side: BorderSide(
                    color: selected ? tone : Colors.transparent,
                    width: 1.4,
                  ),
                  labelStyle: TextStyle(
                    fontFamily: 'SchibstedGrotesk',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: selected ? (isDark ? tone : ink) : inkMuted,
                  ),
                  shape: const StadiumBorder(),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onSelected: (_) => onChanged(p),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _SoftStepButton extends StatelessWidget {
  const _SoftStepButton({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return _GentlePressScale(
      pressedScale: 0.90,
      child: IconButton(
        tooltip: label,
        onPressed: onTap,
        style: IconButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledForegroundColor: fg.withValues(alpha: 0.3),
          minimumSize: const Size(42, 42),
          shape: const CircleBorder(),
        ),
        icon: Icon(icon, size: 19),
      ),
    );
  }
}

/// Step 3 card: Friendly real-world notification previews instead of technical flowcharts.
class _AlertsStoryCard extends StatelessWidget {
  const _AlertsStoryCard({
    required this.compact,
    required this.cardSurface,
    required this.softWell,
    required this.border,
    required this.teal,
    required this.coral,
    required this.ink,
    required this.inkMuted,
    required this.isDark,
  });

  final bool compact;
  final Color cardSurface;
  final Color softWell;
  final Color border;
  final Color teal;
  final Color coral;
  final Color ink;
  final Color inkMuted;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(maxHeight: compact ? 300 : 372),
      padding: EdgeInsets.all(compact ? 18 : 22),
      decoration: BoxDecoration(
        color: cardSurface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : const Color(0xFF3E3427)).withValues(alpha: isDark ? 0.36 : 0.08),
            blurRadius: isDark ? 28 : 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          _NotificationPreviewBubble(
            icon: Icons.check_circle_rounded,
            accent: teal,
            title: 'Marked present',
            tag: 'Silent',
            body: 'Saved quietly in your shade — no buzz during class.',
            bg: softWell,
            ink: ink,
            inkMuted: inkMuted,
            compact: compact,
          ),
          SizedBox(height: compact ? 10 : 14),
          _NotificationPreviewBubble(
            icon: Icons.notifications_rounded,
            accent: coral,
            title: 'Marked absent',
            tag: 'Heads up',
            body: 'Gentle ping right away so you can double-check it.',
            bg: softWell,
            ink: ink,
            inkMuted: inkMuted,
            compact: compact,
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.shield_outlined, size: 15, color: inkMuted),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'Past classes never send alerts. Change anytime.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: inkMuted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NotificationPreviewBubble extends StatelessWidget {
  const _NotificationPreviewBubble({
    required this.icon,
    required this.accent,
    required this.title,
    required this.tag,
    required this.body,
    required this.bg,
    required this.ink,
    required this.inkMuted,
    required this.compact,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String tag;
  final String body;
  final Color bg;
  final Color ink;
  final Color inkMuted;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compact ? 13 : 16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 19, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: ink,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const Spacer(),
                    Text(
                      tag,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: inkMuted,
                        height: 1.38,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Non-intercepting press scale using `Listener` so native ripples and semantics stay intact.
class _GentlePressScale extends StatefulWidget {
  const _GentlePressScale({required this.child, this.pressedScale = 0.97});

  final Widget child;
  final double pressedScale;

  @override
  State<_GentlePressScale> createState() => _GentlePressScaleState();
}

class _GentlePressScaleState extends State<_GentlePressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: (_pressed && !reduce) ? widget.pressedScale : 1.0,
        duration: reduce ? Duration.zero : const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
