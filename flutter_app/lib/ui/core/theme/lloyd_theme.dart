import 'package:material_ui/material_ui.dart';

/// Unified Anti-AI Editorial Design Tokens & Color Palettes.
///
/// Design ethos ("Editorial Paper & Obsidian Ink"):
/// - Light mode: crisp uncoated paper grounds, deep carbon ink, hairline structure.
/// - Dark mode: true neutral Obsidian / Mineral Zinc stepped luminance — zero muddy
///   olive/brown ambient washes, zero neon mint/salmon soup.
/// - Semantic color is strictly quarantined to subtle signal dots, goal pins, and
///   optional contextual callouts — never shouting red/green across the whole screen.
abstract final class LloydBrand {
  // Lloyd heritage reference tokens (used selectively in Honey Linen palette & brand mark).
  static const Color honeyBronze = Color(0xFFE8AE4B);
  static const Color linen = Color(0xFFF3EFE8);
  static const Color cottonRose = Color(0xFFEDD0CA);
  static const Color mutedTeal = Color(0xFF5D857B);
  static const Color lightCoral = Color(0xFFC86D6A);

  static const double space1 = 4;
  static const double space2 = 8;
  static const double space3 = 12;
  static const double space4 = 16;
  static const double space5 = 20;
  static const double space6 = 24;
  static const double space8 = 32;

  static const double radiusSmall = 10;
  static const double radiusMedium = 14;
  static const double radiusLarge = 20;
  static const double radiusExtraLarge = 26;
}

/// User-selectable editorial palettes (light-mode first, tuned Obsidian dark mode for each).
enum AppPalette {
  honeyLinen('honey_linen', 'Honey Linen', Color(0xFF2E5C53), Color(0xFFE8AE4B)),
  inkStone('ink_stone', 'Ink Stone', Color(0xFF1F2329), Color(0xFF7B8494)),
  matchaSage('matcha_sage', 'Matcha Sage', Color(0xFF2F5B42), Color(0xFF8FB088)),
  terracotta('terracotta', 'Terracotta', Color(0xFF8B402C), Color(0xFFD9956E)),
  cobaltInk('cobalt_ink', 'Cobalt Ink', Color(0xFF234785), Color(0xFF7FA2E0)),
  plumGraphite('plum_graphite', 'Plum Dusk', Color(0xFF5C4163), Color(0xFFC2A6C8));

  const AppPalette(this.id, this.label, this.swatchPrimary, this.swatchAccent);

  final String id;
  final String label;
  final Color swatchPrimary;
  final Color swatchAccent;

  static AppPalette fromId(String? id) => AppPalette.values.firstWhere(
        (p) => p.id == id,
        orElse: () => AppPalette.honeyLinen,
      );
}

/// Muted mineral attendance signal tokens (never loud traffic-light red/green).
@immutable
class AttendanceSemanticColors extends ThemeExtension<AttendanceSemanticColors> {
  const AttendanceSemanticColors({
    required this.healthy,
    required this.healthyContainer,
    required this.onHealthyContainer,
    required this.borderline,
    required this.borderlineContainer,
    required this.onBorderlineContainer,
    required this.critical,
    required this.criticalContainer,
    required this.onCriticalContainer,
    required this.unrecorded,
    required this.unrecordedContainer,
  });

  final Color healthy;
  final Color healthyContainer;
  final Color onHealthyContainer;
  final Color borderline;
  final Color borderlineContainer;
  final Color onBorderlineContainer;
  final Color critical;
  final Color criticalContainer;
  final Color onCriticalContainer;
  final Color unrecorded;
  final Color unrecordedContainer;

  /// Calm mineral inks calibrated for ≥4.5:1 contrast on uncoated paper light surfaces.
  static const AttendanceSemanticColors light = AttendanceSemanticColors(
    healthy: Color(0xFF245D51),
    healthyContainer: Color(0xFFE3EEEA),
    onHealthyContainer: Color(0xFF143A32),
    borderline: Color(0xFF915714),
    borderlineContainer: Color(0xFFF4E9D6),
    onBorderlineContainer: Color(0xFF57330A),
    critical: Color(0xFF9E3D38),
    criticalContainer: Color(0xFFF3E2E0),
    onCriticalContainer: Color(0xFF5B1D1A),
    unrecorded: Color(0xFF5C626C),
    unrecordedContainer: Color(0xFFECEAE6),
  );

  /// Refined mineral inks calibrated for ≥4.5:1 contrast on Obsidian dark surfaces (zero neon).
  static const AttendanceSemanticColors dark = AttendanceSemanticColors(
    healthy: Color(0xFF7CB7A8),
    healthyContainer: Color(0xFF172623),
    onHealthyContainer: Color(0xFFCDE5DF),
    borderline: Color(0xFFDAB46E),
    borderlineContainer: Color(0xFF282217),
    onBorderlineContainer: Color(0xFFF0DFBC),
    critical: Color(0xFFDC8D88),
    criticalContainer: Color(0xFF2A1B1A),
    onCriticalContainer: Color(0xFFF2D4D2),
    unrecorded: Color(0xFF9299A5),
    unrecordedContainer: Color(0xFF1E2228),
  );

  @override
  AttendanceSemanticColors copyWith({
    Color? healthy,
    Color? healthyContainer,
    Color? onHealthyContainer,
    Color? borderline,
    Color? borderlineContainer,
    Color? onBorderlineContainer,
    Color? critical,
    Color? criticalContainer,
    Color? onCriticalContainer,
    Color? unrecorded,
    Color? unrecordedContainer,
  }) {
    return AttendanceSemanticColors(
      healthy: healthy ?? this.healthy,
      healthyContainer: healthyContainer ?? this.healthyContainer,
      onHealthyContainer: onHealthyContainer ?? this.onHealthyContainer,
      borderline: borderline ?? this.borderline,
      borderlineContainer: borderlineContainer ?? this.borderlineContainer,
      onBorderlineContainer: onBorderlineContainer ?? this.onBorderlineContainer,
      critical: critical ?? this.critical,
      criticalContainer: criticalContainer ?? this.criticalContainer,
      onCriticalContainer: onCriticalContainer ?? this.onCriticalContainer,
      unrecorded: unrecorded ?? this.unrecorded,
      unrecordedContainer: unrecordedContainer ?? this.unrecordedContainer,
    );
  }

  @override
  AttendanceSemanticColors lerp(covariant ThemeExtension<AttendanceSemanticColors>? other, double t) {
    if (other is! AttendanceSemanticColors) return this;
    return AttendanceSemanticColors(
      healthy: Color.lerp(healthy, other.healthy, t)!,
      healthyContainer: Color.lerp(healthyContainer, other.healthyContainer, t)!,
      onHealthyContainer: Color.lerp(onHealthyContainer, other.onHealthyContainer, t)!,
      borderline: Color.lerp(borderline, other.borderline, t)!,
      borderlineContainer: Color.lerp(borderlineContainer, other.borderlineContainer, t)!,
      onBorderlineContainer: Color.lerp(onBorderlineContainer, other.onBorderlineContainer, t)!,
      critical: Color.lerp(critical, other.critical, t)!,
      criticalContainer: Color.lerp(criticalContainer, other.criticalContainer, t)!,
      onCriticalContainer: Color.lerp(onCriticalContainer, other.onCriticalContainer, t)!,
      unrecorded: Color.lerp(unrecorded, other.unrecorded, t)!,
      unrecordedContainer: Color.lerp(unrecordedContainer, other.unrecordedContainer, t)!,
    );
  }
}

/// Architectural surface, hairline, glass, and neutral ink tokens.
@immutable
class LloydSurfaceTokens extends ThemeExtension<LloydSurfaceTokens> {
  const LloydSurfaceTokens({
    required this.canvas,
    required this.plate,
    required this.plateSubtle,
    required this.recessed,
    required this.hairline,
    required this.hairlineStrong,
    required this.topSpecular,
    required this.ink,
    required this.inkMuted,
    required this.inkSubtle,
    required this.dockFill,
    required this.dockBorder,
    required this.dockActivePill,
    required this.dockActiveInk,
    required this.railTrack,
    required this.railFillNeutral,
  });

  final Color canvas;
  final Color plate;
  final Color plateSubtle;
  final Color recessed;
  final Color hairline;
  final Color hairlineStrong;
  final Color topSpecular;
  final Color ink;
  final Color inkMuted;
  final Color inkSubtle;
  final Color dockFill;
  final Color dockBorder;
  final Color dockActivePill;
  final Color dockActiveInk;
  final Color railTrack;
  final Color railFillNeutral;

  factory LloydSurfaceTokens.fromScheme(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    if (isDark) {
      return LloydSurfaceTokens(
        canvas: scheme.surface,
        plate: scheme.surfaceContainerLow,
        plateSubtle: scheme.surfaceContainer,
        recessed: scheme.surfaceContainerLowest,
        hairline: scheme.outlineVariant,
        hairlineStrong: scheme.outline,
        topSpecular: Colors.white.withValues(alpha: 0.06),
        ink: scheme.onSurface,
        inkMuted: scheme.onSurfaceVariant,
        inkSubtle: Color.lerp(scheme.onSurfaceVariant, scheme.surface, 0.22)!,
        dockFill: scheme.surfaceContainerLow.withValues(alpha: 0.92),
        dockBorder: Colors.white.withValues(alpha: 0.11),
        dockActivePill: scheme.primary,
        dockActiveInk: scheme.onPrimary,
        railTrack: Colors.white.withValues(alpha: 0.12),
        railFillNeutral: scheme.primary,
      );
    }
    return LloydSurfaceTokens(
      canvas: scheme.surface,
      plate: scheme.surfaceContainerLowest,
      plateSubtle: scheme.surfaceContainerLow,
      recessed: scheme.surfaceContainer,
      hairline: scheme.outlineVariant,
      hairlineStrong: scheme.outline,
      topSpecular: Colors.white.withValues(alpha: 0.92),
      ink: scheme.onSurface,
      inkMuted: scheme.onSurfaceVariant,
      inkSubtle: Color.lerp(scheme.onSurfaceVariant, scheme.surface, 0.16)!,
      dockFill: scheme.surfaceContainerLowest.withValues(alpha: 0.94),
      dockBorder: scheme.outlineVariant.withValues(alpha: 0.95),
      dockActivePill: scheme.primary,
      dockActiveInk: scheme.onPrimary,
      railTrack: scheme.onSurface.withValues(alpha: 0.10),
      railFillNeutral: scheme.primary,
    );
  }

  @override
  LloydSurfaceTokens copyWith({
    Color? canvas,
    Color? plate,
    Color? plateSubtle,
    Color? recessed,
    Color? hairline,
    Color? hairlineStrong,
    Color? topSpecular,
    Color? ink,
    Color? inkMuted,
    Color? inkSubtle,
    Color? dockFill,
    Color? dockBorder,
    Color? dockActivePill,
    Color? dockActiveInk,
    Color? railTrack,
    Color? railFillNeutral,
  }) {
    return LloydSurfaceTokens(
      canvas: canvas ?? this.canvas,
      plate: plate ?? this.plate,
      plateSubtle: plateSubtle ?? this.plateSubtle,
      recessed: recessed ?? this.recessed,
      hairline: hairline ?? this.hairline,
      hairlineStrong: hairlineStrong ?? this.hairlineStrong,
      topSpecular: topSpecular ?? this.topSpecular,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      inkSubtle: inkSubtle ?? this.inkSubtle,
      dockFill: dockFill ?? this.dockFill,
      dockBorder: dockBorder ?? this.dockBorder,
      dockActivePill: dockActivePill ?? this.dockActivePill,
      dockActiveInk: dockActiveInk ?? this.dockActiveInk,
      railTrack: railTrack ?? this.railTrack,
      railFillNeutral: railFillNeutral ?? this.railFillNeutral,
    );
  }

  @override
  LloydSurfaceTokens lerp(covariant ThemeExtension<LloydSurfaceTokens>? other, double t) {
    if (other is! LloydSurfaceTokens) return this;
    return LloydSurfaceTokens(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      plate: Color.lerp(plate, other.plate, t)!,
      plateSubtle: Color.lerp(plateSubtle, other.plateSubtle, t)!,
      recessed: Color.lerp(recessed, other.recessed, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      hairlineStrong: Color.lerp(hairlineStrong, other.hairlineStrong, t)!,
      topSpecular: Color.lerp(topSpecular, other.topSpecular, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      inkSubtle: Color.lerp(inkSubtle, other.inkSubtle, t)!,
      dockFill: Color.lerp(dockFill, other.dockFill, t)!,
      dockBorder: Color.lerp(dockBorder, other.dockBorder, t)!,
      dockActivePill: Color.lerp(dockActivePill, other.dockActivePill, t)!,
      dockActiveInk: Color.lerp(dockActiveInk, other.dockActiveInk, t)!,
      railTrack: Color.lerp(railTrack, other.railTrack, t)!,
      railFillNeutral: Color.lerp(railFillNeutral, other.railFillNeutral, t)!,
    );
  }
}

/// Restrained architectural surface gradients & shadows — zero muddy dark-mode tints!
@immutable
class PulseGradients extends ThemeExtension<PulseGradients> {
  const PulseGradients({
    required this.heroSurface,
    required this.ambientCanvas,
    required this.elevatedCard,
    required this.depthShadow,
  });

  final LinearGradient heroSurface;
  final LinearGradient ambientCanvas;
  final LinearGradient elevatedCard;
  final List<BoxShadow> depthShadow;

  factory PulseGradients.fromScheme(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    if (isDark) {
      // Pure stepped mineral Obsidian — zero green/brown/purple mud wash across the canvas.
      return PulseGradients(
        heroSurface: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            scheme.surfaceContainer,
            scheme.surfaceContainerLow,
          ],
        ),
        ambientCanvas: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(scheme.surface, scheme.surfaceContainerLow, 0.35)!,
            scheme.surface,
          ],
        ),
        elevatedCard: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            scheme.surfaceContainer,
            scheme.surfaceContainerLow,
          ],
        ),
        depthShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.44),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      );
    }

    // Light mode: crisp uncoated archival paper lifting gently to pure white plates.
    return PulseGradients(
      heroSurface: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          scheme.surfaceContainerLowest,
          Color.lerp(scheme.surfaceContainerLowest, scheme.surfaceContainerLow, 0.45)!,
        ],
      ),
      ambientCanvas: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.lerp(scheme.surface, scheme.surfaceContainerLowest, 0.28)!,
          scheme.surface,
        ],
      ),
      elevatedCard: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          scheme.surfaceContainerLowest,
          Color.lerp(scheme.surfaceContainerLowest, scheme.surfaceContainerLow, 0.22)!,
        ],
      ),
      depthShadow: [
        BoxShadow(
          color: scheme.onSurface.withValues(alpha: 0.04),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
        BoxShadow(
          color: scheme.onSurface.withValues(alpha: 0.02),
          blurRadius: 3,
          offset: const Offset(0, 1),
        ),
      ],
    );
  }

  @override
  PulseGradients copyWith({
    LinearGradient? heroSurface,
    LinearGradient? ambientCanvas,
    LinearGradient? elevatedCard,
    List<BoxShadow>? depthShadow,
  }) {
    return PulseGradients(
      heroSurface: heroSurface ?? this.heroSurface,
      ambientCanvas: ambientCanvas ?? this.ambientCanvas,
      elevatedCard: elevatedCard ?? this.elevatedCard,
      depthShadow: depthShadow ?? this.depthShadow,
    );
  }

  @override
  PulseGradients lerp(covariant ThemeExtension<PulseGradients>? other, double t) {
    if (other is! PulseGradients) return this;
    return PulseGradients(
      heroSurface: LinearGradient.lerp(heroSurface, other.heroSurface, t) ?? heroSurface,
      ambientCanvas: LinearGradient.lerp(ambientCanvas, other.ambientCanvas, t) ?? ambientCanvas,
      elevatedCard: LinearGradient.lerp(elevatedCard, other.elevatedCard, t) ?? elevatedCard,
      depthShadow: t < 0.5 ? depthShadow : other.depthShadow,
    );
  }
}

extension AttendanceThemeX on BuildContext {
  AttendanceSemanticColors get attendanceColors =>
      Theme.of(this).extension<AttendanceSemanticColors>() ?? AttendanceSemanticColors.light;

  PulseGradients get pulseGradients =>
      Theme.of(this).extension<PulseGradients>() ?? PulseGradients.fromScheme(Theme.of(this).colorScheme);

  LloydSurfaceTokens get surfaceTokens =>
      Theme.of(this).extension<LloydSurfaceTokens>() ??
      LloydSurfaceTokens.fromScheme(Theme.of(this).colorScheme);
}

abstract final class LloydTheme {
  static ColorScheme _lightSchemeFor(AppPalette palette) => switch (palette) {
        AppPalette.inkStone => const ColorScheme(
            brightness: Brightness.light,
            primary: Color(0xFF1F2329),
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFE7E8EB),
            onPrimaryContainer: Color(0xFF121417),
            secondary: Color(0xFF5D6674),
            onSecondary: Color(0xFFFFFFFF),
            secondaryContainer: Color(0xFFECEEEF),
            onSecondaryContainer: Color(0xFF1E2228),
            tertiary: Color(0xFF7B8494),
            onTertiary: Color(0xFFFFFFFF),
            tertiaryContainer: Color(0xFFEDEEF1),
            onTertiaryContainer: Color(0xFF282D35),
            error: Color(0xFFA13A35),
            onError: Color(0xFFFFFFFF),
            errorContainer: Color(0xFFF3E2E0),
            onErrorContainer: Color(0xFF5B1D1A),
            surface: Color(0xFFF6F6F4),
            onSurface: Color(0xFF121316),
            onSurfaceVariant: Color(0xFF565B63),
            outline: Color(0xFFCFCFD2),
            outlineVariant: Color(0xFFE4E4E6),
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: Color(0xFF141518),
            onInverseSurface: Color(0xFFF4F4F5),
            inversePrimary: Color(0xFFD4D7DD),
            surfaceContainerLowest: Color(0xFFFFFFFF),
            surfaceContainerLow: Color(0xFFF0F0EE),
            surfaceContainer: Color(0xFFE9E9E7),
            surfaceContainerHigh: Color(0xFFE0E0DD),
            surfaceContainerHighest: Color(0xFFD5D6D8),
          ),
        AppPalette.matchaSage => const ColorScheme(
            brightness: Brightness.light,
            primary: Color(0xFF2F5B42),
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFE1EAE2),
            onPrimaryContainer: Color(0xFF142B1E),
            secondary: Color(0xFF8FB088),
            onSecondary: Color(0xFF172616),
            secondaryContainer: Color(0xFFE6EEE3),
            onSecondaryContainer: Color(0xFF1E301C),
            tertiary: Color(0xFFA38258),
            onTertiary: Color(0xFFFFFFFF),
            tertiaryContainer: Color(0xFFF0E6D8),
            onTertiaryContainer: Color(0xFF392710),
            error: Color(0xFFA13A35),
            onError: Color(0xFFFFFFFF),
            errorContainer: Color(0xFFF3E2E0),
            onErrorContainer: Color(0xFF5B1D1A),
            surface: Color(0xFFF5F6F3),
            onSurface: Color(0xFF151916),
            onSurfaceVariant: Color(0xFF515A53),
            outline: Color(0xFFCBCFC8),
            outlineVariant: Color(0xFFE1E5DE),
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: Color(0xFF151916),
            onInverseSurface: Color(0xFFF1F3EF),
            inversePrimary: Color(0xFF9AC2A6),
            surfaceContainerLowest: Color(0xFFFFFFFF),
            surfaceContainerLow: Color(0xFFEFF1EC),
            surfaceContainer: Color(0xFFE7EAE3),
            surfaceContainerHigh: Color(0xFFDDE2D9),
            surfaceContainerHighest: Color(0xFFD1D7CD),
          ),
        AppPalette.terracotta => const ColorScheme(
            brightness: Brightness.light,
            primary: Color(0xFF8B402C),
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFF1DFD8),
            onPrimaryContainer: Color(0xFF3A160D),
            secondary: Color(0xFFD9956E),
            onSecondary: Color(0xFF35190A),
            secondaryContainer: Color(0xFFF5E6DC),
            onSecondaryContainer: Color(0xFF422110),
            tertiary: Color(0xFF506B60),
            onTertiary: Color(0xFFFFFFFF),
            tertiaryContainer: Color(0xFFDEE7E3),
            onTertiaryContainer: Color(0xFF172821),
            error: Color(0xFFA13A35),
            onError: Color(0xFFFFFFFF),
            errorContainer: Color(0xFFF3E2E0),
            onErrorContainer: Color(0xFF5B1D1A),
            surface: Color(0xFFF8F5F2),
            onSurface: Color(0xFF1B1614),
            onSurfaceVariant: Color(0xFF605651),
            outline: Color(0xFFD8CCC6),
            outlineVariant: Color(0xFFE9E0DB),
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: Color(0xFF1B1614),
            onInverseSurface: Color(0xFFF5EFEA),
            inversePrimary: Color(0xFFE1A590),
            surfaceContainerLowest: Color(0xFFFFFFFF),
            surfaceContainerLow: Color(0xFFF2ECE7),
            surfaceContainer: Color(0xFFEBE3DD),
            surfaceContainerHigh: Color(0xFFE2D8D0),
            surfaceContainerHighest: Color(0xFFD6C9C0),
          ),
        AppPalette.cobaltInk => const ColorScheme(
            brightness: Brightness.light,
            primary: Color(0xFF234785),
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFDFE6F5),
            onPrimaryContainer: Color(0xFF0E1F3F),
            secondary: Color(0xFF7FA2E0),
            onSecondary: Color(0xFF11203B),
            secondaryContainer: Color(0xFFE6ECF7),
            onSecondaryContainer: Color(0xFF182A4A),
            tertiary: Color(0xFF556072),
            onTertiary: Color(0xFFFFFFFF),
            tertiaryContainer: Color(0xFFE2E6EC),
            onTertiaryContainer: Color(0xFF1C222D),
            error: Color(0xFFA13A35),
            onError: Color(0xFFFFFFFF),
            errorContainer: Color(0xFFF3E2E0),
            onErrorContainer: Color(0xFF5B1D1A),
            surface: Color(0xFFF5F7FA),
            onSurface: Color(0xFF13161D),
            onSurfaceVariant: Color(0xFF515866),
            outline: Color(0xFFCAD1DC),
            outlineVariant: Color(0xFFE1E5EC),
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: Color(0xFF13161D),
            onInverseSurface: Color(0xFFF0F2F7),
            inversePrimary: Color(0xFF9DB8EA),
            surfaceContainerLowest: Color(0xFFFFFFFF),
            surfaceContainerLow: Color(0xFFEDF0F5),
            surfaceContainer: Color(0xFFE6EAF1),
            surfaceContainerHigh: Color(0xFFDCE1EB),
            surfaceContainerHighest: Color(0xFFCFD6E2),
          ),
        AppPalette.plumGraphite => const ColorScheme(
            brightness: Brightness.light,
            primary: Color(0xFF5C4163),
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFEBE2ED),
            onPrimaryContainer: Color(0xFF28172D),
            secondary: Color(0xFFC2A6C8),
            onSecondary: Color(0xFF2C1930),
            secondaryContainer: Color(0xFFF0E8F2),
            onSecondaryContainer: Color(0xFF36213B),
            tertiary: Color(0xFF606673),
            onTertiary: Color(0xFFFFFFFF),
            tertiaryContainer: Color(0xFFE4E6EA),
            onTertiaryContainer: Color(0xFF1E222A),
            error: Color(0xFFA13A44),
            onError: Color(0xFFFFFFFF),
            errorContainer: Color(0xFFF3E2E4),
            onErrorContainer: Color(0xFF59161F),
            surface: Color(0xFFF7F5F8),
            onSurface: Color(0xFF171419),
            onSurfaceVariant: Color(0xFF595260),
            outline: Color(0xFFD3CCD6),
            outlineVariant: Color(0xFFE7E2E9),
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: Color(0xFF171419),
            onInverseSurface: Color(0xFFF3EFF4),
            inversePrimary: Color(0xFFCEB3D4),
            surfaceContainerLowest: Color(0xFFFFFFFF),
            surfaceContainerLow: Color(0xFFF1EDF2),
            surfaceContainer: Color(0xFFEAE5EC),
            surfaceContainerHigh: Color(0xFFE0D9E3),
            surfaceContainerHighest: Color(0xFFD4CCD7),
          ),
        AppPalette.honeyLinen => const ColorScheme(
            brightness: Brightness.light,
            primary: Color(0xFF2E5C53),
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFEEE0DA),
            onPrimaryContainer: Color(0xFF3B2420),
            secondary: LloydBrand.honeyBronze,
            onSecondary: Color(0xFF332400),
            secondaryContainer: Color(0xFFF4E8CE),
            onSecondaryContainer: Color(0xFF3E2D05),
            tertiary: LloydBrand.mutedTeal,
            onTertiary: Color(0xFFFFFFFF),
            tertiaryContainer: Color(0xFFE0EBE7),
            onTertiaryContainer: Color(0xFF16322B),
            error: Color(0xFFA13A35),
            onError: Color(0xFFFFFFFF),
            errorContainer: Color(0xFFF3E2E0),
            onErrorContainer: Color(0xFF5B1D1A),
            surface: Color(0xFFF7F5F1),
            onSurface: Color(0xFF151517),
            onSurfaceVariant: Color(0xFF58585E),
            outline: Color(0xFFD2CEC7),
            outlineVariant: Color(0xFFE5E1DA),
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: Color(0xFF151517),
            onInverseSurface: Color(0xFFF5F3EF),
            inversePrimary: Color(0xFF8EB8AE),
            surfaceContainerLowest: Color(0xFFFFFFFF),
            surfaceContainerLow: Color(0xFFF1EEE8),
            surfaceContainer: Color(0xFFEAE6DE),
            surfaceContainerHigh: Color(0xFFE1DCD2),
            surfaceContainerHighest: Color(0xFFD6D0C5),
          ),
      };

  /// Architectural Obsidian & Mineral Zinc dark schemes:
  /// Crisp near-black slate canvas + tight neutral stepped elevation + razor hairlines.
  /// Zero olive-green mud wash, zero blinding pure #FFFFFF text, WCAG ≥4.5:1 secondary ink.
  static ColorScheme _darkSchemeFor(AppPalette palette) => switch (palette) {
        AppPalette.inkStone => const ColorScheme(
            brightness: Brightness.dark,
            primary: Color(0xFFE6E8EC),
            onPrimary: Color(0xFF0D0E10),
            primaryContainer: Color(0xFF23262C),
            onPrimaryContainer: Color(0xFFEDEFF2),
            secondary: Color(0xFFB5BCC7),
            onSecondary: Color(0xFF13161B),
            secondaryContainer: Color(0xFF202329),
            onSecondaryContainer: Color(0xFFE4E7EC),
            tertiary: Color(0xFF9AA2B0),
            onTertiary: Color(0xFF14171D),
            tertiaryContainer: Color(0xFF1F2329),
            onTertiaryContainer: Color(0xFFDDE1E8),
            error: Color(0xFFDC8D88),
            onError: Color(0xFF3E1210),
            errorContainer: Color(0xFF2A1B1A),
            onErrorContainer: Color(0xFFF2D4D2),
            surface: Color(0xFF09090B),
            onSurface: Color(0xFFF4F4F5),
            onSurfaceVariant: Color(0xFF9BA1AC),
            outline: Color(0xFF32353C),
            outlineVariant: Color(0xFF202328),
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: Color(0xFFF4F4F5),
            onInverseSurface: Color(0xFF111214),
            inversePrimary: Color(0xFF1F2329),
            surfaceContainerLowest: Color(0xFF060608),
            surfaceContainerLow: Color(0xFF111215),
            surfaceContainer: Color(0xFF17181C),
            surfaceContainerHigh: Color(0xFF1E2025),
            surfaceContainerHighest: Color(0xFF272A30),
          ),
        AppPalette.matchaSage => const ColorScheme(
            brightness: Brightness.dark,
            primary: Color(0xFF98BE9E),
            onPrimary: Color(0xFF0E2116),
            primaryContainer: Color(0xFF1E2A22),
            onPrimaryContainer: Color(0xFFD5E8D8),
            secondary: Color(0xFFA7BA9F),
            onSecondary: Color(0xFF141F13),
            secondaryContainer: Color(0xFF1E251D),
            onSecondaryContainer: Color(0xFFDCE6D8),
            tertiary: Color(0xFFCBB18B),
            onTertiary: Color(0xFF2B1D0B),
            tertiaryContainer: Color(0xFF272219),
            onTertiaryContainer: Color(0xFFEBDFCB),
            error: Color(0xFFDC8D88),
            onError: Color(0xFF3E1210),
            errorContainer: Color(0xFF2A1B1A),
            onErrorContainer: Color(0xFFF2D4D2),
            surface: Color(0xFF0A0C0B),
            onSurface: Color(0xFFF1F3F0),
            onSurfaceVariant: Color(0xFF9AA39B),
            outline: Color(0xFF2F3631),
            outlineVariant: Color(0xFF1E2420),
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: Color(0xFFF1F3F0),
            onInverseSurface: Color(0xFF121513),
            inversePrimary: Color(0xFF2F5B42),
            surfaceContainerLowest: Color(0xFF060807),
            surfaceContainerLow: Color(0xFF111412),
            surfaceContainer: Color(0xFF171B18),
            surfaceContainerHigh: Color(0xFF1E2320),
            surfaceContainerHighest: Color(0xFF272D29),
          ),
        AppPalette.terracotta => const ColorScheme(
            brightness: Brightness.dark,
            primary: Color(0xFFDDA18B),
            onPrimary: Color(0xFF33150C),
            primaryContainer: Color(0xFF2B1E1A),
            onPrimaryContainer: Color(0xFFF0D7CE),
            secondary: Color(0xFFD9B18A),
            onSecondary: Color(0xFF2E1B0A),
            secondaryContainer: Color(0xFF261F19),
            onSecondaryContainer: Color(0xFFEFE0D0),
            tertiary: Color(0xFF93B3A5),
            onTertiary: Color(0xFF13261F),
            tertiaryContainer: Color(0xFF1B2622),
            onTertiaryContainer: Color(0xFFD2E4DC),
            error: Color(0xFFDC8D88),
            onError: Color(0xFF3E1210),
            errorContainer: Color(0xFF2A1B1A),
            onErrorContainer: Color(0xFFF2D4D2),
            surface: Color(0xFF0C0B0A),
            onSurface: Color(0xFFF3F0EC),
            onSurfaceVariant: Color(0xFFA39B95),
            outline: Color(0xFF342E2B),
            outlineVariant: Color(0xFF221E1C),
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: Color(0xFFF3F0EC),
            onInverseSurface: Color(0xFF161311),
            inversePrimary: Color(0xFF8F432E),
            surfaceContainerLowest: Color(0xFF070606),
            surfaceContainerLow: Color(0xFF131110),
            surfaceContainer: Color(0xFF1A1715),
            surfaceContainerHigh: Color(0xFF221E1C),
            surfaceContainerHighest: Color(0xFF2C2724),
          ),
        AppPalette.cobaltInk => const ColorScheme(
            brightness: Brightness.dark,
            primary: Color(0xFF9AB6EA),
            onPrimary: Color(0xFF0E1F3F),
            primaryContainer: Color(0xFF1A2438),
            onPrimaryContainer: Color(0xFFD6E2F7),
            secondary: Color(0xFFA3B4CE),
            onSecondary: Color(0xFF121F33),
            secondaryContainer: Color(0xFF1C2330),
            onSecondaryContainer: Color(0xFFDCE4F2),
            tertiary: Color(0xFF9CA6B8),
            onTertiary: Color(0xFF181F2B),
            tertiaryContainer: Color(0xFF1E232D),
            onTertiaryContainer: Color(0xFFDDE2EB),
            error: Color(0xFFDC8D88),
            onError: Color(0xFF3E1210),
            errorContainer: Color(0xFF2A1B1A),
            onErrorContainer: Color(0xFFF2D4D2),
            surface: Color(0xFF0A0C10),
            onSurface: Color(0xFFF1F3F7),
            onSurfaceVariant: Color(0xFF9AA2B2),
            outline: Color(0xFF2D3340),
            outlineVariant: Color(0xFF1D222B),
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: Color(0xFFF1F3F7),
            onInverseSurface: Color(0xFF11141B),
            inversePrimary: Color(0xFF234785),
            surfaceContainerLowest: Color(0xFF06070A),
            surfaceContainerLow: Color(0xFF101319),
            surfaceContainer: Color(0xFF161A22),
            surfaceContainerHigh: Color(0xFF1D222C),
            surfaceContainerHighest: Color(0xFF252C38),
          ),
        AppPalette.plumGraphite => const ColorScheme(
            brightness: Brightness.dark,
            primary: Color(0xFFCDB2D4),
            onPrimary: Color(0xFF26142B),
            primaryContainer: Color(0xFF271D2A),
            onPrimaryContainer: Color(0xFFEADEEF),
            secondary: Color(0xFFBBA9C0),
            onSecondary: Color(0xFF221626),
            secondaryContainer: Color(0xFF231D26),
            onSecondaryContainer: Color(0xFFE6DDE9),
            tertiary: Color(0xFFA6AAB6),
            onTertiary: Color(0xFF1A1D24),
            tertiaryContainer: Color(0xFF20222A),
            onTertiaryContainer: Color(0xFFDFE2E9),
            error: Color(0xFFE2939C),
            onError: Color(0xFF3E1218),
            errorContainer: Color(0xFF2B1B1E),
            onErrorContainer: Color(0xFFF4D5DA),
            surface: Color(0xFF0B0A0D),
            onSurface: Color(0xFFF3F1F5),
            onSurfaceVariant: Color(0xFFA29CA9),
            outline: Color(0xFF332E38),
            outlineVariant: Color(0xFF221E26),
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: Color(0xFFF3F1F5),
            onInverseSurface: Color(0xFF141117),
            inversePrimary: Color(0xFF5C4163),
            surfaceContainerLowest: Color(0xFF070608),
            surfaceContainerLow: Color(0xFF121015),
            surfaceContainer: Color(0xFF18161C),
            surfaceContainerHigh: Color(0xFF201D25),
            surfaceContainerHighest: Color(0xFF292530),
          ),
        // Default Honey Linen dark mode: razor-crisp Obsidian Zinc with whisper-warm bone ink
        // and restrained muted teal/honey accents (NO muddy olive-green soup!).
        AppPalette.honeyLinen => const ColorScheme(
            brightness: Brightness.dark,
            primary: Color(0xFF8EC0B4),
            onPrimary: Color(0xFF0D231E),
            primaryContainer: Color(0xFF1C2725),
            onPrimaryContainer: Color(0xFFD6EAE5),
            secondary: Color(0xFFE8BE6E),
            onSecondary: Color(0xFF2B1D00),
            secondaryContainer: Color(0xFF262118),
            onSecondaryContainer: Color(0xFFF3E2BC),
            tertiary: Color(0xFFD9B8B2),
            onTertiary: Color(0xFF361D1A),
            tertiaryContainer: Color(0xFF271F1E),
            onTertiaryContainer: Color(0xFFF0D9D5),
            error: Color(0xFFDC8D88),
            onError: Color(0xFF3E1210),
            errorContainer: Color(0xFF2A1B1A),
            onErrorContainer: Color(0xFFF2D4D2),
            surface: Color(0xFF0B0C0E),
            onSurface: Color(0xFFF2F2F0),
            onSurfaceVariant: Color(0xFF9EA2AA),
            outline: Color(0xFF30343B),
            outlineVariant: Color(0xFF1F2227),
            shadow: Color(0xFF000000),
            scrim: Color(0xFF000000),
            inverseSurface: Color(0xFFF2F2F0),
            onInverseSurface: Color(0xFF121316),
            inversePrimary: Color(0xFF2E5C53),
            surfaceContainerLowest: Color(0xFF070809),
            surfaceContainerLow: Color(0xFF121417),
            surfaceContainer: Color(0xFF171A1F),
            surfaceContainerHigh: Color(0xFF1E2228),
            surfaceContainerHighest: Color(0xFF272C34),
          ),
      };

  static ThemeData light([AppPalette palette = AppPalette.honeyLinen, ColorScheme? dynamicOverride]) {
    final scheme = dynamicOverride ?? _lightSchemeFor(palette);
    return _build(scheme, AttendanceSemanticColors.light);
  }

  static ThemeData dark([AppPalette palette = AppPalette.honeyLinen, ColorScheme? dynamicOverride]) {
    final scheme = dynamicOverride ?? _darkSchemeFor(palette);
    return _build(scheme, AttendanceSemanticColors.dark);
  }

  static ThemeData _build(ColorScheme scheme, AttendanceSemanticColors semantic) {
    final isDark = scheme.brightness == Brightness.dark;
    final surfaces = LloydSurfaceTokens.fromScheme(scheme);
    final baseText = isDark
        ? Typography.material2021(platform: TargetPlatform.android).white
        : Typography.material2021(platform: TargetPlatform.android).black;

    final textTheme = baseText
        .apply(
          fontFamily: 'SchibstedGrotesk',
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        )
        .copyWith(
          displayLarge: const TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 54,
            fontWeight: FontWeight.w800,
            letterSpacing: -2.2,
            height: 0.98,
          ),
          displaySmall: const TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.25,
            height: 1.04,
          ),
          headlineMedium: const TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
            height: 1.12,
          ),
          headlineSmall: const TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
          titleLarge: const TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 17.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.25,
          ),
          titleMedium: const TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.12,
          ),
          titleSmall: const TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.05,
          ),
          bodyLarge: const TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 15,
            height: 1.44,
          ),
          bodyMedium: const TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 13.5,
            height: 1.42,
          ),
          bodySmall: const TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 12.5,
            height: 1.38,
          ),
          labelLarge: const TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.05,
          ),
          labelMedium: const TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          labelSmall: const TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'SchibstedGrotesk',
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      canvasColor: scheme.surface,
      textTheme: textTheme,
      extensions: [semantic, surfaces, PulseGradients.fromScheme(scheme)],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.headlineSmall?.copyWith(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        color: surfaces.plate,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
          side: BorderSide(color: surfaces.hairline, width: 1),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        subtitleTextStyle: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.onPrimary;
          return scheme.onSurfaceVariant;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return scheme.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return scheme.outline;
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? scheme.surfaceContainer : scheme.surfaceContainerLow,
        selectedColor: scheme.primary,
        checkmarkColor: scheme.onPrimary,
        labelStyle: textTheme.labelMedium?.copyWith(color: scheme.onSurface),
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onPrimary,
          fontWeight: FontWeight.w700,
        ),
        side: BorderSide(color: surfaces.hairline, width: 1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: scheme.primary,
        inactiveTrackColor: surfaces.railTrack,
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: 0.14),
        trackHeight: 4.5,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? scheme.surfaceContainer : scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
          side: BorderSide(color: surfaces.hairline),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LloydBrand.radiusMedium)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          backgroundColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: textTheme.labelLarge,
          side: BorderSide(color: surfaces.hairlineStrong, width: 1.0),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LloydBrand.radiusMedium)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LloydBrand.radiusSmall)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? scheme.surfaceContainerLow : scheme.surfaceContainerLowest,
        hintStyle: TextStyle(fontFamily: 'SchibstedGrotesk', color: scheme.onSurfaceVariant),
        labelStyle: TextStyle(fontFamily: 'SchibstedGrotesk', color: scheme.onSurfaceVariant),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LloydBrand.radiusMedium),
          borderSide: BorderSide(color: surfaces.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LloydBrand.radiusMedium),
          borderSide: BorderSide(color: surfaces.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LloydBrand.radiusMedium),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: scheme.primary,
          selectedForegroundColor: scheme.onPrimary,
          foregroundColor: scheme.onSurfaceVariant,
          backgroundColor: isDark ? scheme.surfaceContainerLow : scheme.surfaceContainerLowest,
          side: BorderSide(color: surfaces.hairline),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LloydBrand.radiusMedium)),
          textStyle: const TextStyle(
            fontFamily: 'SchibstedGrotesk',
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? scheme.surfaceContainerLow : scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: surfaces.hairlineStrong,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(LloydBrand.radiusExtraLarge)),
          side: BorderSide.none,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(
          fontFamily: 'SchibstedGrotesk',
          color: scheme.onInverseSurface,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LloydBrand.radiusMedium)),
      ),
      dividerTheme: DividerThemeData(color: surfaces.hairline, thickness: 0.9, space: 1),
      scrollbarTheme: ScrollbarThemeData(
        radius: const Radius.circular(999),
        thickness: WidgetStateProperty.all(3),
        thumbColor: WidgetStateProperty.all(scheme.onSurface.withValues(alpha: 0.16)),
      ),
    );
  }
}
