# Design System — Lloyd Attendance (Pocket Timetable)

## Aesthetic Direction
**Pocket Timetable** (`seed:56e96cfaf4d894ef`) — an anti-AI, unboxed civic-editorial operating screen inspired by pocket railway timetables and uncoated ledger stationery.
- **No card soup:** Primary views (Dashboard, Services, Login, Calendar, Fee Receipts, Latest, Profile, Subject Detail, Simulator) render directly on the tinted ground separated by crisp full-width hairline dividers (`outlineVariant`).
- **No pastel icon squares or eyebrow labels:** Typography stands directly on the ground; color is quarantined strictly for live attendance states, goal ticks, and interactive selections.
- **Reversed anchor plate:** One solid-ink primary button (`onSurface` background, `surface` label) anchors each screen's main action.
- **Signature move — The Threshold Rail:** Every attendance metric renders against a flat horizontal bar notched by a crisp vertical goal-marker pin at the student's exact `0%–100%` target, aligned down the entire subject ledger so every course can be scanned in one glance.

## Typography
- **Primary & display typeface:** `SchibstedGrotesk` (bundled static TTFs: 400, 500, 600, 700, 800 in `flutter_app/assets/fonts/`).
- **Scale & alignment:**
  - `displayLarge`: `56sp` / `w800` / `-2.2` tracking / `tabularFigures` (hero percentage)
  - `displaySmall`: `36sp` / `w800` / `-1.3` tracking / `tabularFigures` (totals & goal numeral)
  - `headlineMedium`: `27sp` / `w800` / `-0.7` tracking
  - `titleLarge`: `18sp` / `w700` / `-0.25` tracking
  - `titleMedium`: `15.5sp` / `w600`
  - `bodyMedium`: `13.5sp` / `1.4` line height
  - `labelSmall`: `11.5sp` / `w600`
- All percentages, class ratios, dates, and rupee figures enforce `FontFeature.tabularFigures()`.

## Color Palettes (Light-First, `dynamicColor = false`)
Default mode is **Light** (`ThemeMode.light`). Every palette ships a matched **matte dark scheme** built on `Typography.material2021().white`.

| Palette | Primary Swatch | Accent Swatch | Light Ground | Dark Ground |
|---|---|---|---|---|
| **Honey Linen** *(default)* | `#49766C` | `#F6BD60` | `#FBF7F2` | `#121110` |
| **Matcha Sage** | `#3E6B4F` | `#A8C5A0` | `#F7F8F4` | `#101311` |
| **Terracotta** | `#9C4A34` | `#E6A57E` | `#FCF7F4` | `#141110` |
| **Cobalt Ink** | `#2B4E8C` | `#9CB6E8` | `#F7F8FB` | `#101216` |
| **Plum Dusk** | `#6B4E71` | `#D5BDD9` | `#FAF7FA` | `#121014` |

Semantic attendance tokens (`AttendanceSemanticColors`):
- **Healthy:** `#1F6F60` light / `#7FD1B9` dark
- **Borderline:** `#B45309` light / `#F2C16D` dark
- **Critical:** `#C13535` light / `#F2928E` dark
- **Unrecorded:** `#676E78` light / `#A7A29A` dark

## Surfaces, Shape & Motion
- **Buttons:** `14dp` radius, zero elevation, solid-ink `FilledButton` / hairline `OutlinedButton`.
- **Inputs:** `12dp` radius, `surfaceContainerLow` fill with `outlineVariant` border, `onSurface` focus stroke.
- **Navigation:** Floating translucent glass-pill capsule dock with sliding `AnimatedPositioned` indicator (`easeOutCubic`, `280ms`, `HapticFeedback.selectionClick()`), honoring `MediaQuery.maybeDisableAnimationsOf`.
- **Home Widget (Android):** Editorial desk layout with Canvas-drawn goal-notched ring or notched track bar, 3 modes (`Goal Ring`, `Track Bar`, `Quiet`), and 6 surfaces (`Paper`, `Matcha`, `Cobalt`, `Clay`, `Espresso`, `Pine`). Zero default eyebrow labels.
