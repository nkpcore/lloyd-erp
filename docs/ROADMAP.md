# Lloyd ERP Engineering Roadmap

## v1.0.x (Archived)
- Legacy Kotlin + Jetpack Compose Android app (`v1.0.47`, `versionCode` 77) is preserved locally on branch `legacy-kotlin-v1` (commit `05e6b19`).

## v2.0.0 (Implemented Locally — Pending Release Signing & On-Device Cutover)

### Completed Across Surfaces
- **Flutter Mobile (`flutter_app/`, Flutter 3.50.4 / Dart 3.14.4)**:
  - Layered UI/Domain/Data architecture using Riverpod 3.5, `go_router` 18.2, Drift 2.36 (SQLite WAL), Dio 5.11, `flutter_secure_storage` 11.2, `local_auth` 3.0, `pdfrx` 3.9, `printing` 6.0, `workmanager` 0.10, `home_widget` 0.11, `flutter_local_notifications` 23.2.
  - 4-tab navigation (`Dashboard`, `Calendar`, `Services`, `Profile`) replacing standalone Daily Logs with `CalendarView` and Dashboard dropdown with `QuickActionsSheet`.
  - M3 Expressive warm palette (`#F6BD60`, `#F7EDE2`, `#F5CAC3`, `#84A59D`, `#F28482`) with `dynamicColor = false` across light & dark themes.
  - Shared golden math vectors (`tests/golden/attendance_math_vectors.json`) passing in both Dart and PWA test suites.
  - Local `lloyd_auth_lock` FlutterPlugin sharing the Kotlin refresh-token mutex across both `MainActivity` and headless WorkManager engines, replying on `Dispatchers.Main`.
  - Hardened Keystore/SharedPreferences split so Keystore resets cannot rotate `canonical_device_id` or bypass App Lock.
  - DOM allowlist HTML sanitizer (`package:html`) for fee receipts, pre-connect redirect-validated OTA installer, and non-enumerating `/api/access-check` ban enforcement.
- **Student PWA (`web-src/` → `web/`) & `/download`**:
  - Vite + TypeScript source outputting `/` and `/download` with strict Service Worker bypasses, CSV formula neutralization, cross-tab `navigator.locks` token refresh, and zero stale static APKs.
- **Web Admin (`web/admin/`)**:
  - Warm M3 light/dark toggle, zero inline `onclick=` handlers, CSV formula neutralization, strict selected-origin auth header scoping (no cross-origin fallback), and WCAG AA contrast fixes.
- **Fleet Backend (`api/*.js`, `server.js`), `vercel.json`, `LloydWidget.scriptable.js`, CI (`.github/workflows/android-build.yml`)**:
  - Fail-closed admin auth (`ALLOW_DEV_DEFAULT_PASSWORD=1` opt-in for local dev only).
  - Single authoritative persistence store in `api/lib/db.js`, atomic Redis Set bans (`SADD`/`SREM`), and shared `api/lib/ota-utils.js` validation.
  - SHA-pinned GitHub Actions with JDK 21 for AGP 9.3.1 Lint & Robolectric, prerelease-aware release publishing, and `< 45 MB` APK gate.

### Remaining Before Public Release & Legacy Cutover
1. Supply release signing credentials (`flutter_app/android/key.properties` or `RELEASE_KEYSTORE_*` env vars) and build/verify the signed `arm64-v8a` release APK (`< 45 MB`, 16 KB page-size alignment).
2. Run `:app:lintDebug` on JDK 21 (locally only JDK 17 is installed; CI is configured for JDK 21).
3. Perform on-device Android in-place upgrade test (`v1.0.47` → `v2.0.0`, verifying `telemetry_device_uuid` migration, App Lock, Widget refresh, WorkManager sync, and OTA rollback safety).
4. Build and test iOS target on macOS/Xcode when ready.
5. Delete legacy top-level `android/` directory from `main` after steps 1–3 pass (preserved on `legacy-kotlin-v1`).
