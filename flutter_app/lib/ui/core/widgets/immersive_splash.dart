import 'package:material_ui/material_ui.dart';

import '../motion/lloyd_motion.dart';
import '../theme/lloyd_theme.dart';
import 'shared_widgets.dart';

/// Editorial branded splash screen replacing bare spinners on `/splash`.
/// Features a morphing superellipse/scallop architectural contour frame
/// and the shared `lloyd-brand-mark` Hero linking cleanly to onboarding & login.
class ImmersiveSplashView extends StatefulWidget {
  const ImmersiveSplashView({super.key});

  @override
  State<ImmersiveSplashView> createState() => _ImmersiveSplashViewState();
}

class _ImmersiveSplashViewState extends State<ImmersiveSplashView>
    with TickerProviderStateMixin {
  late final AnimationController _barCtrl;
  late final AnimationController _morphCtrl;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _barCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _morphCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_reduceMotion) {
      _barCtrl.stop();
      _morphCtrl.stop();
      _barCtrl.value = 0.45;
      _morphCtrl.value = 0.35;
    } else {
      if (!_barCtrl.isAnimating) _barCtrl.repeat();
      if (!_morphCtrl.isAnimating) _morphCtrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _barCtrl.dispose();
    _morphCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = context.surfaceTokens;

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Morphing architectural contours frame ONLY the brand mark —
                // headline and subtitle always sit on unobstructed paper/obsidian.
                SizedBox(
                  width: 196,
                  height: 196,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      IgnorePointer(
                        child: RepaintBoundary(
                          child: AnimatedBuilder(
                            animation: _morphCtrl,
                            builder: (_, _) {
                              final eased = Curves.easeInOutSine.transform(_morphCtrl.value);
                              return Stack(
                                alignment: Alignment.center,
                                children: [
                                  Transform.rotate(
                                    angle: eased * 0.24,
                                    child: ExpressiveShapeMorph(
                                      morph: eased * 0.45,
                                      size: 184,
                                      lobes: 8,
                                      fillColor: Colors.transparent,
                                      strokeColor: tokens.hairline,
                                      strokeWidth: 1.0,
                                    ),
                                  ),
                                  Transform.rotate(
                                    angle: -eased * 0.16,
                                    child: ExpressiveShapeMorph(
                                      morph: (1.0 - eased) * 0.35,
                                      size: 132,
                                      lobes: 6,
                                      fillColor: tokens.plate.withValues(alpha: 0.55),
                                      strokeColor: tokens.hairlineStrong.withValues(alpha: 0.55),
                                      strokeWidth: 1.0,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      const Hero(
                        tag: 'lloyd-brand-mark',
                        child: LloydBrandMark(size: 68),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Lloyd Attendance',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: tokens.ink,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.75,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Encrypted student workspace',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tokens.inkMuted,
                      ),
                ),
                const SizedBox(height: 26),
                SizedBox(
                  width: 140,
                  height: 2.5,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: _barCtrl,
                        builder: (_, _) => CustomPaint(
                          painter: _ShimmerRulePainter(
                            t: _barCtrl.value,
                            track: tokens.railTrack,
                            fill: tokens.ink,
                            accent: scheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShimmerRulePainter extends CustomPainter {
  const _ShimmerRulePainter({
    required this.t,
    required this.track,
    required this.fill,
    required this.accent,
  });

  final double t;
  final Color track;
  final Color fill;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = track);
    final segW = size.width * 0.44;
    final startX = -segW + (size.width + segW * 2) * t;
    final segRect = Rect.fromLTWH(startX, 0, segW, size.height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(segRect, const Radius.circular(999)),
      Paint()
        ..shader = LinearGradient(
          colors: [fill.withValues(alpha: 0.14), fill, accent],
        ).createShader(segRect),
    );
  }

  @override
  bool shouldRepaint(covariant _ShimmerRulePainter old) =>
      old.t != t || old.track != track || old.fill != fill || old.accent != accent;
}
