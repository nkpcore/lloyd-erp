# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

## Users
College students at Lloyd College using their Android phones daily (between classes, in hallways, in bright daylight and at night) to check real-time attendance status, daily class marks, upcoming thresholds, fee receipts, and course syllabus.

## Product Purpose
Replace the slow, hard-to-read campus ERP web portal with a fast, offline-capable native Android companion that shows verified attendance percentages, daily logs, fee receipts, syllabus PDFs, customizable home-screen widgets, and quiet same-day attendance notifications — with zero waiting and zero guesswork about how many classes can be skipped or must be attended.

## Positioning
- Strict zero-hardcoding and BOLA-locked identity: every number, photo, fee receipt, and lecture log comes directly from the authenticated student's ERP session and encrypted local storage.
- Pure integer reconciliation engine that compares monthly totals against class-level logs with customizable `0%–100%` attendance goals, progressive recovery milestones, and relatable meme reactions per goal tier.
- Light-first, fast cold boot with optional biometric app lock and a home-screen widget customizable by layout and surface.

## Operating Context
- Brief, high-frequency glances (5–15 seconds) before walking into a 9 AM lecture or checking whether faculty marked attendance.
- Unreliable campus mobile data / NAT: local Drift SQLite cache renders immediately while sync runs in the background roughly every 60 minutes via WorkManager.
- Paired surfaces in the same repository: Student PWA (`web-src/` → `web/`), admin console (`web/admin/`), fleet API (`api/`), and legacy Kotlin archive (`legacy-kotlin-v1`).

## Capabilities and Constraints
- **Core features:** Attendance dashboard & per-subject breakdown, month heatmap calendar & cross-semester search, latest attendance stream with status filters (`All`, `Present`, `Absent`, `Other`), `0%–100%` Attendance Goal Studio with meme shuffle, Bunk & Recovery Simulator, AKTU CSE 2026–27 Syllabus JSON & PDF viewer, Fee Receipts & Payments with sanitized print, Report Export (text + formula-safe CSV), Feedback submission, Customizable Android Home Widget + Widget Studio, Biometric App Lock, and quiet Present/Absent notification channels.
- **Zero hardcoding (`AGENTS.md` §1–4):** Never hardcode mock identities, sections, scores, or credentials. Developer attribution is strictly isolated to the static Profile footer and never appears in functional views or exports.
- **Privacy guarantee:** ERP passwords are never stored in plain text; tokens live in Android Hardware Keystore (AES-256-GCM).
- **Signing & release constraint:** `flutter_app/android/key.properties` is not yet configured locally; local APK builds use throwaway test-only signing. OTA release asset cap is 45 MB (`arm64-v8a` currently ~31 MB).
- **Notifications:** Direct OS permission caller without intrusive onboarding sheets or test-notification clutter.

## Brand Commitments
- App name: **Lloyd Attendance**.
- Warm brand heritage from `AGENTS.md`: Honey Bronze (`#F6BD60`), Linen (`#F7EDE2`), Cotton Rose (`#F5CAC3`), Muted Teal (`#84A59D`), Light Coral (`#F28482`), with `dynamicColor = false` (no wallpaper-hijacked palettes).
- User-explicit preferences: light-mode first with selectable color palettes (5 options including Honey Linen), crisp high-contrast matte dark mode, floating bottom navigation, custom anti-AI aesthetic that breaks decisively from the old Kotlin app and generic template cards.

## Evidence on Hand
- Flutter Android app: `flutter_app/lib/` (`data/`, `domain/`, `ui/`) and `flutter_app/android/`.
- Golden math/change-detection test vectors: `tests/golden/attendance_math_vectors.json`.
- Bundled syllabus data & PDF: `flutter_app/assets/aktu_cse_syllabus_2026_27.json` and `flutter_app/assets/aktu_syllabus_2026_27.pdf`.
- Live unit/widget test suite: 68 passing tests in `flutter_app/test/`.
- *Absences not to fabricate:* No real screenshots from a physical Android device or emulator were captured in this session yet (`adb` device check not run).

## Product Principles
1. **Glance before tap:** Show exact status, percentage, and skip/attend decision within the first second without opening sub-screens.
2. **Offline truth:** Render cached data immediately; never invent fallback numbers or identities.
3. **Calm honesty:** Notify quietly for new same-day marks; surface discrepancies clearly without alarmist banners.
4. **Owned personality:** Custom goal tiers (`0%–100%`) carry genuine student humor instead of sterile corporate copy.
5. **Restrained craft:** Intentional typography, native Android controls, and generous negative space over decorative card soup.

## Accessibility & Inclusion
- Minimum `48×48 dp` touch targets and `sp`-scaled typography respecting system font size.
- Tabular numerals (`FontFeature.tabularFigures()`) for all percentages, class ratios, and rupee amounts.
- Contrast ≥4.5:1 for body text and ≥3:1 for large display figures across every light and dark palette.
- Respect Android Remove Animations / reduced-motion preference on all transitions and progress gauges.
