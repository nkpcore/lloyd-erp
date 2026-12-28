import type { AttendanceRecord } from '../domain/attendance';

export const ERP_API_BASE = 'https://erp.lloydcollege.in/api';

const TOKEN_ACCESS_KEY = 'lloyd_pwa_access_token';
const TOKEN_REFRESH_KEY = 'lloyd_pwa_refresh_token';
const STUDENT_ID_KEY = 'lloyd_pwa_student_id';
const DEVICE_ID_KEY = 'lloyd_pwa_device_id';
const PERSIST_KEY = 'lloyd_pwa_persist';

export interface PwaMonthlySummary {
  year: number;
  monthNumber: number;
  monthLabel: string;
  present: number;
  total: number;
  percentage: number;
}

export interface PwaProfile {
  studentId: number;
  name: string;
  admissionNo: string;
  email: string;
  section: string;
  course: string;
  branch: string;
  semester: string;
  rollNo: string;
}

export interface PwaSnapshot {
  profile: PwaProfile;
  months: PwaMonthlySummary[];
  records: AttendanceRecord[];
  isHistoryComplete: boolean;
  fetchedAt: number;
}

function activeStore(): Storage {
  return localStorage.getItem(PERSIST_KEY) === 'true' ? localStorage : sessionStorage;
}

export function getDeviceId(): string {
  let id = localStorage.getItem(DEVICE_ID_KEY);
  if (!id) {
    id = typeof crypto.randomUUID === 'function' ? crypto.randomUUID() : `web-${Date.now()}`;
    localStorage.setItem(DEVICE_ID_KEY, id);
  }
  return id;
}

export function hasSession(): boolean {
  return Boolean(
    sessionStorage.getItem(TOKEN_ACCESS_KEY) ||
      sessionStorage.getItem(TOKEN_REFRESH_KEY) ||
      localStorage.getItem(TOKEN_ACCESS_KEY) ||
      localStorage.getItem(TOKEN_REFRESH_KEY),
  );
}

function readToken(key: string): string | null {
  return sessionStorage.getItem(key) || localStorage.getItem(key);
}

function saveTokens(access: string, refresh: string, studentId: number, persist: boolean): void {
  localStorage.setItem(PERSIST_KEY, persist ? 'true' : 'false');
  const primary = persist ? localStorage : sessionStorage;
  const secondary = persist ? sessionStorage : localStorage;
  secondary.removeItem(TOKEN_ACCESS_KEY);
  secondary.removeItem(TOKEN_REFRESH_KEY);
  secondary.removeItem(STUDENT_ID_KEY);

  primary.setItem(TOKEN_ACCESS_KEY, access);
  if (refresh) primary.setItem(TOKEN_REFRESH_KEY, refresh);
  if (studentId > 0) primary.setItem(STUDENT_ID_KEY, String(studentId));
}

export function clearSession(): void {
  for (const s of [sessionStorage, localStorage]) {
    s.removeItem(TOKEN_ACCESS_KEY);
    s.removeItem(TOKEN_REFRESH_KEY);
    s.removeItem(STUDENT_ID_KEY);
  }
}

type RefreshResult = 'ok' | 'expired' | 'transient';

let refreshInFlight: Promise<RefreshResult> | null = null;

async function doRefresh(failedAccessToken: string | null): Promise<RefreshResult> {
  // Another tab/call may have already rotated tokens while waiting for the lock.
  const currentAccess = readToken(TOKEN_ACCESS_KEY);
  if (failedAccessToken && currentAccess && currentAccess !== failedAccessToken) {
    return 'ok';
  }
  const refresh = readToken(TOKEN_REFRESH_KEY);
  if (!refresh) return 'expired';
  try {
    const resp = await fetch(`${ERP_API_BASE}/auth/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify({ refresh_token: refresh }),
    });
    if (resp.status === 401 || resp.status === 403) {
      clearSession();
      return 'expired';
    }
    if (!resp.ok) return 'transient';
    const json = (await resp.json()) as { data?: { access_token?: string; refresh_token?: string } };
    const access = json?.data?.access_token?.trim() ?? '';
    if (!access) return 'transient';
    const nextRefresh = json?.data?.refresh_token?.trim() ?? refresh;
    const store = activeStore();
    store.setItem(TOKEN_ACCESS_KEY, access);
    store.setItem(TOKEN_REFRESH_KEY, nextRefresh);
    return 'ok';
  } catch {
    return 'transient';
  }
}

async function refreshSession(failedAccessToken: string | null = null): Promise<RefreshResult> {
  if (refreshInFlight) return refreshInFlight;
  const run = async (): Promise<RefreshResult> => {
    if (typeof navigator !== 'undefined' && navigator.locks && typeof navigator.locks.request === 'function') {
      let lockedResult: RefreshResult = 'transient';
      await navigator.locks.request('lloyd_pwa_auth_refresh', async () => {
        lockedResult = await doRefresh(failedAccessToken);
      });
      return lockedResult;
    }
    return doRefresh(failedAccessToken);
  };
  const promise = run().finally(() => {
    refreshInFlight = null;
  });
  refreshInFlight = promise;
  return promise;
}

async function authedGet(path: string, isRetry = false): Promise<Response> {
  let token = readToken(TOKEN_ACCESS_KEY);
  if (!token) {
    const res = await refreshSession(null);
    if (res === 'expired') throw new Error('AUTH_EXPIRED');
    if (res === 'transient') throw new Error('Could not refresh session right now. Please try again.');
    token = readToken(TOKEN_ACCESS_KEY);
  }

  let resp: Response;
  try {
    resp = await fetch(`${ERP_API_BASE}${path}`, {
      headers: {
        Accept: 'application/json',
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
    });
  } catch {
    throw new Error('Could not reach the college ERP API. If your browser blocks cross-origin requests, use the Android app.');
  }

  if (resp.status === 401 && !isRetry) {
    const res = await refreshSession(token);
    if (res === 'ok') return authedGet(path, true);
    if (res === 'expired') throw new Error('AUTH_EXPIRED');
    throw new Error('Session refresh temporarily unavailable. Please retry in a moment.');
  }
  return resp;
}

export async function login(username: string, password: string, keepSignedIn: boolean): Promise<void> {
  let resp: Response;
  try {
    resp = await fetch(`${ERP_API_BASE}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify({
        username: username.trim(),
        password,
        device_id: getDeviceId(),
        app_version: '2.0.0',
        timezone: 'Asia/Kolkata',
        browser_name: 'LloydPWA',
        browser_version: '2.0.0',
        os_name: navigator.platform || 'Web',
        device_type: 'web',
      }),
    });
  } catch {
    throw new Error('Network or browser CORS restriction prevented connecting to the ERP API. Use the Android app at /download if this persists.');
  }

  if (resp.status === 401 || resp.status === 403) {
    throw new Error('Invalid admission number or password.');
  }
  if (!resp.ok) {
    throw new Error(`Sign-in failed (HTTP ${resp.status}).`);
  }

  const json = (await resp.json()) as {
    data?: { access_token?: string; refresh_token?: string; profile_id?: number; user?: { id?: number } };
  };
  const access = json?.data?.access_token?.trim() ?? '';
  const refresh = json?.data?.refresh_token?.trim() ?? '';
  const studentId = Number(json?.data?.profile_id ?? json?.data?.user?.id ?? 0);
  if (!access) throw new Error('ERP login response did not include a session token.');
  saveTokens(access, refresh, studentId, keepSignedIn);
}

export async function fetchSnapshot(): Promise<PwaSnapshot> {
  const monthlyResp = await authedGet('/student/me/monthly-attendance');
  if (!monthlyResp.ok) throw new Error(`Monthly attendance failed (HTTP ${monthlyResp.status}).`);
  const monthlyJson = (await monthlyResp.json()) as {
    data?: {
      student_id?: number;
      student_name?: string;
      months?: Array<Record<string, unknown>>;
    };
  };

  const months: PwaMonthlySummary[] = (monthlyJson.data?.months ?? []).map((m) => {
    const present = Number(m.present ?? 0);
    const total = Number(m.total ?? 0);
    return {
      year: Number(m.year ?? 0),
      monthNumber: Number(m.month_number ?? 0),
      monthLabel: String(m.month_label ?? ''),
      present,
      total,
      percentage: Number(m.percentage ?? (total > 0 ? (present * 100) / total : 0)),
    };
  });

  let studentId = Number(readToken(STUDENT_ID_KEY) ?? 0);
  if (studentId <= 0 && Number(monthlyJson.data?.student_id ?? 0) > 0) {
    studentId = Number(monthlyJson.data?.student_id);
    activeStore().setItem(STUDENT_ID_KEY, String(studentId));
  }

  const profile: PwaProfile = {
    studentId,
    name: String(monthlyJson.data?.student_name ?? ''),
    admissionNo: '',
    email: '',
    section: '',
    course: '',
    branch: '',
    semester: '',
    rollNo: '',
  };

  try {
    const profResp = await authedGet('/profile/me');
    if (profResp.ok) {
      const pJson = (await profResp.json()) as {
        data?: { profile?: Record<string, unknown>; academic?: Record<string, unknown> } & Record<string, unknown>;
      };
      const data = pJson.data ?? {};
      const p = (data.profile ?? data) as Record<string, unknown>;
      const a = (data.academic ?? {}) as Record<string, unknown>;
      profile.name = String(p.name ?? p.student_name ?? profile.name);
      profile.admissionNo = String(p.admission_no ?? p.username ?? '');
      profile.email = String(p.email ?? '');
      profile.section = String(a.section ?? p.section ?? '');
      profile.course = String(a.course ?? p.course ?? '');
      profile.branch = String(a.branch ?? p.branch ?? '');
      profile.semester = String(a.semester ?? p.semester ?? '');
      profile.rollNo = String(a.roll_no ?? p.roll_no ?? '');
      const pid = Number(p.student_id ?? p.id ?? 0);
      if (profile.studentId <= 0 && pid > 0) {
        profile.studentId = pid;
        studentId = pid;
        activeStore().setItem(STUDENT_ID_KEY, String(pid));
      }
    }
  } catch {
    // Profile enrichment is optional.
  }

  const records: AttendanceRecord[] = [];
  let isHistoryComplete = studentId > 0;
  if (studentId > 0) {
    let page = 1;
    let totalPages = 1;
    let sawMissingTotalPagesFullPage = false;
    while (page <= totalPages && page <= 100) {
      const logsResp = await authedGet(`/attendance/student?student_id=${encodeURIComponent(studentId)}&page=${page}&page_size=100&sort=desc`);
      if (!logsResp.ok) throw new Error(`Attendance logs failed (HTTP ${logsResp.status}).`);
      const logsJson = (await logsResp.json()) as {
        data?: Array<Record<string, unknown>>;
        meta?: { total_pages?: number };
      };
      const rawTotalPages = Number(logsJson.meta?.total_pages);
      const pageRows = logsJson.data ?? [];
      if (Number.isFinite(rawTotalPages) && rawTotalPages >= 1) {
        totalPages = Math.min(10000, Math.floor(rawTotalPages));
      } else if (pageRows.length >= 100) {
        sawMissingTotalPagesFullPage = true;
      }
      for (const raw of pageRows) {
        const rowStudentId = Number(raw.student_id ?? 0);
        if (rowStudentId > 0 && rowStudentId !== studentId) {
          throw new Error('Security check failed: mismatched student identity in attendance log.');
        }
        const dateStr = String(raw.attendance_date ?? '').trim();
        records.push({
          id: Number(raw.id ?? 0),
          subjectId: raw.subject_id ? Number(raw.subject_id) : undefined,
          subjectName: String(raw.subject_name ?? raw.subject ?? ''),
          facultyName: String(raw.created_by_name ?? raw.teacher_name ?? raw.faculty_name ?? ''),
          lectureNo: raw.class_lecture ? String(raw.class_lecture) : undefined,
          status: String(raw.status ?? ''),
          attendanceDate: dateStr.length >= 10 ? dateStr.slice(0, 10) : dateStr,
          createdAt: raw.created_at ? String(raw.created_at) : undefined,
        });
      }
      page += 1;
    }
    isHistoryComplete = page > totalPages && !sawMissingTotalPagesFullPage;
  }

  return { profile, months, records, isHistoryComplete, fetchedAt: Date.now() };
}
