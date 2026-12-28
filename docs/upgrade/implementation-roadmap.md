# Implementation Roadmap — *Lloyd Campus Pulse* (Hybrid Upgrade)

Incremental, reversible phases. Each phase passes `flutter analyze --no-fatal-infos` + `flutter test` before moving to the next.

## Phase 1 — Project Intelligence Audit *(DONE — 2026-12-27)*
- Installed `flutter-improve-design` and `flutter-ui-essentials`.
- Verified toolchain (`flutter doctor -v`), static analysis (`0` errors / `0` warnings), tests (`69/69`), and `flutter pub outdated`.
- Wrote `project-audit.md`, `feature-inventory.md`, `api-contracts.md`, `design-audit.md`, and `implementation-roadmap.md`.

## Phase 2 — Design System, Dynamic Color, Haptics & Shared Primitives
- Add `dynamic_color` package (optional toggle, default `false` → Honey Linen brand palette).
- Extend `lib/ui/core/theme/lloyd_theme.dart` with centralized gradient tokens, elevation/depth shadows, and M3 Expressive motion curves/durations.
- Create shared helpers:
  - `lib/ui/core/haptics/lloyd_haptics.dart` (centralized vibration feedback + persisted toggle in `/appearance`).
  - `lib/ui/core/widgets/campus_orbit.dart` (**3D Campus Orbit** interactive `CustomPainter` + `Matrix4` tilt, `RepaintBoundary`, static reduced-motion fallback).
  - `lib/ui/core/widgets/bottom_padding.dart` (dynamic inset clearance + `Scrollbar` adoption).
  - `lib/ui/core/widgets/immersive_splash.dart` (replaces bare `CircularProgressIndicator()` on `/splash`).

## Phase 3 — New-User Onboarding & Dedicated Appearance Page
- Build `/onboarding` (`NewUserOnboardingView`): 3 calm, spatial swipe screens (Live Orbit Glance → Own Goal `0%–100%` → Direct Alerts Permission) shown once to new users; zero clutter.
- Build `/appearance` (`AppearanceView`): Light/Dark/System mode, **Dynamic Material You toggle**, 5 brand palette swatches, live miniature gradient preview, Haptics toggle.
- Link `/appearance` cleanly from `ProfileView` and `ServicesHubView`.

## Phase 4 — Dashboard Hero, Clean Goal Picker & Profile Overhaul
- **Dashboard (`DashboardView`):** Integrate soft contextual gradient + interactive **3D Campus Orbit** hero (tappable/tiltable, real attendance mapped to orbital rings), keep `ThresholdRail` inside subject rows, add subtle depth and tactile haptics.
- **Attendance Goal:** **Remove all meme cards** and meme copy; ship a clean, precision `0%–100%` goal studio with smooth haptic tick detents, animated numeral, quick presets, and honest math summary.
- **Profile (`ProfileView`):** Elevated student portrait header with soft gradient tint, **top-left Edit icon** on the Details section opening a clean local-only edit sheet (persisted locally in Drift — ERP stays strictly read-only), Appearance row → `/appearance`, streamlined settings rows.

## Phase 5 — Brand-New Minimal Widget & Widget Studio (From Scratch)
- Delete old `widget_attendance.xml`, `widget_surface_*.xml`, `widget_chip_*.xml`, and rewrite `AttendanceWidgetProvider.kt`.
- Ship a tiny, minimal **`2×2` / `3×1` glass-gradient capsule** widget: crisp tabular `%`, micro status dot + thin goal bar, tap-to-open, single minimal refresh tap.
- Rebuild `WidgetStudioView` with live preview, gradient tint picker (4–6 curated hues + light/dark), micro-bar toggle, and Pin button.

## Phase 6 — Secondary Screens Polish & Optional Teacher Endpoint Probe
- Align `CalendarView`, `FeeReceiptsView`, `LatestAttendanceView`, `SubjectDetailView`, `SimulationView`, `SyllabusBrowserView`, `SyllabusDetailView`, and `LoginView` with gradient-depth accents, `Scrollbar`, `BottomPadding`, and `LloydHaptics`.
- *(Only with live student token or user-provided sanitized JSON)* Test read-only `GET /api/teacher/list` and `GET /api/student/me/mini-project/teachers` to confirm whether faculty photos/emails/departments are exposed to student JWTs.

## Phase 7 — Verification, Device Visual Review & Release Prep
- Run `flutter analyze --no-fatal-infos`, `flutter test`, and add widget tests for `CampusOrbit`, `AppearanceView`, `NewUserOnboardingView`, local Profile edit persistence, and minimal `ImmersiveSplash`.
- Run `flutter build apk --release --target-platform android-arm64` and verify size `< 45 MB` + `zipalign -c -P 16 4`.
- With a connected device/emulator, capture screenshots (light, dark, `font_scale 1.3`) across all core flows and invoke `flutter_a11y_agent` review.
