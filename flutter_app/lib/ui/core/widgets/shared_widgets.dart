import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/attendance_models.dart';
import '../motion/lloyd_motion.dart';
import '../theme/lloyd_theme.dart';

/// Shared portrait avatar supporting live ERP photos (with Bearer auth header),
/// aspect-ratio-preserving decoding (never squishes portraits!), top-center face framing,
/// optional `/api/assets/` fallback for relative ERP paths, and crisp tonal initials fallback.
class StudentAvatar extends StatefulWidget {
  const StudentAvatar({
    super.key,
    required this.name,
    required this.photoUrl,
    this.authToken,
    this.size = 44,
    this.borderRadius,
  });

  final String name;
  final String photoUrl;
  final String? authToken;
  final double size;
  final double? borderRadius;

  static bool shouldAttachBearerHeader(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    if (uri.host.toLowerCase() != 'erp.lloydcollege.in') return false;
    // Presigned/signed links reject unexpected Authorization headers.
    final q = uri.queryParameters.keys.map((k) => k.toLowerCase()).toSet();
    if (q.contains('signature') ||
        q.contains('x-amz-signature') ||
        q.contains('sig') ||
        q.contains('token') ||
        q.contains('exp') ||
        q.contains('expires')) {
      return false;
    }
    return true;
  }

  static List<String> buildCandidateUrls(String raw) {
    final url = raw.trim();
    if (url.isEmpty || !url.startsWith('https://')) return const [];
    final out = <String>[url];
    const origin = 'https://erp.lloydcollege.in';
    if (url.startsWith('$origin/assets/')) {
      out.add('$origin/api${url.substring(origin.length)}');
    } else if (url.startsWith('$origin/api/assets/')) {
      out.add('$origin${url.substring('$origin/api'.length)}');
    } else if (url.startsWith('$origin/') && !url.startsWith('$origin/api/')) {
      final path = url.substring(origin.length);
      out.add('$origin/api/assets$path');
    }
    return out;
  }

  @override
  State<StudentAvatar> createState() => _StudentAvatarState();
}

class _StudentAvatarState extends State<StudentAvatar> {
  int _candidateIndex = 0;

  @override
  void didUpdateWidget(covariant StudentAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoUrl != widget.photoUrl) {
      _candidateIndex = 0;
    }
  }

  String get _initials {
    final cleaned = widget.name.trim();
    if (cleaned.isEmpty) return '';
    final parts = cleaned.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    return parts.first.substring(0, math.min(2, parts.first.length)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final size = widget.size;
    final radius = widget.borderRadius ?? size * 0.30;
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tokens.plateSubtle,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: tokens.hairline, width: 1),
      ),
      alignment: Alignment.center,
      child: _initials.isNotEmpty
          ? Text(
              _initials,
              style: TextStyle(
                fontFamily: 'SchibstedGrotesk',
                fontSize: size * 0.34,
                fontWeight: FontWeight.w800,
                color: tokens.ink,
                letterSpacing: -0.4,
              ),
            )
          : Icon(Icons.person_outline_rounded, size: size * 0.48, color: tokens.inkMuted),
    );

    final candidates = StudentAvatar.buildCandidateUrls(widget.photoUrl);
    if (candidates.isEmpty || _candidateIndex >= candidates.length) return fallback;

    final activeUrl = candidates[_candidateIndex];
    final headers = <String, String>{
      if (widget.authToken != null &&
          widget.authToken!.isNotEmpty &&
          StudentAvatar.shouldAttachBearerHeader(activeUrl))
        'Authorization': 'Bearer ${widget.authToken}',
    };
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final targetWidthPx = (size * dpr * 1.25).round().clamp(96, 512);

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: CachedNetworkImage(
          key: ValueKey(activeUrl),
          imageUrl: activeUrl,
          httpHeaders: headers,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          memCacheWidth: targetWidthPx,
          fadeInDuration: const Duration(milliseconds: 160),
          fadeOutDuration: const Duration(milliseconds: 100),
          placeholder: (_, _) => fallback,
          errorWidget: (_, _, _) {
            if (_candidateIndex + 1 < candidates.length) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() => _candidateIndex += 1);
              });
            }
            return fallback;
          },
        ),
      ),
    );
  }
}

/// Editorial status chip.
/// When [quiet] is true, renders monochrome ink pill with only a crisp 6dp signal dot
/// (eliminating loud red/green pill clutter on primary screens).
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.health,
    this.quiet = false,
  });

  final String label;
  final AttendanceHealth health;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final colors = context.attendanceColors;
    final tokens = context.surfaceTokens;
    final (dot, fg, bg) = switch (health) {
      AttendanceHealth.healthy => (colors.healthy, colors.onHealthyContainer, colors.healthyContainer),
      AttendanceHealth.borderline => (colors.borderline, colors.onBorderlineContainer, colors.borderlineContainer),
      AttendanceHealth.critical => (colors.critical, colors.onCriticalContainer, colors.criticalContainer),
      AttendanceHealth.unrecorded => (colors.unrecorded, colors.unrecorded, colors.unrecordedContainer),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
      decoration: BoxDecoration(
        color: quiet ? tokens.recessed : bg,
        borderRadius: BorderRadius.circular(999),
        border: quiet ? Border.all(color: tokens.hairline, width: 1) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: quiet ? tokens.ink : fg,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

/// Precision arc instrument backed by [ThresholdArcDial].
class AttendanceRingGauge extends StatelessWidget {
  const AttendanceRingGauge({
    super.key,
    required this.percentage,
    required this.health,
    this.size = 112,
    this.strokeWidth = 7.5,
    this.showLabel = true,
    this.goalPercentage,
    this.monochrome = false,
    this.showTicks = true,
  });

  final AttendancePercentage percentage;
  final AttendanceHealth health;
  final double size;
  final double strokeWidth;
  final bool showLabel;
  final int? goalPercentage;
  final bool monochrome;
  final bool showTicks;

  @override
  Widget build(BuildContext context) {
    final colors = context.attendanceColors;
    final tokens = context.surfaceTokens;
    final activeColor = monochrome
        ? tokens.railFillNeutral
        : switch (health) {
            AttendanceHealth.healthy => colors.healthy,
            AttendanceHealth.borderline => colors.borderline,
            AttendanceHealth.critical => colors.critical,
            AttendanceHealth.unrecorded => colors.unrecorded,
          };

    return Semantics(
      label: percentage is NoAttendanceData
          ? 'No attendance recorded yet'
          : 'Overall attendance ${percentage.displayValue}',
      child: ThresholdArcDial(
        percentage: percentage.numericValue,
        goalPercentage: goalPercentage,
        activeColor: activeColor,
        size: size,
        strokeWidth: strokeWidth,
        showTicks: showTicks,
        centerLabel: showLabel
            ? Text(
                percentage.displayValue,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: tokens.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
              )
            : null,
      ),
    );
  }
}

/// Signature move: **The Threshold Rail** — a razor-crisp horizontal attendance track
/// notched with subtle quarter graduations and a crisp vertical goal pin at the exact 0%–100% target.
class ThresholdRail extends StatelessWidget {
  const ThresholdRail({
    super.key,
    required this.percentage,
    required this.goalPercentage,
    required this.color,
    this.height = 5.5,
    this.showPinLabel = false,
    this.showTicks = false,
  });

  final double? percentage;
  final int goalPercentage;
  final Color color;
  final double height;
  final bool showPinLabel;
  final bool showTicks;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final goalFrac = (goalPercentage.clamp(0, 100)) / 100.0;
    final fillFrac = ((percentage ?? 0.0).clamp(0.0, 100.0)) / 100.0;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: reduceMotion ? fillFrac : 0, end: fillFrac),
          duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 540),
          curve: Curves.easeOutCubic,
          builder: (_, val, _) => CustomPaint(
            size: Size(double.infinity, height + 8),
            painter: _ThresholdRailPainter(
              fill: val,
              hasData: percentage != null,
              goal: goalFrac,
              fillColor: color,
              trackColor: tokens.railTrack,
              pinColor: tokens.ink,
              tickColor: tokens.hairlineStrong,
              barHeight: height,
              showTicks: showTicks,
            ),
          ),
        ),
        if (showPinLabel) ...[
          const SizedBox(height: 2),
          LayoutBuilder(
            builder: (context, constraints) {
              final maxW = constraints.maxWidth;
              final alignX = (goalFrac * 2 - 1).clamp(-1.0, 1.0);
              return SizedBox(
                width: maxW,
                child: Align(
                  alignment: Alignment(alignX, 0),
                  child: Text(
                    'Goal $goalPercentage%',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: tokens.inkMuted,
                          fontSize: 10.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}

class _ThresholdRailPainter extends CustomPainter {
  const _ThresholdRailPainter({
    required this.fill,
    required this.hasData,
    required this.goal,
    required this.fillColor,
    required this.trackColor,
    required this.pinColor,
    required this.tickColor,
    required this.barHeight,
    required this.showTicks,
  });

  final double fill;
  final bool hasData;
  final double goal;
  final Color fillColor;
  final Color trackColor;
  final Color pinColor;
  final Color tickColor;
  final double barHeight;
  final bool showTicks;

  @override
  void paint(Canvas canvas, Size size) {
    final top = (size.height - barHeight) / 2;
    final bottom = top + barHeight;
    final r = Radius.circular(barHeight / 2);

    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(0, top, size.width, bottom), r),
      Paint()..color = trackColor,
    );

    if (showTicks) {
      final tickPaint = Paint()
        ..color = tickColor.withValues(alpha: 0.45)
        ..strokeWidth = 0.8;
      for (final f in const [0.25, 0.5, 0.75]) {
        final tx = size.width * f;
        canvas.drawLine(Offset(tx, top + 0.5), Offset(tx, bottom - 0.5), tickPaint);
      }
    }

    if (hasData && fill > 0) {
      final w = math.max(size.width * fill, barHeight);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(0, top, math.min(w, size.width), bottom), r),
        Paint()..color = fillColor,
      );
    }

    // Crisp vertical goal pin slicing the track.
    final gx = (size.width * goal).clamp(1.2, size.width - 1.2);
    canvas.drawLine(
      Offset(gx, 0),
      Offset(gx, size.height),
      Paint()
        ..color = pinColor
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ThresholdRailPainter old) =>
      old.fill != fill ||
      old.goal != goal ||
      old.hasData != hasData ||
      old.fillColor != fillColor ||
      old.trackColor != trackColor ||
      old.pinColor != pinColor ||
      old.showTicks != showTicks;
}

/// Editorial hairline-divided ledger list sitting directly on the page ground (zero card soup).
class TonalGroupCard extends StatelessWidget {
  const TonalGroupCard({
    super.key,
    required this.children,
    this.padding = EdgeInsets.zero,
    this.color,
    this.showOuterRules = true,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final bool showOuterRules;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final items = <Widget>[];
    if (showOuterRules && children.isNotEmpty) {
      items.add(Divider(color: tokens.hairline, height: 1, thickness: 0.9));
    }
    for (var i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i < children.length - 1) {
        items.add(Divider(color: tokens.hairline, height: 1, thickness: 0.8));
      }
    }
    if (showOuterRules && children.isNotEmpty) {
      items.add(Divider(color: tokens.hairline, height: 1, thickness: 0.9));
    }
    if (color != null) {
      return Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
          border: Border.all(color: tokens.hairline, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: items,
        ),
      );
    }
    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: items,
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel({
    super.key,
    required this.title,
    this.trailing,
  });

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: tokens.ink,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.1,
                ),
          ),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

class OfflineNoticeBanner extends StatelessWidget {
  const OfflineNoticeBanner({
    super.key,
    required this.message,
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.attendanceColors;
    final tokens = context.surfaceTokens;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colors.borderlineContainer,
        borderRadius: BorderRadius.circular(LloydBrand.radiusMedium),
        border: Border.all(color: tokens.hairline),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 17, color: colors.onBorderlineContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onBorderlineContainer,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: Text('Retry', style: TextStyle(color: colors.onBorderlineContainer)),
            ),
        ],
      ),
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(LloydBrand.space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: tokens.plateSubtle,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: tokens.hairline),
              ),
              child: Icon(icon, size: 24, color: tokens.inkMuted),
            ),
            const SizedBox(height: LloydBrand.space4),
            Text(title, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: LloydBrand.space2),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: LloydBrand.space4),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

class QuickActionItem {
  const QuickActionItem({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;
}

Future<void> showQuickActionsSheet({
  required BuildContext context,
  required List<QuickActionItem> actions,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final tokens = sheetCtx.surfaceTokens;
      final textScale = MediaQuery.textScalerOf(sheetCtx).scale(1.0).clamp(1.0, 1.4);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Quick actions', style: Theme.of(sheetCtx).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                'Academic tools, fee receipts, and exports.',
                style: Theme.of(sheetCtx).textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
              ),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      mainAxisExtent: 64 * textScale,
                    ),
                    itemCount: actions.length,
                    itemBuilder: (context, index) {
                      final item = actions[index];
                      return Material(
                        color: tokens.plateSubtle,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            Navigator.of(sheetCtx).pop();
                            item.onTap();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: tokens.hairline),
                            ),
                            child: Row(
                              children: [
                                Icon(item.icon, size: 18, color: tokens.ink),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(sheetCtx).textTheme.labelLarge,
                                      ),
                                      Text(
                                        item.subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(sheetCtx)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(color: tokens.inkMuted, fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Crisp architectural brand mark (open ink arc + palette accent dot on a hairline squircle).
class LloydBrandMark extends StatelessWidget {
  const LloydBrandMark({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = context.surfaceTokens;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BrandMarkPainter(
          primary: tokens.ink,
          secondary: scheme.primary,
          accent: scheme.secondary,
          bg: tokens.plate,
          border: tokens.hairlineStrong,
        ),
      ),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  _BrandMarkPainter({
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.bg,
    required this.border,
  });

  final Color primary;
  final Color secondary;
  final Color accent;
  final Color bg;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.width * 0.30),
    );
    canvas.drawRRect(rrect, Paint()..color = bg);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = border.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    final stroke = Paint()
      ..color = primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.105
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(
        center: Offset(size.width * 0.45, size.height * 0.50),
        radius: size.width * 0.22,
      ),
      -math.pi * 0.85,
      math.pi * 1.46,
      false,
      stroke,
    );
    canvas.drawCircle(
      Offset(size.width * 0.65, size.height * 0.44),
      size.width * 0.102,
      Paint()..color = secondary == primary ? accent : secondary,
    );
  }

  @override
  bool shouldRepaint(covariant _BrandMarkPainter old) =>
      old.primary != primary || old.secondary != secondary || old.bg != bg || old.border != border;
}

/// Staggered fade + subtle upward settle respecting reduced-motion settings.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 360),
    this.offsetY = 12,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacity;
  late final Animation<double> _dy;
  Timer? _delayTimer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration);
    final curved = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _opacity = curved;
    _dy = Tween<double>(begin: widget.offsetY, end: 0.0).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _ctrl.value = 1;
      return;
    }
    if (widget.delay == Duration.zero) {
      _ctrl.forward();
    } else {
      _delayTimer = Timer(widget.delay, () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: AnimatedBuilder(
        animation: _dy,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, _dy.value),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Velocity-preserving spring-physics press response (wraps [SpringScalePress]).
class TactilePress extends StatelessWidget {
  const TactilePress({
    super.key,
    required this.child,
    required this.onTap,
    this.pressedScale = 0.97,
  });

  final Widget child;
  final VoidCallback onTap;
  final double pressedScale;

  @override
  Widget build(BuildContext context) {
    return SpringScalePress(
      onTap: onTap,
      pressedScale: pressedScale,
      child: child,
    );
  }
}

/// Diagonal matte-paper shimmer sweep skeleton block (honors reduced motion & lifecycle).
class SkeletonBlock extends StatefulWidget {
  const SkeletonBlock({super.key, required this.height, this.width, this.radius = 16});

  final double height;
  final double? width;
  final double radius;

  @override
  State<SkeletonBlock> createState() => _SkeletonBlockState();
}

class _SkeletonBlockState extends State<SkeletonBlock>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _reduceMotion = false;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1350));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    _syncTicker();
  }

  void _syncTicker() {
    if (_reduceMotion || !_isForeground) {
      _ctrl.stop();
      if (_reduceMotion) _ctrl.value = 0.5;
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.surfaceContainerLow;
    final sheen = scheme.surfaceContainerHigh;
    final r = BorderRadius.circular(widget.radius);

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: r,
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (_, _) {
              final slide = -1.4 + _ctrl.value * 2.8;
              return DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment(slide - 0.7, -0.35),
                    end: Alignment(slide + 0.7, 0.35),
                    colors: [base, sheen, base],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
