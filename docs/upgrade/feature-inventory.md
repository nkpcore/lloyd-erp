# Feature Inventory — Lloyd ERP Flutter (`2.0.0+1077`)

Every route, feature, and service that MUST be preserved during the *Lloyd Campus Pulse* hybrid upgrade.

## Routes (`lib/ui/core/router/app_router.dart`)
| Route | Screen | Core Functionality | Status |
|---|---|---|---|
| `/splash` | Inline `Scaffold` | Cold-boot loading gate | Needs immersive redesign (no circular spinner) |
| `/login` | `LoginView` | ERP login, password toggle, opt-in biometric credential save, biometric sign-in | Working — add onboarding entry for new users |
| `/lock` | `AppLockView` | Auto-triggered biometric app lock with cancel/resume handling | Working |
| `/lockout` | `AccessLockoutView` | Fleet maintenance, ban, and mandatory update gate | Working |
| `/dashboard` | `DashboardView` | Overall %, advice, recovery milestones, stats, sort toggle, subject list, pull-to-refresh, quick actions sheet, direct OS notification permission trigger | Working — upgrade hero to **3D Campus Orbit** + soft gradient depth |
| `/calendar` | `CalendarView` | Month heatmap, day timeline, deep-link jump (`date`, `recordId`), cross-semester search & status filters | Working |
| `/services` | `ServicesHubView` | Directory to Calendar, Latest, Syllabus JSON, Syllabus PDF, Widget Studio, Simulator, Fee Receipts, Feedback | Working |
| `/profile` | `ProfileView` | Student portrait photo, Academic & Personal dossier, `0–100%` goal controls, Appearance selector, Biometrics, Attendance alerts toggle, Share/CSV export, Widget Studio, Update check, Sign out, static footer attribution | Working — **remove memes**, **move Appearance to `/appearance`**, **add top-left local Edit icon** |
| `/latest` | `LatestAttendanceView` | Chronological stream with search, `All`/`Present`/`Absent`/`Other` filters, clear/reset | Working |
| `/subject` | `SubjectDetailView` | Per-subject breakdown, threshold columns (`0–100%` aware), inline what-if sliders, syllabus PDF shortcut, class ledger | Working |
| `/simulation` | `SimulationView` | Interactive future-class simulator with target chips (`0–100%` aware) and advice | Working |
| `/syllabus` | `SyllabusBrowserView` | Search & semester filter over bundled AKTU CSE 2026–27 JSON | Working |
| `/syllabus/detail` | `SyllabusDetailView` | Units, topics, outcomes, PDF page jump | Working |
| `/syllabus/pdf` | `SyllabusPdfViewerView` | Native `pdfrx` viewer with TOC & share | Working |
| `/receipts` | `FeeReceiptsView` | Receipts & Payments tabs, `₹` totals, IST timestamps, sanitized HTML/PDF print | Working |
| `/feedback` | `FeedbackView` | Category-tagged feedback POST to fleet backend with receipt ref | Working |
| `/widget-studio` | `WidgetStudioView` | Live preview + layout/surface customization + pin-to-home | Working — **rebuild widget & studio from scratch** as minimal `2×2` / `3×1` glass-gradient capsule |

## Proposed New Routes (User-Requested Only)
| Route | Screen | Justification |
|---|---|---|
| `/appearance` | `AppearanceView` | Explicitly requested: *"shit apperance to different page"* (houses Light/Dark/System, **Dynamic Material You toggle**, 5 brand palettes, motion/haptic preferences). |
| `/onboarding` | `NewUserOnboardingView` | Explicitly requested: *"create screens for new users"* (clean 3-step paged intro + direct OS notification prompt + optional goal setup before first login/home). |

## Background & Platform Capabilities
- WorkManager periodic sync (~60 min, `lloyd_attendance_periodic_sync`, cancelled on `authExpired` / ban / sign-out).
- 3-channel local notification service (`Present marks` quiet, `Absent marks` high priority, `Attendance summary` grouped low priority).
- Android home widget (`AttendanceWidgetProvider.kt` + unexported signature-protected `AttendanceWidgetRefreshReceiver.kt`).
- Cross-isolate token refresh mutex (`packages/lloyd_auth_lock`).
- Legacy Kotlin v1 migration (`LegacyMigrationChannel.kt` + `legacy_migration_service.dart`).
- Verified OTA installer (`OtaInstallerChannel.kt` + `OtaUrlValidator.kt`, SHA-256 + redirect allowlist + single-flight).
- Report exports (plain text + CSV formula-injection neutralized, zero developer branding).
