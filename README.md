# Lloyd ERP — Attendance Companion (v2.0.0)

Multi-surface student attendance companion for Lloyd College (`erp.lloydcollege.in`), unified on the warm **Material 3 Expressive** palette (Honey Bronze `#F6BD60`, Linen `#F7EDE2`, Cotton Rose `#F5CAC3`, Muted Teal `#84A59D`, Light Coral `#F28482`) with full light and dark themes.

## Surfaces

- **Mobile App (`flutter_app/`)** — Built with **Flutter 3.50.4 / Dart 3.14.4** (Android + iOS runner scaffold; Windows builds Android only, iOS requires macOS/Xcode).
  - Riverpod + `go_router` + Drift (SQLite WAL) + Dio + `flutter_secure_storage` v11 + `local_auth` + `pdfrx` + `printing` + `workmanager` + `home_widget`.
  - **4 tabs**: `Dashboard`, `Calendar` (replaces standalone Daily Logs with month heatmap, timeline, and cross-semester search/filter sheet), `Services`, `Profile`.
  - Dashboard uses an M3 Expressive **Quick Actions** bottom sheet (no 3-dot dropdown).
  - Thin native Kotlin host in `flutter_app/android/` handles the AppWidget, one-time legacy Keystore migration bridge (`com.lloyd.attendance/legacy_migration`), cross-isolate refresh-token mutex (`com.lloyd.attendance/auth_lock`), and hardened OTA installer (`com.lloyd.attendance/ota`).
  - Legacy Kotlin/Compose app is archived on local branch `legacy-kotlin-v1`.
- **Student PWA (`web-src/` → `web/`)** — Clean **Vite + TypeScript** source served at `/` (with SPA fallback for `/calendar`, `/simulator`, `/profile`).
- **APK Download Page (`/download`)** — Live release metadata, direct GitHub Releases link, and SHA-256 copy button powered by `/api/ota` (zero stale static APKs).
- **Web Admin Portal (`web/admin/`, `/admin`)** — Fleet telemetry, device/account revocation (atomic Redis Sets on Upstash REST & TCP Redis), governance config, feedback panel (delegated click handlers), and light/dark theme toggle.
- **Fleet Backend (`api/*.js` & `server.js`)** — Serverless API + local governance server. `ADMIN_PASSWORD` is required in production (dev fallback disabled when `VERCEL` or `NODE_ENV=production`).
- **iOS Scriptable Widget (`LloydWidget.scriptable.js`)** — Interactive Keychain-only sign-in (zero hardcoded passwords), refresh-token flow, and dynamic light/dark M3 colors.

## Security & Zero Hardcoding

- Zero mock student IDs, names, sections, or hardcoded passwords.
- Academic exports (text/CSV/receipt print) contain zero developer attribution.
- Strict client-side BOLA checks on `/attendance/student` and exact-match identity checks on `/academic/internet-resources`.
- Mandatory SHA-256 checksum + dynamic signing-cert pinning + strict parsed HTTPS URL allowlist for OTA updates.
- `file_paths.xml` restricted strictly to `cache/updates/` and `cache/syllabus/`; `data_extraction_rules.xml` blocks cloud backup/device transfer.
- Release signing credentials come exclusively from `RELEASE_KEYSTORE_*` env vars or untracked `flutter_app/android/key.properties` (see `flutter_app/android/key.properties.example`).

## Development & Verification

```bash
# Shared Backend & Golden Vector Tests
npm test
node --check server.js LloydWidget.scriptable.js web/admin/app.js api/*.js api/lib/*.js
python -m pytest tests/test_attendance_authorization.py

# Student PWA & /download Page
cd web-src
npm ci && npm run typecheck && npm test && npm run build

# Flutter App
cd flutter_app
flutter pub get
dart run build_runner build
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64

# Android Native Host Unit Tests & Lint
cd flutter_app/android
./gradlew testDebugUnitTest lintDebug
```

---

**Crafted by Nikhil Pandey** · License: MIT
