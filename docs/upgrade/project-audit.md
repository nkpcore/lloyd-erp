# Project Audit — Lloyd ERP Flutter (`flutter_app/`)

**Date:** 2026-12-27  
**Mode:** Read-only Phase 1 Audit (`Untitled-1.md` §2) — no app source code modified.

## 1. Environment & Toolchain (`flutter doctor -v`)
- **Flutter:** `3.50.4` (channel `stable`, framework `fd84ba6db8`, `2026-12-18`)
- **Dart:** `3.14.4`
- **DevTools:** `2.61.0`
- **Host OS:** Windows 11 (`26H2`, `en-IN`)
- **Android SDK:** `37.0.0` (`C:\Users\nikhil\AppData\Local\Android\sdk`), **JDK 17** locally (CI uses JDK 21 for AGP 9.3.1 Lint).
- **Doctor warnings:**
  - `cmdline-tools` component missing in Android SDK.
  - Android license status unknown (`flutter doctor --android-licenses`).
  - No physical Android device or emulator currently connected (`adb devices` empty).
- **Other toolchains:** Visual Studio 2026 (`18.9.1`), Chrome `159`, Edge `159`.

## 2. Project Structure & Architecture
- **Package:** `lloyd_attendance` (`version: 2.0.0+1077`, SDK constraint `^3.14.4`).
- **Pattern:** Feature-first layered MVVM + Repository (`lib/domain/`, `lib/data/`, `lib/ui/`).
  - `lib/domain/models/`: `attendance_models.dart` (sealed `AttendancePercentage`, `AttendanceHealth`, `AttendanceRecord`, `MonthlySummary`, `WeeklyPeriod`, `SubjectAttendance`, `OverallAttendance`, `DayCalendarSummary`, `MarkedAttendanceEvent`, `ReconciliationReport`, `UserProfileInfo`, `InternetCredentials`).
  - `lib/domain/use_cases/`: `attendance_calculator.dart`, `attendance_change_detector.dart`, `attendance_reconciler.dart`, `bunk_advisor.dart`, `simulation_engine.dart`.
  - `lib/data/database/`: Drift SQLite (`app_database.dart`, `tables.dart`, `app_database.g.dart`), schema v1, WAL mode, `shareAcrossIsolates: true`.
  - `lib/data/repositories/`: `attendance_repository.dart`, `auth_repository.dart`.
  - `lib/data/services/`: 12 focused services (`erp_api_service.dart`, `fleet_api_service.dart`, `secure_vault_service.dart`, `auth_lock_service.dart`, `background_sync_service.dart`, `notification_service.dart`, `widget_sync_service.dart`, `legacy_migration_service.dart`, `ota_platform_service.dart`, `receipt_print_service.dart`, `report_export_service.dart`, `syllabus_asset_service.dart`).
  - `lib/ui/core/`: `providers.dart`, `router/app_router.dart`, `theme/lloyd_theme.dart`, `widgets/shared_widgets.dart`.
  - `lib/ui/features/`: `auth`, `calendar`, `dashboard`, `feedback`, `latest`, `lock`, `profile`, `receipts`, `services`, `simulation`, `subject`, `syllabus`, `widget_studio`.
- **Native plugin:** Local `packages/lloyd_auth_lock` (`AuthLockPlugin.kt`) providing cross-isolate refresh mutex between `MainActivity` and WorkManager.
- **State management:** `flutter_riverpod: ^3.5.0` (`NotifierProvider`, `StreamProvider`, `FutureProvider`). Retained as-is.
- **Routing:** `go_router: ^18.2.1` (`StatefulShellRoute.indexedStack` with 4 primary branches: `/dashboard`, `/calendar`, `/services`, `/profile`, plus modal/detail routes). Retained as-is.
- **Storage & Security:**
  - `flutter_secure_storage: ^11.2.0` (`lloyd_v2_auth_vault`, AES-256-GCM Keystore) for auth tokens, verified `student_id`, username, optional biometric password.
  - `shared_preferences: ^2.5.6` for non-secret continuity flags (`lloyd_canonical_device_id`, `lloyd_app_lock_enabled`, `lloyd_bio_login_enabled`).
  - Drift SQLite (`lloyd_attendance_v2`) for cached attendance, monthly stats, weekly periods, seen IDs, notification events, and metadata (`theme_mode`, `app_palette`, `target_attendance_goal`).

## 3. Baseline Diagnostics
- **`flutter analyze --no-fatal-infos`:** **0 errors, 0 warnings**, 1 `info` (`deprecated_member_use` on `convertHtml` in `lib/data/services/receipt_print_service.dart:80:33`).
- **`flutter test`:** **69/69 passed** (4s).
- **Last verified `arm64-v8a` release APK:** `31.31 MB` (`32,836,098` bytes, `zipalign -c -P 16 4` exit `0`, throwaway test-only keystore).
- **`flutter pub outdated`:**
  - Direct: `cupertino_icons` `1.0.9` → `2.0.0` available (constrained).
  - Transitive upgradable in lockfile: `archive` (`4.8.0` → `4.8.3`), `image` (`4.14.0` → `4.15.1`), `vector_math` (`2.4.3` → `2.4.4`).
  - `dev_dependencies`: all up to date.

## 4. Known Technical & Architectural Issues
1. **Splash screen:** `/splash` in `lib/ui/core/router/app_router.dart:77` renders a bare `CircularProgressIndicator()` instead of a branded immersive loading screen.
2. **Release signing:** `flutter_app/android/key.properties` is absent locally; real OTA releases require it.
3. **KGP warnings:** `app`, `home_widget`, and `lloyd_auth_lock` still apply Kotlin Gradle Plugin rather than AGP 9 Built-in Kotlin.
4. **Lint JDK mismatch:** Local JDK 17 cannot run AGP 9.3.1 `:app:lintDebug` (CI runs JDK 21).
5. **No Dynamic Color package yet:** `dynamic_color` is not in `pubspec.yaml` (needed for the approved **Hybrid** Dynamic Material You toggle).
6. **Scrollbars & edge-to-edge padding:** Several `ListView`s omit `Scrollbar` and use hardcoded `bottom: 118` rather than `MediaQuery.viewPaddingOf(context).bottom` helper (flagged by `flutter-ui-essentials`).
7. **On-device verification gap:** No connected device/emulator for visual screenshots or `font_scale 1.3` / dark-mode inspection.
8. **Teacher photo/detail gap:** Verified student ERP endpoints return only faculty names, not photos or contact details.
9. **Local Profile edit gap:** No edit icon or local display-override storage exists yet on `ProfileView`.
