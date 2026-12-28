# Design Audit — Current State vs Hybrid *Lloyd Campus Pulse* Target

## 1. Honest Diagnosis of Current UI (`flutter_app/lib/ui/`)
The previous **Pocket Timetable** pass removed box soup, bundled `SchibstedGrotesk` (`400–800`), fixed dark mode base typography (`.white`), defaulted light-first with 5 palettes, rebuilt notifications with 3 quiet/priority channels, and added `ThresholdRail`.

**What the user rightly flagged as still falling short:**
1. **Too plain / flat:** Unboxed hairline rows on solid cream look austere and flat instead of tactile, warm, dimensional, and alive.
2. **Missing controlled gradients & selective 3D depth:** Zero atmospheric gradient backdrop on hero/surfaces and zero interactive 3D hero focal point (**Campus Orbit**).
3. **Loading screen is generic:** `/splash` is a bare `CircularProgressIndicator()`.
4. **No dedicated new-user onboarding screens:** Only a bare OS permission call exists after login.
5. **Goal memes no longer wanted:** User explicitly asked to remove meme cards from the Attendance Goal picker (keep clean `0%–100%` goal controls, live threshold math, and refined feedback copy).
6. **Appearance buried inside Profile:** Needs its own dedicated `/appearance` page (Light/Dark/System, **Dynamic Material You toggle**, 5 brand palettes, Haptics toggle, Reduced Motion preview).
7. **Profile page lacks local Edit affordance:** Needs a clear **top-left edit icon** on the details section to edit local on-device profile notes/overrides cleanly.
8. **Haptics inconsistent:** Needs deliberate, subtle haptic vocabulary across tab switches, slider snaps, goal steppers, toggles, pull-to-refresh, and primary actions (plus a user toggle in Appearance).
9. **Widget still too busy:** User disliked the previous `3×2` layout; wants a **tiny, minimal, glass-gradient capsule widget** (`2×2` / `3×1` — `%` + micro dot/bar + tap to refresh).

## 2. Specific Hygiene Issues Found (via `flutter-ui-essentials` & `android.md`)
- Missing `Scrollbar` wrappers on vertical scrollable lists (`dashboard_view.dart`, `calendar_view.dart`, `profile_view.dart`, `latest_attendance_view.dart`, `fee_receipts_view.dart`).
- Hardcoded `bottom: 118` padding instead of dynamic `MediaQuery.viewPaddingOf(context).bottom`-aware `BottomPadding` helper.
- `SyllabusBrowserView` & `SyllabusDetailView` still use legacy `Card` widgets instead of the unified design tokens.
- Missing visual device screenshot captures (`adb devices` returned empty; no emulator or device attached yet).

## 3. Target Design System (Confirmed Hybrid Direction)
- **Light-mode first** with **Honey Linen** default + 4 brand palettes (`Matcha Sage`, `Terracotta`, `Cobalt Ink`, `Plum Dusk`) **plus optional Dynamic Material You toggle** (Android 12+, `dynamicColor = false` default preserved per `AGENTS.md`).
- **Tactile color & gradient restraint:** Soft, low-chroma atmospheric radial/linear gradients anchored to the active palette & attendance health state (hero surface, onboarding backdrop, splash canvas, mini widget) — never loud neon or low-contrast glass.
- **Selective 3D — *Campus Orbit*:** One lightweight `CustomPainter` + `Matrix4` perspective hero on Dashboard (tilts subtly on drag/touch, renders real present/goal orbital rings with crisp specular highlight, honors reduced-motion static fallback, wrapped in `RepaintBoundary`). Zero 3D clutter on inner list screens.
- **Haptic language:** Shared `LloydHaptics` helper (`selection`, `tap`, `confirm`, `warning`) gated by a user toggle in `/appearance`.
- **Clean typography:** Keep `SchibstedGrotesk` (`400–800`) with `tabularFigures()` on all numbers, percentages, dates, and `₹` amounts.
- **Minimal Widget:** Brand-new `2×2` / `3×1` translucent-gradient capsule (`%` + micro status dot / razor goal bar + single refresh tap). Zero extra headers, badges, or cluttered banners.
