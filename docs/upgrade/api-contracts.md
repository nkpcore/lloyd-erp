# API Contracts — Verified vs Unverified ERP Endpoints

Base URL: `https://erp.lloydcollege.in/api`  
Rule (`AGENTS.md` §1 & `Untitled-1.md` §1): **Never invent endpoints or response properties.**

## 1. Currently Integrated & Verified Student Endpoints (11)
| # | Method | Path | Purpose | Key Verified Fields |
|---|---|---|---|---|
| 1 | `POST` | `/auth/login` | Student login | `data.access_token`, `data.refresh_token`, `data.profile_id`, `data.user` (may be `null` — top-level `name`, `roll_no`, `photo_url` supported) |
| 2 | `POST` | `/auth/refresh` | Token rotation (cross-isolate locked) | `data.access_token`, `data.refresh_token` |
| 3 | `GET` | `/student/me/monthly-attendance` | Monthly aggregates (ETag/304) | `data.months[]` (`year`, `month_number`, `month_label`, `present`, `total`, `percentage`), `student_id`, `student_name`, `photo_url` |
| 4 | `GET` | `/student/me/weekly-attendance` | Weekly timetable & periods | `data.days[].periods[]` (`routine_id`, `subject_id`, `subject_name`, `start_time`, `end_time`, `room_no`, `status`, **`teacher_name`**) |
| 5 | `GET` | `/attendance/student` | Paginated class ledger (BOLA-locked to `student_id`) | `data[]` (`id`, `subject_id`, `subject_name`, **`created_by_name`/`teacher_name`/`faculty_name`**, `class_lecture`, `status`, `attendance_date`, `created_at`, `roll_no`), `meta` (optional) |
| 6 | `GET` | `/profile/me` | Student dossier & photo | `data.profile` (`id`, `name`, `email`, `phone`, `gender`, `blood_group`, `dob`, `photo_url` + alternates), `data.academic` (`class_name`, `semester_name`, `section_name`, `roll_no`, `registration_no`, `branch`, `class_id`, `section_id`), `data.role` |
| 7 | `GET` | `/dashboard` | Profile fallback | `data.dashboard.profile` |
| 8 | `GET` | `/academic/internet-resources` | Campus Wi-Fi credentials (exact identity match only) | `username`, `password`, `student_id`, `user_id`/`admission_no` |
| 9 | `GET` | `/account/payments/self/transactions` | Payment history (17 amount alternates) | `id`, `order_id`, `tx_amount`/`net_amount`/etc., `status`, `mode`, `receipt_no`, date → IST |
| 10 | `GET` | `/account/payments/self/fee-receipts` | Official fee receipts (17 amount alternates) | `paid_log_id`, `receipt_no`, amount, `fee_head`, `academic_year`, `semester`, `remarks`, date → IST |
| 11 | `GET` | `/account/receipts/paid-log/{paidLogId}/print` | PDF bytes or sanitized HTML receipt | PDF magic bytes or JSON/HTML sanitized via `package:html` allowlist |

## 2. Teacher Photos & Details — Investigation Findings
- **What verified student endpoints return today:** **Name string only** (`created_by_name` / `teacher_name` / `faculty_name`). Zero photo URLs, emails, phone numbers, departments, or designations exist in `/attendance/student` or `/student/me/weekly-attendance`.
- **Candidate routes found in `legacy-kotlin-v1:LLOYD_ERP_ALL_ROUTES.md` (NOT yet verified with a student role-4 JWT):**
  | Method | Path | Documented Description | Likely Student Access |
  |---|---|---|---|
  | `GET` | `/api/teacher/list` | Paginated list of teachers | **Unverified** — test safely with student token (`200` vs `403`) |
  | `GET` | `/api/student/me/mini-project/teachers` | Available mini-project teachers for student's school | **Best student-scoped candidate** — unverified schema |
  | `GET` | `/api/academic/subject-allocated` | List subject allocations | **Unverified** — may map `subject_id` ↔ teacher |
  | `GET` | `/api/teacher/departments` | List departments | Likely staff/admin-only |
  | `GET` | `/api/teacher/manage/{teacher_id}` | Single teacher detail | Likely admin-only (do not bypass `403`) |
- **Action rule:** Do **not** wire speculative field parsing or fabricate teacher photos. Only add teacher-detail enrichment after testing those read-only endpoints with a real student token (or if the user pastes sanitized sample JSON responses).

## 3. Profile Editing Scope (Confirmed Decision)
- Although `legacy-kotlin-v1:LLOYD_ERP_ALL_ROUTES.md` lists `PUT /api/profile/me`, the user explicitly decided: **"edits only stay on the app."**
- **Contract:** Keep `erp.lloydcollege.in` strictly **read-only**. Local Profile edits (display name override, nickname/tagline, section/roll display notes, local photo pick if added, emergency/contact note) persist in Drift `app_metadata` / local app storage and never mutate ERP data.

## 4. Fleet Backend Endpoints (`https://lloyd-erp-sand.vercel.app`)
- `GET /api/config` — Fleet config (`min_version_code`, `latest_version_name`, `maintenance_mode`, `broadcast_notice`, `download_url`, `sha256`, `notifications_enabled`).
- `POST /api/access-check` — Non-enumerating device/student ban check.
- `GET /api/ota?current_version=...` — Dynamic GitHub Release APK resolution + SHA-256 (fallback to GitHub Releases API).
- `POST /api/telemetry` — Best-effort version telemetry.
- `POST /api/feedback` — Student bug/feature feedback submission.
