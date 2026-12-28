import './styles/tokens.css';

import {
  clearSession,
  fetchSnapshot,
  hasSession,
  login,
  type PwaSnapshot,
} from './api/erp';
import {
  buildCsvReport,
  calculateAllThresholds,
  computePercentage,
  formatPercentage,
  getAdvice,
  getHealth,
  simulate,
} from './domain/attendance';

type Route = 'dashboard' | 'calendar' | 'simulator' | 'profile';

const THEME_KEY = 'lloyd_pwa_theme';
const root = document.getElementById('app')!;

let snapshot: PwaSnapshot | null = null;
let loading = false;
let errorMsg: string | null = null;
let simAddP = 0;
let simAddA = 0;
let simTarget = 75;
let calMonth = new Date(new Date().getFullYear(), new Date().getMonth(), 1);
let calSelectedDate = toDateKey(new Date());
let searchOpen = false;
let searchQuery = '';
let searchStatus: 'all' | 'present' | 'absent' = 'all';
let quickActionsOpen = false;

function toDateKey(d: Date): string {
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}

function escapeText(value: string): string {
  return value.replace(/[&<>"']/g, (ch) => {
    switch (ch) {
      case '&': return '&amp;';
      case '<': return '&lt;';
      case '>': return '&gt;';
      case '"': return '&quot;';
      case "'": return '&#39;';
      default: return ch;
    }
  });
}

function applyTheme(mode: string): void {
  const effective = mode === 'dark' ? 'dark' : 'light';
  document.documentElement.setAttribute('data-theme', effective);
  const meta = document.querySelector('meta[name="theme-color"]');
  if (meta) {
    meta.setAttribute('content', effective === 'dark' ? '#121110' : '#FBF7F2');
  }
}

function currentRoute(): Route {
  const path = window.location.pathname.replace(/\/+$/, '') || '/';
  if (path === '/calendar') return 'calendar';
  if (path === '/simulator') return 'simulator';
  if (path === '/profile') return 'profile';
  return 'dashboard';
}

function navigate(route: Route): void {
  const target = route === 'dashboard' ? '/' : `/${route}`;
  if (window.location.pathname !== target) {
    window.history.pushState({}, '', target);
  }
  render();
}

function summarize(snap: PwaSnapshot | null) {
  let present = 0;
  let total = 0;
  if (snap) {
    for (const m of snap.months) {
      present += m.present;
      total += m.total;
    }
    if (total === 0 && snap.records.length > 0) {
      for (const r of snap.records) {
        const s = r.status.trim().toLowerCase();
        if (s === 'present') { present += 1; total += 1; }
        else if (s === 'absent') { total += 1; }
      }
    }
  }
  const grouped = new Map<string, { name: string; present: number; absent: number; total: number }>();
  for (const r of snap?.records ?? []) {
    const s = r.status.trim().toLowerCase();
    if (s !== 'present' && s !== 'absent') continue;
    const key = r.subjectId ? `id_${r.subjectId}` : r.subjectName.trim().toLowerCase();
    const prev = grouped.get(key) ?? { name: r.subjectName || 'Unnamed subject', present: 0, absent: 0, total: 0 };
    if (s === 'present') prev.present += 1;
    if (s === 'absent') prev.absent += 1;
    prev.total = prev.present + prev.absent;
    grouped.set(key, prev);
  }
  const subjects = [...grouped.values()].sort((a, b) => a.name.localeCompare(b.name));
  return { present, total, absent: Math.max(0, total - present), subjects };
}

function ringSvg(pct: number | null, health: string, size = 122): string {
  const r = (size - 14) / 2;
  const c = 2 * Math.PI * r;
  const ratio = pct === null ? 0 : Math.max(0, Math.min(1, pct / 100));
  const colorMap: Record<string, string> = {
    healthy: 'var(--att-healthy)',
    borderline: 'var(--att-borderline)',
    critical: 'var(--att-critical)',
    unrecorded: 'var(--att-unrecorded)',
  };
  return `
    <svg width="${size}" height="${size}" viewBox="0 0 ${size} ${size}" role="img" aria-label="Overall attendance ${escapeText(formatPercentage(pct))}">
      <circle cx="${size / 2}" cy="${size / 2}" r="${r}" fill="none" stroke="var(--md-surface-highest)" stroke-width="11" />
      <circle cx="${size / 2}" cy="${size / 2}" r="${r}" fill="none" stroke="${colorMap[health] ?? 'var(--att-unrecorded)'}" stroke-width="11"
        stroke-linecap="round" stroke-dasharray="${c}" stroke-dashoffset="${c * (1 - ratio)}"
        transform="rotate(-90 ${size / 2} ${size / 2})" />
      <text x="50%" y="52%" dominant-baseline="middle" text-anchor="middle"
        fill="var(--md-on-surface)" font-size="22" font-weight="800" class="tabular">${escapeText(formatPercentage(pct))}</text>
    </svg>
  `;
}

function renderLogin(): void {
  const curTheme = localStorage.getItem(THEME_KEY) === 'dark' ? 'dark' : 'light';
  const nextTheme = curTheme === 'dark' ? 'light' : 'dark';
  root.innerHTML = `
    <main id="main-content" class="app-shell" style="max-width:440px; padding-top:28px;">
      <div class="row" style="margin-bottom:14px;">
        <span style="font-size:0.82rem; font-weight:700; color:var(--md-on-surface-variant);">Student Companion</span>
        <div class="topbar-actions">
          <button type="button" class="theme-pill" id="login-theme-toggle" aria-label="Switch theme">${curTheme === 'dark' ? 'Light mode' : 'Dark mode'}</button>
          <a class="theme-pill" style="display:inline-flex; align-items:center; text-decoration:none;" href="/download/" aria-label="Download Android app">APK</a>
        </div>
      </div>
      <div class="login-card stack">
        <div style="text-align:center;">
          <h1 class="topbar-title" style="font-size:1.65rem; letter-spacing:-0.03em;">Lloyd Attendance</h1>
          <p style="margin:6px 0 0; color:var(--md-on-surface-variant); font-size:0.9rem;">
            Sign in with your college ERP credentials. Your password is never stored.
          </p>
        </div>
        ${errorMsg ? `<div class="error-box" role="alert" aria-live="polite">${escapeText(errorMsg)}</div>` : ''}
        <form id="login-form" class="stack">
          <div class="field">
            <label for="erp-user">Admission number</label>
            <input id="erp-user" name="username" class="input" autocomplete="username" spellcheck="false" required placeholder="Enter admission number…" />
          </div>
          <div class="field">
            <label for="erp-pass">Password</label>
            <input id="erp-pass" name="password" type="password" class="input" autocomplete="current-password" required placeholder="Enter password…" />
          </div>
          <label style="display:flex; align-items:center; gap:8px; font-size:0.88rem;">
            <input id="erp-persist" type="checkbox" /> Keep me signed in on this device
          </label>
          <button type="submit" class="btn btn-primary" style="min-height:48px;" ${loading ? 'disabled' : ''}>
            ${loading ? 'Signing in…' : 'Sign in'}
          </button>
        </form>
      </div>
    </main>
  `;

  document.getElementById('login-theme-toggle')?.addEventListener('click', () => {
    localStorage.setItem(THEME_KEY, nextTheme);
    applyTheme(nextTheme);
    render();
  });

  document.getElementById('login-form')?.addEventListener('submit', async (ev) => {
    ev.preventDefault();
    const user = (document.getElementById('erp-user') as HTMLInputElement).value;
    const pass = (document.getElementById('erp-pass') as HTMLInputElement).value;
    const persist = (document.getElementById('erp-persist') as HTMLInputElement).checked;
    loading = true;
    errorMsg = null;
    render();
    try {
      await login(user, pass, persist);
      await loadData();
      navigate('dashboard');
    } catch (e) {
      errorMsg = e instanceof Error ? e.message : 'Unable to sign in.';
      loading = false;
      render();
    }
  });
}

function renderDashboard(): string {
  const { present, total, absent, subjects } = summarize(snapshot);
  const pct = computePercentage(present, total);
  const health = getHealth(pct);
  const advice = getAdvice(present, total);
  const badgeLabel = health === 'healthy' ? 'SAFE' : health === 'borderline' ? 'BORDERLINE' : health === 'critical' ? 'SHORTAGE' : 'NO DATA';

  return `
    ${snapshot && !snapshot.isHistoryComplete ? '<div class="notice">Partial history loaded. Older records beyond the sync cap may not appear.</div>' : ''}
    <section class="card card-tonal hero-depth">
      <div class="hero-grid">
        ${ringSvg(pct, health)}
        <div class="stack" style="gap:8px;">
          <div class="row" style="align-items:center;">
            <span class="badge badge-${health}">${badgeLabel}</span>
          </div>
          <h2 style="margin:0; font-size:1.2rem;">${escapeText(advice.headline)}</h2>
          <p style="margin:0; color:var(--md-on-surface-variant); font-size:0.9rem;">${escapeText(advice.detail)}</p>
        </div>
      </div>
      <div class="metrics-row tabular">
        <div class="metric-box"><div class="metric-val" style="color:var(--att-healthy);">${present}</div><div class="metric-lbl">Present</div></div>
        <div class="metric-box"><div class="metric-val" style="color:var(--att-critical);">${absent}</div><div class="metric-lbl">Absent</div></div>
        <div class="metric-box"><div class="metric-val">${total}</div><div class="metric-lbl">Total</div></div>
      </div>
    </section>

    <section class="stack">
      <div class="row">
        <h2 style="margin:0; font-size:1.1rem;">Course subjects</h2>
        <span class="tabular" style="color:var(--md-on-surface-variant); font-size:0.88rem;">${subjects.length}</span>
      </div>
      ${
        subjects.length === 0
          ? '<div class="card" style="text-align:center; color:var(--md-on-surface-variant);">No subjects recorded yet.</div>'
          : subjects
              .map((s) => {
                const sp = computePercentage(s.present, s.total);
                const sh = getHealth(sp);
                const t75 = calculateAllThresholds(s.present, s.total)[75];
                const note = t75.classesNeeded > 0 ? `Need ${t75.classesNeeded}` : `Buffer ${t75.canBunk}`;
                const color = sh === 'healthy' ? 'var(--att-healthy)' : sh === 'borderline' ? 'var(--att-borderline)' : 'var(--att-critical)';
                return `
                  <article class="card">
                    <div class="row">
                      <strong style="overflow-wrap:anywhere;">${escapeText(s.name)}</strong>
                      <span class="tabular" style="font-weight:800; color:${color};">${escapeText(formatPercentage(sp))}</span>
                    </div>
                    <div class="progress-track"><div class="progress-fill" style="width:${Math.min(100, sp ?? 0)}%; background:${color};"></div></div>
                    <div class="row" style="margin-top:8px; font-size:0.82rem; color:var(--md-on-surface-variant);">
                      <span class="tabular">${s.present}/${s.total} attended</span>
                      <span style="color:${color}; font-weight:700;">${note}</span>
                    </div>
                  </article>
                `;
              })
              .join('')
      }
    </section>
  `;
}

function renderCalendar(): string {
  const records = snapshot?.records ?? [];
  const monthPrefix = `${calMonth.getFullYear()}-${String(calMonth.getMonth() + 1).padStart(2, '0')}`;
  const dayStats = new Map<string, { present: number; absent: number; total: number }>();
  let monthPresent = 0;
  let monthAbsent = 0;
  for (const r of records) {
    if (!r.attendanceDate.startsWith(monthPrefix)) continue;
    const s = dayStats.get(r.attendanceDate) ?? { present: 0, absent: 0, total: 0 };
    const st = r.status.trim().toLowerCase();
    if (st === 'present') { s.present += 1; s.total += 1; monthPresent += 1; }
    else if (st === 'absent') { s.absent += 1; s.total += 1; monthAbsent += 1; }
    dayStats.set(r.attendanceDate, s);
  }

  const first = new Date(calMonth.getFullYear(), calMonth.getMonth(), 1);
  const leading = (first.getDay() + 6) % 7; // Monday start
  const totalDays = new Date(calMonth.getFullYear(), calMonth.getMonth() + 1, 0).getDate();
  const todayKey = toDateKey(new Date());
  const monthTitle = new Intl.DateTimeFormat(undefined, { month: 'long', year: 'numeric' }).format(calMonth);

  const cells: string[] = [];
  for (let i = 0; i < leading; i += 1) cells.push('<div></div>');
  for (let d = 1; d <= totalDays; d += 1) {
    const key = `${monthPrefix}-${String(d).padStart(2, '0')}`;
    const st = dayStats.get(key);
    const cls = !st || st.total === 0 ? '' : st.present > 0 && st.absent === 0 ? 'present' : st.absent > 0 && st.present === 0 ? 'absent' : 'mixed';
    const sel = key === calSelectedDate ? 'selected' : '';
    const tod = key === todayKey ? 'today' : '';
    cells.push(`
      <button type="button" class="cal-day ${cls} ${sel} ${tod} tabular" data-date="${key}" aria-label="${key}">
        <span>${d}</span>
        ${st && st.total > 0 ? `<span class="cal-day-sub">${st.present}/${st.total}</span>` : ''}
      </button>
    `);
  }

  const dayRecords = records.filter((r) => r.attendanceDate === calSelectedDate);
  return `
    <section class="card card-tonal stack">
      <div class="row">
        <button type="button" class="btn btn-icon" id="cal-prev" aria-label="Previous month">‹</button>
        <div style="text-align:center;">
          <strong>${escapeText(monthTitle)}</strong>
          <div class="tabular" style="font-size:0.78rem; color:var(--md-on-surface-variant);">${monthPresent} present · ${monthAbsent} absent</div>
        </div>
        <button type="button" class="btn btn-icon" id="cal-next" aria-label="Next month">›</button>
      </div>
      <div class="cal-grid">
        ${['M', 'T', 'W', 'T', 'F', 'S', 'S'].map((w) => `<div class="cal-head">${w}</div>`).join('')}
        ${cells.join('')}
      </div>
    </section>

    <section class="stack">
      <div class="row">
        <h2 style="margin:0; font-size:1.05rem;">${escapeText(calSelectedDate)}</h2>
        <button type="button" class="btn btn-outlined" id="open-search">Search &amp; Filter</button>
      </div>
      ${
        dayRecords.length === 0
          ? '<div class="card" style="text-align:center; color:var(--md-on-surface-variant);">No lectures marked on this day.</div>'
          : dayRecords
              .map((r) => {
                const st = r.status.trim().toLowerCase();
                const badge = st === 'present' ? 'healthy' : st === 'absent' ? 'critical' : 'unrecorded';
                return `
                  <article class="card row">
                    <div>
                      <strong>${escapeText(r.subjectName || 'Unknown subject')}</strong>
                      ${
                        r.lectureNo
                          ? `<div style="font-size:0.82rem; color:var(--md-on-surface-variant);">Lecture #${escapeText(r.lectureNo)}</div>`
                          : ''
                      }
                    </div>
                    <span class="badge badge-${badge}">${escapeText(r.status.toUpperCase())}</span>
                  </article>
                `;
              })
              .join('')
      }
    </section>
  `;
}

function renderSimulator(): string {
  const { present, total } = summarize(snapshot);
  const sim = simulate(present, total, simAddP, simAddA);
  const thr = sim.thresholds[simTarget];
  const deltaLabel = sim.delta >= 0 ? `+${sim.delta.toFixed(1)}%` : `${sim.delta.toFixed(1)}%`;

  return `
    <section class="card card-tonal stack" style="justify-items:center; text-align:center;">
      ${ringSvg(sim.projectedPercentage, sim.health, 144)}
      <div class="tabular" style="font-weight:700;">${sim.projectedPresent} / ${sim.projectedTotal} classes (${deltaLabel})</div>
      <div class="chips" role="group" aria-label="Target threshold">
        ${[75, 80, 85, 90]
          .map((t) => `<button type="button" class="chip" data-target="${t}" aria-pressed="${simTarget === t}">${t}%</button>`)
          .join('')}
      </div>
      <p style="margin:0; color:var(--md-on-surface-variant); font-size:0.9rem;">
        ${
          thr.classesNeeded > 0
            ? `Attend next ${thr.classesNeeded} consecutive classes to reach ${simTarget}%.`
            : `Safe to skip ${thr.canBunk} classes while staying at or above ${simTarget}%.`
        }
      </p>
    </section>
    <section class="card stack">
      <div class="field">
        <label for="sim-p">Future classes attended: <strong class="tabular">+${simAddP}</strong></label>
        <input id="sim-p" type="range" min="0" max="40" value="${simAddP}" />
      </div>
      <div class="field">
        <label for="sim-a">Future classes missed: <strong class="tabular">+${simAddA}</strong></label>
        <input id="sim-a" type="range" min="0" max="40" value="${simAddA}" />
      </div>
      <button type="button" class="btn btn-outlined" id="sim-reset">Reset simulation</button>
    </section>
  `;
}

function renderProfile(): string {
  const prof = snapshot?.profile;
  const savedTheme = localStorage.getItem(THEME_KEY) || 'system';
  return `
    <section class="card card-tonal stack" style="gap:4px;">
      <h2 style="margin:0; font-size:1.25rem;">${escapeText(prof?.name || '--')}</h2>
      ${prof?.admissionNo ? `<div style="color:var(--md-on-surface-variant); font-size:0.9rem;">${escapeText(prof.admissionNo)}</div>` : ''}
      ${[prof?.course, prof?.branch, prof?.semester].filter(Boolean).length ? `<div style="color:var(--md-on-surface-variant); font-size:0.88rem;">${escapeText([prof?.course, prof?.branch, prof?.semester].filter(Boolean).join(' · '))}</div>` : ''}
      ${[prof?.section ? `Section ${prof.section}` : '', prof?.email ?? ''].filter(Boolean).length ? `<div style="color:var(--md-on-surface-variant); font-size:0.86rem;">${escapeText([prof?.section ? `Section ${prof.section}` : '', prof?.email ?? ''].filter(Boolean).join(' · '))}</div>` : ''}
    </section>
    <section class="card stack">
      <strong>Appearance</strong>
      <div class="chips" role="group" aria-label="Theme mode">
        ${(['system', 'light', 'dark'] as const)
          .map((m) => `<button type="button" class="chip" data-theme-choice="${m}" aria-pressed="${savedTheme === m}">${m[0].toUpperCase()}${m.slice(1)}</button>`)
          .join('')}
      </div>
    </section>
    <section class="card stack">
      <button type="button" class="btn btn-tonal" id="export-csv">Export Attendance CSV</button>
      <a class="btn btn-outlined" href="/download/">Download Android App (APK)</a>
      <button type="button" class="btn btn-outlined" id="sign-out" style="color:var(--md-error); border-color:var(--md-error);">Sign out</button>
    </section>
  `;
}

function renderSearchSheet(): string {
  const q = searchQuery.trim().toLowerCase();
  const hits = (snapshot?.records ?? []).filter((r) => {
    const st = r.status.trim().toLowerCase();
    if (searchStatus === 'present' && st !== 'present') return false;
    if (searchStatus === 'absent' && st !== 'absent') return false;
    if (!q) return true;
    return r.subjectName.toLowerCase().includes(q) || r.attendanceDate.includes(q);
  });
  return `
    <div class="dialog-backdrop" id="search-backdrop" role="dialog" aria-modal="true" aria-label="Search all classes">
      <div class="sheet stack">
        <div class="row">
          <h2 style="margin:0; font-size:1.15rem;">Search all classes</h2>
          <button type="button" class="btn btn-icon" id="close-search" aria-label="Close search">×</button>
        </div>
        <input id="search-input" class="input" type="search" value="${escapeText(searchQuery)}" placeholder="Subject or YYYY-MM-DD…" />
        <div class="chips">
          ${(['all', 'present', 'absent'] as const)
            .map((st) => `<button type="button" class="chip" data-status="${st}" aria-pressed="${searchStatus === st}">${st[0].toUpperCase()}${st.slice(1)}</button>`)
            .join('')}
        </div>
        <div class="stack" style="max-height:46svh; overflow:auto;">
          ${
            hits.length === 0
              ? '<div style="text-align:center; padding:16px; color:var(--md-on-surface-variant);">No matching classes found.</div>'
              : hits
                  .slice(0, 100)
                  .map((r) => {
                    const st = r.status.trim().toLowerCase();
                    const b = st === 'present' ? 'healthy' : st === 'absent' ? 'critical' : 'unrecorded';
                    const safeDate = /^\d{4}-\d{2}-\d{2}$/.test(r.attendanceDate) ? r.attendanceDate : '';
                    return `
                      <button type="button" class="card row" style="text-align:left; cursor:pointer; width:100%;" data-jump-date="${escapeText(safeDate)}">
                        <div>
                          <strong>${escapeText(r.subjectName || 'Unknown')}</strong>
                          <div style="font-size:0.8rem; color:var(--md-on-surface-variant);" class="tabular">${escapeText(r.attendanceDate)}</div>
                        </div>
                        <span class="badge badge-${b}">${escapeText(r.status.toUpperCase())}</span>
                      </button>
                    `;
                  })
                  .join('')
          }
        </div>
      </div>
    </div>
  `;
}

function renderQuickSheet(): string {
  return `
    <div class="dialog-backdrop" id="quick-backdrop" role="dialog" aria-modal="true" aria-label="Quick actions">
      <div class="sheet stack">
        <div class="row">
          <h2 style="margin:0; font-size:1.15rem;">Quick actions</h2>
          <button type="button" class="btn btn-icon" id="close-quick" aria-label="Close quick actions">×</button>
        </div>
        <button type="button" class="btn btn-tonal" data-nav="calendar">Open Calendar &amp; Search</button>
        <button type="button" class="btn btn-tonal" data-nav="simulator">Open Bunk Simulator</button>
        <button type="button" class="btn btn-outlined" id="quick-csv">Export Attendance CSV</button>
        <a class="btn btn-outlined" href="/download/">Download Android APK</a>
      </div>
    </div>
  `;
}

function render(): void {
  if (!hasSession()) {
    renderLogin();
    return;
  }

  const route = currentRoute();
  const titleMap: Record<Route, string> = {
    dashboard: snapshot?.profile.name || 'Overview',
    calendar: 'Calendar',
    simulator: 'Simulator',
    profile: 'Profile',
  };

  root.innerHTML = `
    <main id="main-content" class="app-shell stack">
      <header class="topbar">
        <h1 class="topbar-title">${escapeText(titleMap[route])}</h1>
        <div class="topbar-actions">
          <a class="btn btn-outlined" href="/download/">App</a>
          <button type="button" class="btn btn-tonal" id="refresh-btn" ${loading ? 'disabled' : ''}>${loading ? 'Syncing…' : 'Sync'}</button>
          <button type="button" class="btn btn-icon" id="open-quick" aria-label="Quick actions">⊞</button>
        </div>
      </header>
      ${errorMsg ? `<div class="error-box" role="alert" aria-live="polite">${escapeText(errorMsg)}</div>` : ''}
      ${loading && !snapshot ? '<div class="card" style="text-align:center;">Loading attendance…</div>' : ''}
      ${
        route === 'dashboard'
          ? renderDashboard()
          : route === 'calendar'
            ? renderCalendar()
            : route === 'simulator'
              ? renderSimulator()
              : renderProfile()
      }
    </main>
    <nav class="bottom-nav" aria-label="Main navigation">
      <div class="bottom-nav-inner">
        ${(['dashboard', 'calendar', 'simulator', 'profile'] as Route[])
          .map((r) => {
            const label = r[0].toUpperCase() + r.slice(1);
            const href = r === 'dashboard' ? '/' : `/${r}`;
            return `<a class="nav-link" href="${href}" data-nav="${r}" ${route === r ? 'aria-current="page"' : ''}><span>${label}</span></a>`;
          })
          .join('')}
      </div>
    </nav>
    ${searchOpen ? renderSearchSheet() : ''}
    ${quickActionsOpen ? renderQuickSheet() : ''}
  `;

  bindEvents();
}

function downloadCsv(): void {
  if (!snapshot) return;
  const { present, total, subjects } = summarize(snapshot);
  const csv = buildCsvReport(subjects, present, total);
  const blob = new Blob([csv], { type: 'text/csv;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = 'attendance_report.csv';
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

function bindEvents(): void {
  root.querySelectorAll('[data-nav]').forEach((el) => {
    el.addEventListener('click', (ev) => {
      ev.preventDefault();
      quickActionsOpen = false;
      navigate((el as HTMLElement).dataset.nav as Route);
    });
  });
  document.getElementById('refresh-btn')?.addEventListener('click', () => loadData());
  document.getElementById('open-quick')?.addEventListener('click', () => { quickActionsOpen = true; render(); });
  document.getElementById('close-quick')?.addEventListener('click', () => { quickActionsOpen = false; render(); });
  document.getElementById('quick-backdrop')?.addEventListener('click', (e) => {
    if (e.target === e.currentTarget) { quickActionsOpen = false; render(); }
  });
  document.getElementById('quick-csv')?.addEventListener('click', downloadCsv);

  document.getElementById('cal-prev')?.addEventListener('click', () => {
    calMonth = new Date(calMonth.getFullYear(), calMonth.getMonth() - 1, 1);
    render();
  });
  document.getElementById('cal-next')?.addEventListener('click', () => {
    calMonth = new Date(calMonth.getFullYear(), calMonth.getMonth() + 1, 1);
    render();
  });
  root.querySelectorAll('[data-date]').forEach((btn) => {
    btn.addEventListener('click', () => {
      calSelectedDate = (btn as HTMLElement).dataset.date!;
      render();
    });
  });

  document.getElementById('open-search')?.addEventListener('click', () => { searchOpen = true; render(); });
  document.getElementById('close-search')?.addEventListener('click', () => { searchOpen = false; render(); });
  document.getElementById('search-backdrop')?.addEventListener('click', (e) => {
    if (e.target === e.currentTarget) { searchOpen = false; render(); }
  });
  document.getElementById('search-input')?.addEventListener('input', (e) => {
    const el = e.target as HTMLInputElement;
    const caret = el.selectionStart ?? el.value.length;
    searchQuery = el.value;
    render();
    const next = document.getElementById('search-input') as HTMLInputElement | null;
    next?.focus();
    next?.setSelectionRange(caret, caret);
  });
  root.querySelectorAll('[data-status]').forEach((btn) => {
    btn.addEventListener('click', () => {
      searchStatus = (btn as HTMLElement).dataset.status as 'all' | 'present' | 'absent';
      render();
    });
  });
  root.querySelectorAll('[data-jump-date]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const target = (btn as HTMLElement).dataset.jumpDate ?? '';
      if (!/^\d{4}-\d{2}-\d{2}$/.test(target)) return;
      const [y, m] = target.split('-').map(Number);
      calMonth = new Date(y, m - 1, 1);
      calSelectedDate = target;
      searchOpen = false;
      render();
    });
  });

  // Re-render simulator on 'change' (or debounced) so dragging range sliders is never interrupted mid-drag.
  document.getElementById('sim-p')?.addEventListener('change', (e) => { simAddP = Number((e.target as HTMLInputElement).value); render(); });
  document.getElementById('sim-a')?.addEventListener('change', (e) => { simAddA = Number((e.target as HTMLInputElement).value); render(); });
  document.getElementById('sim-reset')?.addEventListener('click', () => { simAddP = 0; simAddA = 0; render(); });
  root.querySelectorAll('[data-target]').forEach((btn) => {
    btn.addEventListener('click', () => { simTarget = Number((btn as HTMLElement).dataset.target); render(); });
  });

  root.querySelectorAll('[data-theme-choice]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const mode = (btn as HTMLElement).dataset.themeChoice!;
      localStorage.setItem(THEME_KEY, mode);
      applyTheme(mode);
      render();
    });
  });

  document.getElementById('export-csv')?.addEventListener('click', downloadCsv);
  document.getElementById('sign-out')?.addEventListener('click', () => {
    clearSession();
    snapshot = null;
    errorMsg = null;
    render();
  });
}

async function loadData(): Promise<void> {
  if (!hasSession()) return;
  loading = true;
  errorMsg = null;
  render();
  try {
    snapshot = await fetchSnapshot();
  } catch (e) {
    if (e instanceof Error && e.message === 'AUTH_EXPIRED') {
      clearSession();
      snapshot = null;
      errorMsg = 'Session expired. Please sign in again.';
    } else {
      errorMsg = e instanceof Error ? e.message : 'Unable to sync attendance.';
    }
  } finally {
    loading = false;
    render();
  }
}

window.addEventListener('popstate', () => render());
applyTheme(localStorage.getItem(THEME_KEY) || 'light');
if ('serviceWorker' in navigator) {
  navigator.serviceWorker.register('/sw.js').catch(() => undefined);
}
if (hasSession()) {
  void loadData();
} else {
  render();
}
