# Lloyd ERP v2.0.0 — Architecture

## Overview

Lloyd ERP v2.0.0 is a multi-surface student attendance companion unified around a single **Material 3 Expressive** warm token system (`Honey Bronze #F6BD60`, `Linen #F7EDE2`, `Cotton Rose #F5CAC3`, `Muted Teal #84A59D`, `Light Coral #F28482`) and a shared golden math contract (`tests/golden/attendance_math_vectors.json`).

## Mobile (`flutter_app/`)

Layered MVVM + Repository architecture:

- **`lib/domain/`** — Pure Dart immutable models & use cases (`AttendanceCalculator`, `BunkAdvisor`, `SimulationEngine`, `AttendanceChangeDetector`, `AttendanceReconciler`). Zero plugin or UI imports.
- **`lib/data/database/`** — Drift SQLite (`lloyd_attendance_v2`) running in **WAL mode** with `busy_timeout = 5000` and `shareAcrossIsolates: true`. Houses `attendance_logs`, `monthly_stats`, `weekly_periods`, FIFO-evicted `seen_attendance_ids` (10k cap ordered by `recorded_at_ms`), `notification_events` (50 cap), and `app_metadata`.
- **`lib/data/services/`** — Stateless boundary wrappers:
  - `ErpApiService` (Dio, strictly the **11 live ERP endpoints**, ETag `304`, client-side BOLA checks, exact-match Wi-Fi credentials, non-network parse errors preserve tokens).
  - `AuthLockService` (delegates to Android Kotlin `Mutex` channel `com.lloyd.attendance/auth_lock` to prevent concurrent UI vs. `WorkManager` refresh-token rotation races).
  - `SecureVaultService` (`flutter_secure_storage` v11 custom ciphers via `storageNamespace: 'lloyd_v2_secure_vault'`; recovers gracefully from Keystore corruption while preserving `device_id`).
  - `LegacyMigrationService` (one-time crash-safe bridge from Kotlin v1.0.x `SharedPreferences` + Keystore; prioritizes `telemetry_device_uuid` for ban continuity; wipes plaintext prefs only after verified writes).
  - `FleetApiService` & `OtaPlatformService` (prefers cached `/api/ota`, falls back to GitHub Releases with `digest`/`.sha256`, enforces mandatory SHA-256 + parsed HTTPS allowlist + dynamic signer cert pinning).
  - `SyllabusAssetService` (`pdfrx` native PDF viewer, null-safe JSON parsing, atomic `cache/syllabus/` extraction).
  - `ReceiptPrintService` (direct PDF streaming via `printing`, HTML sanitization + 15s timeout).
  - `NotificationService` & `BackgroundSyncService` (`lloyd_attendance_periodic_sync`, 60 min / 15 min flex, `cancelByUniqueName` only, private visibility, deep-link into `/calendar`).
  - `WidgetSyncService` (`home_widget` snapshot pushed to `AttendanceWidgetProvider`).
- **`lib/ui/`** — Riverpod + `go_router` (`StatefulShellRoute.indexedStack`, 4 tabs: `Dashboard`, `Calendar`, `Services`, `Profile`). Standalone Daily Logs page is replaced by `CalendarView` (month heatmap + timeline + cross-semester search/filter sheet). Dashboard 3-dot dropdown is replaced by `QuickActionsSheet`.

## Native Android Host (`flutter_app/android/`)

- Preserves `applicationId = "com.lloyd.attendance"` and `release.jks` (signing passwords injected via env vars or untracked `key.properties`).
- `file_paths.xml` exposes only `cache/updates/` and `cache/syllabus/`.
- `data_extraction_rules.xml` blocks cloud backup & device transfer alongside `android:allowBackup="false"`.
- `AttendanceWidgetProvider` is exported strictly for `APPWIDGET_UPDATE`; manual refresh runs through unexported signature-protected `AttendanceWidgetRefreshReceiver`.
- Legacy Kotlin/Compose app is archived on local branch `legacy-kotlin-v1`.

## Web & Backend Surfaces

- **`web-src/` → `web/`**: Vite + TypeScript Student PWA (`/`, SPA fallback for `/calendar`, `/simulator`, `/profile`) and live `/download` APK landing page backed by `/api/ota`.
- **`web/admin/` (`/admin`)**: Fleet admin console with light/dark warm M3 toggle and delegated event listeners (zero inline `onclick=` handlers).
- **`api/*.js` & `server.js`**: Vercel serverless API + local server. Atomic ban mutations use Redis Sets (`SADD`/`SREM`) mirrored into `lloyd_fleet_config`. `ADMIN_PASSWORD` is mandatory in production (`VERCEL` or `NODE_ENV=production`).
- **`LloydWidget.scriptable.js`**: Keychain-only interactive sign-in, `/auth/refresh` support, real HTTP `401` handling, dynamic light/dark warm M3 palette.
