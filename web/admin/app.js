'use strict';

function escapeHtml(str) {
  if (str === null || str === undefined) return '';
  return String(str)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#039;');
}

function csvCell(val) {
  const str = val === null || val === undefined ? '' : String(val);
  const safe = /^[=+\-@\t\r]/.test(str) ? `'${str}` : str;
  return `"${safe.replace(/"/g, '""')}"`;
}

function parseSemver(ver) {
  return String(ver || '')
    .trim()
    .replace(/^[vV]/, '')
    .split(/[.-]/)
    .map(part => {
      const n = parseInt(part, 10);
      return Number.isNaN(n) ? 0 : n;
    });
}

function compareSemverDesc(a, b) {
  const pa = parseSemver(a);
  const pb = parseSemver(b);
  const len = Math.max(pa.length, pb.length);
  for (let i = 0; i < len; i++) {
    const diff = (pb[i] || 0) - (pa[i] || 0);
    if (diff !== 0) return diff;
  }
  return String(b || '').localeCompare(String(a || ''));
}

const DEFAULT_FLAGS = {
  simulator: true,
  receipts: true,
  syllabus: true,
  widget_studio: true,
  appearance: true,
  auto_ota: true,
};

const VIEW_META = {
  overview: ['Overview', 'Live fleet health, version adoption, and privacy-safe device signals'],
  fleet: ['Users & devices', 'Search, inspect, ban, export, or clean student device records'],
  controls: ['App controls', 'Version gates, remote feature flags, broadcasts, and sync tuning'],
  restrictions: ['Restrictions', 'Manage revoked device UUIDs and banned student accounts atomically'],
  feedback: ['Feedback', 'Triage student feedback reports stored directly on your fleet server'],
  system: ['System health', 'Backend engine diagnostics, API endpoint switcher, and test tools'],
};

const PAGE_SIZE = 50;
const POLL_MS = 10_000;

class LloydAdminConsole {
  constructor() {
    this.view = 'overview';
    this.records = [];
    this.filtered = [];
    this.feedback = [];
    this.health = null;
    this.config = this._loadStoredConfig();
    this.savedConfigJson = '';
    this.sortCol = 'timestamp';
    this.sortDir = 'desc';
    this.page = 1;
    this.fleetMode = window.innerWidth < 768 ? 'cards' : 'table';
    this.isFetching = false;
    this.pollTimer = null;
    this.searchTimer = null;
    this.inspectedId = null;
    this.activeFbId = null;

    const isHttp = window.location.protocol.startsWith('http');
    let storedUrl = localStorage.getItem('telemetry_api_url');
    if (window.location.protocol === 'https:' && storedUrl && storedUrl.startsWith('http://')) {
      storedUrl = null;
      localStorage.removeItem('telemetry_api_url');
    }
    this.endpointUrl = storedUrl || (isHttp ? window.location.origin : 'http://localhost:8080');

    this._applyTheme(localStorage.getItem('lloyd_admin_theme') || 'light');
    this._bindEvents();
    this._updateServerLabel();
    this._populateControls();
    this._renderBans();
    this._updateDirtyState();

    if (this._getToken()) {
      this._hideAuth();
      this.refreshAll();
    } else {
      this._showAuth();
    }
  }

  _defaultConfig() {
    return {
      min_version_code: 1,
      min_recommended_version_code: 0,
      latest_version_name: null,
      download_url: '',
      sha256: '',
      ota_channel: 'stable',
      banned_students: [],
      banned_devices: [],
      broadcast_notice: '',
      broadcast_severity: 'info',
      broadcast_expires_at: null,
      maintenance_mode: false,
      maintenance_message: 'Lloyd ERP service is currently undergoing routine maintenance.',
      pause_updates: false,
      notifications_enabled: true,
      telemetry_enabled: true,
      feedback_enabled: true,
      force_refresh_interval_min: 60,
      default_goal: 75,
      support_url: '',
      feature_flags: { ...DEFAULT_FLAGS },
    };
  }

  _loadStoredConfig() {
    try {
      const raw = JSON.parse(localStorage.getItem('fleet_config') || 'null');
      if (raw && typeof raw === 'object') {
        return {
          ...this._defaultConfig(),
          ...raw,
          feature_flags: { ...DEFAULT_FLAGS, ...(raw.feature_flags || {}) },
        };
      }
    } catch (_) {}
    return this._defaultConfig();
  }

  _persistConfig() {
    localStorage.setItem('fleet_config', JSON.stringify(this.config));
  }

  _getToken() {
    return sessionStorage.getItem('lloyd_admin_token') || localStorage.getItem('lloyd_admin_token') || '';
  }

  _setToken(token, remember) {
    sessionStorage.setItem('lloyd_admin_token', token);
    if (remember) localStorage.setItem('lloyd_admin_token', token);
    else localStorage.removeItem('lloyd_admin_token');
  }

  _clearToken() {
    sessionStorage.removeItem('lloyd_admin_token');
    localStorage.removeItem('lloyd_admin_token');
  }

  _api(route) {
    const clean = (this.endpointUrl || 'http://localhost:8080').replace(/\/+$/, '');
    return clean.endsWith('/api') ? `${clean}${route}` : `${clean}/api${route}`;
  }

  _headers(includeJson = true) {
    const h = { Authorization: `Bearer ${this._getToken()}`, Accept: 'application/json' };
    if (includeJson) h['Content-Type'] = 'application/json';
    return h;
  }

  _applyTheme(mode) {
    const resolved = mode === 'dark' ? 'dark' : 'light';
    document.documentElement.setAttribute('data-theme', resolved);
    localStorage.setItem('lloyd_admin_theme', resolved);
    const meta = document.querySelector('meta[name="theme-color"]');
    if (meta) meta.setAttribute('content', resolved === 'dark' ? '#0D0F10' : '#F4F6F5');
    const icon = document.getElementById('themeIcon');
    if (icon) {
      icon.innerHTML = resolved === 'dark'
        ? '<circle cx="12" cy="12" r="4"/><path d="M12 2v2m0 16v2M4.9 4.9l1.4 1.4m11.4 11.4 1.4 1.4M2 12h2m16 0h2M4.9 19.1l1.4-1.4m11.4-11.4 1.4-1.4"/>'
        : '<path d="M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z"/>';
    }
  }

  _toast(msg, kind = 'info') {
    const wrap = document.getElementById('toastContainer');
    if (!wrap) return;
    const el = document.createElement('div');
    el.className = `toast ${kind === 'error' ? 'toast-error' : kind === 'success' ? 'toast-success' : ''}`;
    el.textContent = msg;
    wrap.appendChild(el);
    setTimeout(() => el.remove(), 3400);
  }

  _showAuth() {
    document.getElementById('adminAuthOverlay').hidden = false;
    document.getElementById('authErrorMsg').hidden = true;
    setTimeout(() => document.getElementById('adminPassInput')?.focus(), 80);
  }

  _hideAuth() {
    document.getElementById('adminAuthOverlay').hidden = true;
  }

  _updateServerLabel() {
    const cur = this.endpointUrl || '';
    const label = cur.includes('localhost') || cur.includes('127.0.0.1')
      ? 'Local'
      : cur.includes('vercel.app')
        ? 'Cloud'
        : 'Custom';
    document.getElementById('serverLabel').textContent = label;
    document.getElementById('hEndpoint').textContent = cur;
  }

  _setSyncState(text, status = 'online') {
    document.getElementById('syncStatus').textContent = text;
    const dot = document.getElementById('liveDot');
    dot.className = `status-dot ${status}`;
  }

  _switchView(viewId) {
    if (!VIEW_META[viewId]) return;
    this.view = viewId;
    document.querySelectorAll('.nav-link').forEach(btn => {
      btn.classList.toggle('active', btn.dataset.view === viewId);
    });
    document.querySelectorAll('.view').forEach(sec => {
      sec.classList.toggle('active', sec.id === `view-${viewId}`);
    });
    document.getElementById('viewTitle').textContent = VIEW_META[viewId][0];
    document.getElementById('viewSubtitle').textContent = VIEW_META[viewId][1];
    document.getElementById('sidebar').classList.remove('open');
    document.getElementById('sidebarBackdrop').classList.remove('open');
    if (history.replaceState) history.replaceState(null, '', `#${viewId}`);
  }

  _bindEvents() {
    // Nav
    document.getElementById('railNav').addEventListener('click', e => {
      const btn = e.target.closest('.nav-link');
      if (btn) this._switchView(btn.dataset.view);
    });
    const hash = location.hash.replace('#', '');
    if (VIEW_META[hash]) this._switchView(hash);

    document.getElementById('openSidebarBtn').addEventListener('click', () => {
      document.getElementById('sidebar').classList.add('open');
      document.getElementById('sidebarBackdrop').classList.add('open');
    });
    const closeSidebar = () => {
      document.getElementById('sidebar').classList.remove('open');
      document.getElementById('sidebarBackdrop').classList.remove('open');
    };
    document.getElementById('closeSidebarBtn').addEventListener('click', closeSidebar);
    document.getElementById('sidebarBackdrop').addEventListener('click', closeSidebar);

    // Topbar
    document.getElementById('themeToggleBtn').addEventListener('click', () => {
      const next = document.documentElement.getAttribute('data-theme') === 'dark' ? 'light' : 'dark';
      this._applyTheme(next);
    });
    document.getElementById('refreshBtn').addEventListener('click', () => this.refreshAll(true));
    document.getElementById('lockPortalBtn').addEventListener('click', () => this.lockPortal());
    document.getElementById('serverChip').addEventListener('click', () => this._toggleServer());

    // Auth
    document.getElementById('adminAuthForm').addEventListener('submit', e => {
      e.preventDefault();
      this._submitAuth();
    });
    document.getElementById('togglePassVisibility').addEventListener('click', () => {
      const inp = document.getElementById('adminPassInput');
      inp.type = inp.type === 'password' ? 'text' : 'password';
    });

    // Banners
    document.getElementById('deactivateMaintBtn').addEventListener('click', () => this._quickPatchConfig({ maintenance_mode: false }, 'Maintenance mode turned off'));
    document.getElementById('resumeOtaBtn').addEventListener('click', () => this._quickPatchConfig({ pause_updates: false }, 'OTA updates resumed'));

    // Fleet filters & pagination
    document.getElementById('fleetSearch').addEventListener('input', () => {
      clearTimeout(this.searchTimer);
      this.searchTimer = setTimeout(() => { this.page = 1; this._applyFilters(); }, 120);
    });
    ['statusFilter', 'versionFilter', 'layoutFilter'].forEach(id => {
      document.getElementById(id).addEventListener('change', () => { this.page = 1; this._applyFilters(); });
    });
    document.getElementById('tableViewBtn').addEventListener('click', () => this._setFleetMode('table'));
    document.getElementById('cardViewBtn').addEventListener('click', () => this._setFleetMode('cards'));
    document.getElementById('prevPageBtn').addEventListener('click', () => { if (this.page > 1) { this.page -= 1; this._renderFleet(); } });
    document.getElementById('nextPageBtn').addEventListener('click', () => {
      const maxP = Math.max(1, Math.ceil(this.filtered.length / PAGE_SIZE));
      if (this.page < maxP) { this.page += 1; this._renderFleet(); }
    });
    document.querySelectorAll('.data-table th.sortable').forEach(th => {
      th.addEventListener('click', () => {
        const col = th.dataset.sort;
        if (this.sortCol === col) this.sortDir = this.sortDir === 'asc' ? 'desc' : 'asc';
        else { this.sortCol = col; this.sortDir = col === 'timestamp' ? 'desc' : 'asc'; }
        this._applyFilters();
      });
    });
    document.getElementById('exportCsvBtn').addEventListener('click', () => this._exportCsv());
    document.getElementById('purgeTestsBtn').addEventListener('click', () => this._purgeTests());

    // Delegated fleet table/card actions
    const onFleetClick = e => {
      const act = e.target.closest('[data-action]');
      if (act) {
        e.stopPropagation();
        const op = act.dataset.action;
        if (op === 'device-ban') this._mutateBan({ deviceId: act.dataset.deviceId, action: act.dataset.banOp });
        else if (op === 'student-ban') this._mutateBan({ studentId: Number(act.dataset.studentId), action: act.dataset.banOp });
        else if (op === 'delete-tel') this._deleteTelemetry(act.dataset.deviceId);
        else if (op === 'copy') this._copy(act.dataset.copyVal, act.dataset.copyLabel);
        return;
      }
      const row = e.target.closest('[data-inspect-id]');
      if (row) this._openInspector(row.dataset.inspectId);
    };
    document.getElementById('tableBody').addEventListener('click', onFleetClick);
    document.getElementById('studentCardGrid').addEventListener('click', onFleetClick);

    // Controls dirty tracking
    const controlIds = [
      'cfgMinVersion', 'cfgRecVersion', 'cfgLatestVersion', 'cfgOtaChannel', 'cfgDownloadUrl', 'cfgSha256',
      'cfgPauseUpdates', 'cfgBroadcastNotice', 'cfgBroadcastSeverity', 'cfgBroadcastExpires',
      'cfgNotificationsEnabled', 'cfgTelemetryEnabled', 'cfgFeedbackEnabled', 'cfgMaintenanceMode',
      'cfgSyncInterval', 'cfgDefaultGoal', 'cfgSupportUrl', 'cfgMaintenanceMessage',
      ...Object.keys(DEFAULT_FLAGS).map(k => `flag_${k}`),
    ];
    controlIds.forEach(id => {
      const el = document.getElementById(id);
      if (el) el.addEventListener('input', () => this._updateDirtyState());
      if (el) el.addEventListener('change', () => this._updateDirtyState());
    });
    document.getElementById('saveConfigBtn').addEventListener('click', () => this._saveControls());
    document.getElementById('revertConfigBtn').addEventListener('click', () => { this._populateControls(); this._updateDirtyState(); });
    document.getElementById('fetchGhBtn').addEventListener('click', () => this._syncGitHub());
    document.getElementById('quickBroadcastBtn').addEventListener('click', () => {
      const msg = document.getElementById('cfgBroadcastNotice').value.trim();
      const sev = document.getElementById('cfgBroadcastSeverity').value;
      const expRaw = document.getElementById('cfgBroadcastExpires').value;
      const exp = expRaw ? new Date(expRaw).toISOString() : null;
      this._quickPatchConfig({ broadcast_notice: msg || null, broadcast_severity: sev, broadcast_expires_at: exp }, msg ? 'Broadcast pushed' : 'Broadcast cleared');
    });
    document.getElementById('clearBroadcastBtn').addEventListener('click', () => {
      document.getElementById('cfgBroadcastNotice').value = '';
      document.getElementById('cfgBroadcastExpires').value = '';
      this._quickPatchConfig({ broadcast_notice: null, broadcast_expires_at: null }, 'Broadcast cleared');
    });
    document.getElementById('copyConfigBtn').addEventListener('click', () => this._copy(JSON.stringify(this.config, null, 2), 'Config JSON'));
    document.getElementById('downloadConfigBtn').addEventListener('click', () => this._downloadJson());

    // Restrictions
    document.getElementById('quickBanBtn').addEventListener('click', () => this._quickManualBan('ban'));
    document.getElementById('quickUnbanBtn').addEventListener('click', () => this._quickManualBan('unban'));
    const onChipClick = e => {
      const btn = e.target.closest('[data-action]');
      if (!btn) return;
      if (btn.dataset.action === 'device-ban') this._mutateBan({ deviceId: btn.dataset.deviceId, action: 'unban' });
      if (btn.dataset.action === 'student-ban') this._mutateBan({ studentId: Number(btn.dataset.studentId), action: 'unban' });
    };
    document.getElementById('bannedDevChips').addEventListener('click', onChipClick);
    document.getElementById('bannedStudentChips').addEventListener('click', onChipClick);

    // Feedback
    document.getElementById('fbSearch').addEventListener('input', () => this._renderFeedback());
    document.getElementById('fbStatusFilter').addEventListener('change', () => this._renderFeedback());
    document.getElementById('fbCategoryFilter').addEventListener('change', () => this._renderFeedback());
    document.getElementById('fbRefreshBtn').addEventListener('click', () => this._loadFeedback());
    document.getElementById('fbCards').addEventListener('click', e => {
      const row = e.target.closest('[data-fb-id]');
      if (row) this._openFeedbackDrawer(row.dataset.fbId);
    });
    document.getElementById('fbModalContent').addEventListener('click', e => {
      const stBtn = e.target.closest('[data-fb-status]');
      if (stBtn) this._patchFeedback(stBtn.dataset.fbOwner, { status: stBtn.dataset.fbStatus });
      const saveBtn = e.target.closest('[data-fb-save]');
      if (saveBtn) {
        const notes = document.getElementById('fbNotesInput')?.value || '';
        this._patchFeedback(saveBtn.dataset.fbSave, { admin_notes: notes });
      }
      const delBtn = e.target.closest('[data-fb-del]');
      if (delBtn) this._deleteFeedback(delBtn.dataset.fbDel);
    });

    // Drawers
    document.getElementById('inspCloseBtn').addEventListener('click', () => this._closeDrawers());
    document.getElementById('inspectorBackdrop').addEventListener('click', () => this._closeDrawers());
    document.getElementById('fbModalClose').addEventListener('click', () => this._closeDrawers());
    document.getElementById('fbBackdrop').addEventListener('click', () => this._closeDrawers());
    document.getElementById('inspectorBody').addEventListener('click', e => {
      const btn = e.target.closest('[data-action]');
      if (!btn) return;
      if (btn.dataset.action === 'device-ban') this._mutateBan({ deviceId: btn.dataset.deviceId, action: btn.dataset.banOp });
      else if (btn.dataset.action === 'student-ban') this._mutateBan({ studentId: Number(btn.dataset.studentId), action: btn.dataset.banOp });
      else if (btn.dataset.action === 'delete-tel') this._deleteTelemetry(btn.dataset.deviceId);
      else if (btn.dataset.action === 'copy') this._copy(btn.dataset.copyVal, btn.dataset.copyLabel);
    });

    // System
    document.getElementById('configBtn').addEventListener('click', () => this._promptCustomServer());
    document.getElementById('pingBtn').addEventListener('click', () => this._sendTestPing());
    document.getElementById('healthCheckBtn').addEventListener('click', () => this._loadHealth(true));

    // Visibility-aware polling
    document.addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'visible' && this._getToken()) {
        this.refreshAll();
        this._startPolling();
      } else {
        this._stopPolling();
      }
    });

    // Keyboard shortcuts
    document.addEventListener('keydown', e => {
      if (e.key === 'Escape') { this._closeDrawers(); return; }
      const tag = (document.activeElement?.tagName || '').toLowerCase();
      if (tag === 'input' || tag === 'textarea' || tag === 'select') return;
      if (!this._getToken()) return;
      if (e.key === '/') {
        e.preventDefault();
        this._switchView(this.view === 'feedback' ? 'feedback' : 'fleet');
        document.getElementById(this.view === 'feedback' ? 'fbSearch' : 'fleetSearch')?.focus();
      } else if (e.key === 'r' || e.key === 'R') {
        this.refreshAll(true);
      } else if (e.key === 't' || e.key === 'T') {
        const next = document.documentElement.getAttribute('data-theme') === 'dark' ? 'light' : 'dark';
        this._applyTheme(next);
      }
    });
  }

  _startPolling() {
    this._stopPolling();
    this.pollTimer = setInterval(() => {
      if (document.visibilityState === 'visible' && this._getToken()) this.refreshAll(false);
    }, POLL_MS);
  }

  _stopPolling() {
    if (this.pollTimer) { clearInterval(this.pollTimer); this.pollTimer = null; }
  }

  async _submitAuth() {
    const inp = document.getElementById('adminPassInput');
    const err = document.getElementById('authErrorMsg');
    const btn = document.getElementById('unlockPortalBtn');
    const pass = (inp.value || '').trim();
    if (!pass) return;
    btn.disabled = true;
    btn.textContent = 'Checking…';
    err.hidden = true;
    try {
      const res = await fetch(this._api('/auth'), {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
        body: JSON.stringify({ password: pass }),
      });
      if (res.ok) {
        const data = await res.json();
        this._setToken(data.token, document.getElementById('rememberAdminPass').checked);
        inp.value = '';
        this._hideAuth();
        this._toast('Console unlocked', 'success');
        this.refreshAll();
      } else {
        err.textContent = res.status === 429
          ? 'Too many attempts. Wait before trying again.'
          : 'Incorrect passkey. Access denied.';
        err.hidden = false;
        const card = document.getElementById('authCard');
        card.classList.remove('shake'); void card.offsetWidth; card.classList.add('shake');
      }
    } catch (_) {
      err.textContent = 'Server unreachable. Check network or API URL.';
      err.hidden = false;
    } finally {
      btn.disabled = false;
      btn.textContent = 'Unlock console';
    }
  }

  lockPortal() {
    this._clearToken();
    this._stopPolling();
    this._closeDrawers();
    this._showAuth();
    this._toast('Console locked');
  }

  async refreshAll(manual = false) {
    if (this.isFetching || !this._getToken()) return;
    this.isFetching = true;
    const icon = document.querySelector('#refreshBtn .spin-icon');
    if (icon) icon.classList.add('spinning');
    this._setSyncState('Syncing…', 'online');
    try {
      const [cfgRes, telRes, fbRes, healthRes] = await Promise.allSettled([
        fetch(this._api('/config/admin'), { headers: this._headers(false), cache: 'no-store' }),
        fetch(this._api('/telemetry'), { headers: this._headers(false), cache: 'no-store' }),
        fetch(this._api('/feedback?limit=200'), { headers: this._headers(false), cache: 'no-store' }),
        fetch(this._api('/health'), { headers: { Accept: 'application/json' }, cache: 'no-store' }),
      ]);

      for (const r of [cfgRes, telRes, fbRes]) {
        if (r.status === 'fulfilled' && r.value.status === 401) {
          this.lockPortal();
          this._toast('Session expired. Sign in again.', 'error');
          return;
        }
      }

      if (cfgRes.status === 'fulfilled' && cfgRes.value.ok) {
        const data = await cfgRes.value.json();
        this.config = {
          ...this._defaultConfig(),
          ...data,
          feature_flags: { ...DEFAULT_FLAGS, ...(data.feature_flags || {}) },
        };
        this._persistConfig();
        if (!this._isDirty()) this._populateControls();
        this._renderBans();
        this._renderBanners();
      }
      if (telRes.status === 'fulfilled' && telRes.value.ok) {
        const rows = await telRes.value.json();
        this.records = Array.isArray(rows) ? rows : [];
      }
      if (fbRes.status === 'fulfilled' && fbRes.value.ok) {
        const data = await fbRes.value.json();
        this.feedback = Array.isArray(data.feedback) ? data.feedback : [];
      }
      if (healthRes.status === 'fulfilled' && healthRes.value.ok) {
        this.health = await healthRes.value.json();
        this._renderHealth();
      }

      this._populateVersionFilter();
      this._renderOverview();
      this._applyFilters();
      this._renderFeedback();
      this._updateNavBadges();
      if (this.inspectedId && document.getElementById('deviceInspector').classList.contains('open')) {
        this._openInspector(this.inspectedId);
      }
      const hadError =
        cfgRes.status !== 'fulfilled' || !cfgRes.value.ok ||
        telRes.status !== 'fulfilled' || !telRes.value.ok;
      const clock = new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' });
      this._setSyncState(hadError ? `Partial sync ${clock}` : `Live · ${clock}`, hadError ? 'error' : 'online');
      this._startPolling();
      if (manual) this._toast(hadError ? 'Some data failed to refresh' : 'Fleet data refreshed', hadError ? 'error' : 'success');
    } catch (_) {
      this._setSyncState('Sync failed', 'error');
      this._toast('Failed to refresh fleet data', 'error');
    } finally {
      this.isFetching = false;
      if (icon) icon.classList.remove('spinning');
    }
  }

  _updateNavBadges() {
    const prodCount = this.records.filter(r => r && !r.is_test).length;
    document.getElementById('navFleetCount').textContent = String(prodCount);
    const banCount = (this.config.banned_devices || []).length + (this.config.banned_students || []).length;
    const banEl = document.getElementById('navBanCount');
    banEl.textContent = String(banCount);
    banEl.hidden = banCount === 0;
    const fbNew = this.feedback.filter(f => f.status === 'new').length;
    const fbEl = document.getElementById('navFeedbackCount');
    fbEl.textContent = String(fbNew);
    fbEl.hidden = fbNew === 0;
  }

  _renderBanners() {
    const maint = Boolean(this.config.maintenance_mode);
    document.getElementById('maintenanceBanner').hidden = !maint;
    document.getElementById('maintenanceBannerMsg').textContent = this.config.maintenance_message || 'Maintenance active';
    document.getElementById('otaPausedBanner').hidden = !this.config.pause_updates;
  }

  _renderOverview() {
    const prod = this.records.filter(r => r && !r.is_test);
    const now = Date.now();
    const day = 86_400_000;
    const versionCounts = {};
    const osCounts = {};
    const layoutCounts = {};
    const themeCounts = {};
    const sectionCounts = {};
    const dayBuckets = new Array(7).fill(0);
    const goalBuckets = [0, 0, 0, 0, 0]; // <50, 50-69, 70-79, 80-89, 90-100
    let active24 = 0, active7 = 0, modernOs = 0;
    let syncReported = 0, syncOk = 0;
    let v2Count = 0, lockOn = 0, notifOn = 0, widgetOn = 0;
    let goalSum = 0, goalCount = 0;

    for (const r of prod) {
      const ts = new Date(r.timestamp || r.server_received_at || 0).getTime();
      const age = now - ts;
      if (ts > 0 && age < day) active24++;
      if (ts > 0 && age < day * 7) {
        active7++;
        const idx = 6 - Math.min(6, Math.max(0, Math.floor(age / day)));
        dayBuckets[idx]++;
      }
      const ver = r.app_version || 'Unknown';
      versionCounts[ver] = (versionCounts[ver] || 0) + 1;
      const osRaw = String(r.os_version || 'Unknown');
      const osKey = osRaw.split('.')[0].slice(0, 16) || 'Unknown';
      osCounts[osKey] = (osCounts[osKey] || 0) + 1;
      if (/Android\s*(14|15|16|17)/i.test(osRaw) || Number(r.sdk_int) >= 34) modernOs++;

      if (r.home_layout) { v2Count++; layoutCounts[r.home_layout] = (layoutCounts[r.home_layout] || 0) + 1; }
      if (r.theme_mode) themeCounts[r.theme_mode] = (themeCounts[r.theme_mode] || 0) + 1;
      if (r.section) sectionCounts[r.section] = (sectionCounts[r.section] || 0) + 1;
      if (r.app_lock_enabled === true) lockOn++;
      if (r.notifications_enabled === true) notifOn++;
      if (r.widget_enabled === true) widgetOn++;
      if (typeof r.last_sync_ok === 'boolean') { syncReported++; if (r.last_sync_ok) syncOk++; }
      if (typeof r.attendance_goal === 'number') {
        const g = r.attendance_goal;
        goalSum += g; goalCount++;
        if (g < 50) goalBuckets[0]++;
        else if (g < 70) goalBuckets[1]++;
        else if (g < 80) goalBuckets[2]++;
        else if (g < 90) goalBuckets[3]++;
        else goalBuckets[4]++;
      }
    }

    const verKeys = Object.keys(versionCounts).sort(compareSemverDesc);
    const latest = this.config.latest_version_name || verKeys[0] || '—';
    const latestCount = latest !== '—' ? (versionCounts[latest] || 0) : 0;
    const adoptPct = prod.length ? Math.round((latestCount / prod.length) * 100) : 0;
    const restricted = (this.config.banned_devices || []).length + (this.config.banned_students || []).length;
    const fbNew = this.feedback.filter(f => f.status === 'new').length;

    document.getElementById('kpiTotal').textContent = String(prod.length);
    document.getElementById('kpiTotalSub').textContent = `${this.records.length - prod.length} test pings excluded`;
    document.getElementById('kpiActive24').textContent = String(active24);
    document.getElementById('kpiActive7').textContent = `7-day active: ${active7}`;
    document.getElementById('kpiLatestVer').textContent = latest === '—' ? '—' : `v${String(latest).replace(/^v/, '')}`;
    document.getElementById('kpiAdoption').textContent = `${adoptPct}% on latest (${latestCount})`;
    document.getElementById('kpiSyncHealth').textContent = syncReported ? `${Math.round((syncOk / syncReported) * 100)}%` : '—';
    document.getElementById('kpiSyncSub').textContent = syncReported ? `${syncOk}/${syncReported} synced cleanly` : 'Awaiting v2.0 signals';
    document.getElementById('kpiRestricted').textContent = String(restricted);
    document.getElementById('kpiRestrictedSub').textContent = `${(this.config.banned_devices || []).length} devices · ${(this.config.banned_students || []).length} accounts`;
    document.getElementById('kpiFeedbackNew').textContent = String(fbNew);
    document.getElementById('kpiFeedbackTotal').textContent = `Total: ${this.feedback.length}`;
    document.getElementById('modernOsShare').textContent = prod.length ? `${Math.round((modernOs / prod.length) * 100)}% API 34+` : 'API 34+';
    document.getElementById('activitySummary').textContent = `${active7} active in 7d`;
    document.getElementById('avgGoalPill').textContent = goalCount ? `Avg ${Math.round(goalSum / goalCount)}%` : 'Avg —';

    this._renderSparkBars('activityChart', dayBuckets, Array.from({ length: 7 }, (_, i) => {
      const d = new Date(now - (6 - i) * day);
      return d.toLocaleDateString([], { weekday: 'short' });
    }));
    this._renderBarList('versionBars', verKeys.slice(0, 6).map(k => [k, versionCounts[k]]), prod.length, 'No version telemetry yet.');
    this._renderBarList('osBars', Object.entries(osCounts).sort((a, b) => b[1] - a[1]).slice(0, 6), prod.length, 'No OS telemetry yet.');
    this._renderBarList('layoutBars', Object.entries(layoutCounts).sort((a, b) => b[1] - a[1]), v2Count || prod.length, 'Populates once v2.0 devices check in.');
    this._renderBarList('sectionBars', Object.entries(sectionCounts).sort((a, b) => b[1] - a[1]).slice(0, 6), prod.length, 'No section telemetry yet.');
    this._renderSparkBars('goalChart', goalBuckets, ['<50%', '50-69', '70-79', '80-89', '90+']);

    const prefRows = [];
    if (v2Count > 0 || prod.some(r => typeof r.app_lock_enabled === 'boolean' || typeof r.notifications_enabled === 'boolean')) {
      const denom = prod.length || 1;
      prefRows.push(['Biometric app lock', lockOn]);
      prefRows.push(['Notifications on', notifOn]);
      prefRows.push(['Home widget active', widgetOn]);
      Object.entries(themeCounts).forEach(([t, c]) => prefRows.push([`Theme: ${t}`, c]));
      this._renderBarList('prefsBreakdown', prefRows, denom, 'No preference signals yet.', true);
    } else {
      this._renderBarList('prefsBreakdown', [], 0, 'Populates once v2.0 devices check in.');
    }
  }

  _renderBarList(elId, entries, total, emptyMsg, honey = false) {
    const el = document.getElementById(elId);
    if (!entries.length) {
      el.innerHTML = `<div class="chart-empty">${escapeHtml(emptyMsg)}</div>`;
      return;
    }
    el.innerHTML = entries.map(([label, count]) => {
      const pct = total > 0 ? Math.round((count / total) * 100) : 0;
      return `
        <div class="bar-row">
          <div class="bar-meta">
            <strong>${escapeHtml(label)}</strong>
            <span>${count} (${pct}%)</span>
          </div>
          <div class="bar-track"><div class="bar-fill ${honey ? 'bar-fill-honey' : ''}" style="width:${pct}%"></div></div>
        </div>`;
    }).join('');
  }

  _renderSparkBars(elId, values, labels) {
    const el = document.getElementById(elId);
    const max = Math.max(...values, 0);
    if (max === 0) {
      el.innerHTML = '<div class="chart-empty">No data recorded yet.</div>';
      return;
    }
    const w = 420, h = 132, padB = 22, barAreaH = h - padB - 18;
    const slot = w / values.length;
    const bw = Math.min(38, slot * 0.58);
    const rects = values.map((v, i) => {
      const bh = Math.max(4, Math.round((v / max) * barAreaH));
      const x = i * slot + (slot - bw) / 2;
      const y = h - padB - bh;
      return `
        <rect x="${x}" y="${y}" width="${bw}" height="${bh}" rx="6" fill="var(--accent)" opacity="${v ? 0.92 : 0.16}" />
        <text x="${x + bw / 2}" y="${y - 5}" text-anchor="middle" font-size="10.5" font-weight="700" fill="var(--ink-muted)">${v || ''}</text>
        <text x="${x + bw / 2}" y="${h - 6}" text-anchor="middle" font-size="10.5" fill="var(--ink-subtle)">${escapeHtml(labels[i])}</text>`;
    }).join('');
    el.innerHTML = `<svg viewBox="0 0 ${w} ${h}" role="img" aria-label="Distribution chart">${rects}</svg>`;
  }

  _populateVersionFilter() {
    const sel = document.getElementById('versionFilter');
    const cur = sel.value;
    const versions = Array.from(new Set(this.records.map(r => r.app_version).filter(Boolean))).sort(compareSemverDesc);
    sel.innerHTML = '<option value="ALL">All versions</option>' +
      versions.map(v => `<option value="${escapeHtml(v)}">${escapeHtml(v)}</option>`).join('');
    if (versions.includes(cur)) sel.value = cur;
  }

  _setFleetMode(mode) {
    this.fleetMode = mode;
    document.getElementById('tableViewBtn').classList.toggle('active', mode === 'table');
    document.getElementById('cardViewBtn').classList.toggle('active', mode === 'cards');
    document.getElementById('tableContainer').hidden = mode !== 'table';
    document.getElementById('studentCardGrid').hidden = mode !== 'cards';
    this._renderFleet();
  }

  _applyFilters() {
    const q = (document.getElementById('fleetSearch').value || '').trim().toLowerCase();
    const st = document.getElementById('statusFilter').value;
    const ver = document.getElementById('versionFilter').value;
    const lay = document.getElementById('layoutFilter').value;
    const dayAgo = Date.now() - 86_400_000;
    const devBans = new Set((this.config.banned_devices || []).map(d => String(d).trim().toLowerCase()));
    const stuBans = new Set((this.config.banned_students || []).map(s => String(s).trim()));
    const minVc = Number(this.config.min_version_code) || 1;

    this.filtered = this.records.filter(r => {
      if (ver !== 'ALL' && r.app_version !== ver) return false;
      if (lay !== 'ALL' && r.home_layout !== lay) return false;
      if (q) {
        const hay = `${this._displayName(r)} ${r.student_id || ''} ${r.device_id || ''} ${r.device_model || ''} ${r.section || ''} ${r.os_version || ''}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      const ts = new Date(r.timestamp || r.server_received_at || 0).getTime();
      const devBan = r.device_id && devBans.has(String(r.device_id).trim().toLowerCase());
      const stuBan = r.student_id && stuBans.has(String(r.student_id).trim());
      if (st === 'ACTIVE' && ts < dayAgo) return false;
      if (st === 'IDLE' && ts >= dayAgo) return false;
      if (st === 'REVOKED_DEVICE' && !devBan) return false;
      if (st === 'BANNED_STUDENT' && !stuBan) return false;
      if (st === 'OUTDATED' && !(Number(r.version_code) > 0 && Number(r.version_code) < minVc)) return false;
      if (st === 'SYNC_ERROR' && r.last_sync_ok !== false) return false;
      return true;
    });

    const dir = this.sortDir === 'asc' ? 1 : -1;
    this.filtered.sort((a, b) => {
      if (this.sortCol === 'timestamp') {
        return (new Date(a.timestamp || a.server_received_at || 0) - new Date(b.timestamp || b.server_received_at || 0)) * dir;
      }
      if (this.sortCol === 'app_version') return compareSemverDesc(a.app_version, b.app_version) * (dir * -1);
      if (this.sortCol === 'student_id') return ((Number(a.student_id) || 0) - (Number(b.student_id) || 0)) * dir;
      return String(a[this.sortCol] || '').localeCompare(String(b[this.sortCol] || '')) * dir;
    });
    this._renderFleet();
  }

  _renderFleet() {
    const total = this.filtered.length;
    const maxPage = Math.max(1, Math.ceil(total / PAGE_SIZE));
    if (this.page > maxPage) this.page = maxPage;
    const slice = this.filtered.slice((this.page - 1) * PAGE_SIZE, this.page * PAGE_SIZE);

    document.getElementById('tableCount').textContent = `${total} device${total === 1 ? '' : 's'}`;
    document.getElementById('pageIndicator').textContent = `Page ${this.page} of ${maxPage}`;
    document.getElementById('prevPageBtn').disabled = this.page <= 1;
    document.getElementById('nextPageBtn').disabled = this.page >= maxPage;

    const devBans = new Set((this.config.banned_devices || []).map(d => String(d).trim().toLowerCase()));
    const stuBans = new Set((this.config.banned_students || []).map(s => String(s).trim()));
    const dayAgo = Date.now() - 86_400_000;
    const minVc = Number(this.config.min_version_code) || 1;

    if (this.fleetMode === 'table') {
      const tbody = document.getElementById('tableBody');
      if (!slice.length) {
        tbody.innerHTML = '<tr><td colspan="10" class="empty-row">No devices match these filters.</td></tr>';
        return;
      }
      tbody.innerHTML = slice.map(r => {
        const name = this._displayName(r);
        const initials = name.replace(/^Student #/, '').split(/\s+/).map(p => p[0] || '').join('').slice(0, 2).toUpperCase() || 'ST';
        const did = String(r.device_id || '').trim();
        const sid = r.student_id ? parseInt(r.student_id, 10) : null;
        const devBan = did && devBans.has(did.toLowerCase());
        const stuBan = sid && stuBans.has(String(sid));
        const ts = new Date(r.timestamp || r.server_received_at || 0).getTime();
        const online = ts >= dayAgo;
        const outdated = Number(r.version_code) > 0 && Number(r.version_code) < minVc;
        const prefs = r.home_layout || r.theme_mode ? `${r.home_layout || '--'} / ${r.theme_mode || '--'}` : '--';
        return `
          <tr data-inspect-id="${escapeHtml(did)}">
            <td><div class="user-cell"><span class="avatar">${escapeHtml(initials)}</span><div><strong>${escapeHtml(name)}</strong><small>${escapeHtml(did.slice(0, 14))}${did.length > 14 ? '…' : ''}</small></div></div></td>
            <td class="mono">${sid || '--'}</td>
            <td><span class="badge badge-plain">${escapeHtml(r.app_version || '--')}</span>${outdated ? ' <span class="badge badge-warn">Old</span>' : ''}</td>
            <td>${escapeHtml(r.device_model || 'Unknown')}</td>
            <td>${escapeHtml(r.os_version || '--')}</td>
            <td class="muted">${escapeHtml(prefs)}</td>
            <td class="mono">${typeof r.attendance_goal === 'number' ? `${r.attendance_goal}%` : '--'}</td>
            <td class="muted">${ts > 0 ? escapeHtml(this._timeAgo(ts)) : 'Never'}</td>
            <td>
              ${devBan ? '<span class="badge badge-danger">Revoked</span>' : `<span class="badge ${online ? 'badge-online' : ''}">${online ? 'Active' : 'Idle'}</span>`}
              ${stuBan ? ' <span class="badge badge-danger">Acct banned</span>' : ''}
            </td>
            <td class="align-right">
              ${did ? `<button type="button" class="btn btn-sm ${devBan ? 'btn-success' : 'btn-danger'}" data-action="device-ban" data-device-id="${escapeHtml(did)}" data-ban-op="${devBan ? 'unban' : 'ban'}">${devBan ? 'Restore' : 'Revoke'}</button>` : ''}
            </td>
          </tr>`;
      }).join('');
    } else {
      const grid = document.getElementById('studentCardGrid');
      if (!slice.length) {
        grid.innerHTML = '<div class="empty-state">No devices match these filters.</div>';
        return;
      }
      grid.innerHTML = slice.map(r => {
        const name = this._displayName(r);
        const did = String(r.device_id || '').trim();
        const devBan = did && devBans.has(did.toLowerCase());
        const ts = new Date(r.timestamp || r.server_received_at || 0).getTime();
        const online = ts >= dayAgo;
        return `
          <article class="device-card" data-inspect-id="${escapeHtml(did)}">
            <div class="panel-head" style="margin-bottom:0;">
              <div><strong>${escapeHtml(name)}</strong><div class="mono muted">#${r.student_id || '--'}</div></div>
              ${devBan ? '<span class="badge badge-danger">Revoked</span>' : `<span class="badge ${online ? 'badge-online' : ''}">${online ? 'Active' : 'Idle'}</span>`}
            </div>
            <dl class="device-card-meta">
              <div><dt>Version</dt><dd>${escapeHtml(r.app_version || '--')}</dd></div>
              <div><dt>Last seen</dt><dd>${ts > 0 ? escapeHtml(this._timeAgo(ts)) : 'Never'}</dd></div>
              <div><dt>Device</dt><dd>${escapeHtml(r.device_model || 'Unknown')}</dd></div>
              <div><dt>Layout / Goal</dt><dd>${escapeHtml(r.home_layout || '--')} · ${typeof r.attendance_goal === 'number' ? `${r.attendance_goal}%` : '--'}</dd></div>
            </dl>
          </article>`;
      }).join('');
    }
  }

  _openInspector(deviceId) {
    const r = this.records.find(x => String(x.device_id || '') === deviceId);
    if (!r) return;
    this.inspectedId = deviceId;
    const devBans = new Set((this.config.banned_devices || []).map(d => String(d).trim().toLowerCase()));
    const stuBans = new Set((this.config.banned_students || []).map(s => String(s).trim()));
    const did = String(r.device_id || '').trim();
    const sid = r.student_id ? parseInt(r.student_id, 10) : null;
    const devBan = did && devBans.has(did.toLowerCase());
    const stuBan = sid && stuBans.has(String(sid));
    const fields = [
      ['Student ID', sid || '--'],
      ['Section / Semester', [r.section, r.semester].filter(Boolean).join(' · ') || '--'],
      ['App version', `${r.app_version || '--'} (code ${r.version_code || r.app_version_code || '--'})`],
      ['Device model', r.device_model || '--'],
      ['OS / SDK / ABI', [r.os_version, r.sdk_int ? `API ${r.sdk_int}` : '', r.abi].filter(Boolean).join(' · ') || '--'],
      ['Home layout', r.home_layout || '--'],
      ['Theme / Palette', [r.theme_mode, r.palette_id].filter(Boolean).join(' · ') || '--'],
      ['Attendance goal', typeof r.attendance_goal === 'number' ? `${r.attendance_goal}%` : '--'],
      ['Biometric app lock', typeof r.app_lock_enabled === 'boolean' ? (r.app_lock_enabled ? 'Enabled' : 'Off') : '--'],
      ['Notifications', typeof r.notifications_enabled === 'boolean' ? (r.notifications_enabled ? 'Enabled' : 'Off') : '--'],
      ['Install source', r.install_source || '--'],
      ['Last sync health', typeof r.last_sync_ok === 'boolean' ? (r.last_sync_ok ? 'Healthy' : 'Errors') : '--'],
      ['Last heartbeat', r.timestamp ? new Date(r.timestamp).toLocaleString() : '--'],
      ['Test ping', r.is_test ? 'Yes' : 'No'],
    ];

    document.getElementById('inspTitle').textContent = this._displayName(r);
    document.getElementById('inspSub').textContent = did;
    document.getElementById('inspectorBody').innerHTML = `
      <div class="btn-row">
        <button type="button" class="btn btn-sm ${devBan ? 'btn-success' : 'btn-danger'}" data-action="device-ban" data-device-id="${escapeHtml(did)}" data-ban-op="${devBan ? 'unban' : 'ban'}">${devBan ? 'Restore device' : 'Revoke device'}</button>
        ${sid ? `<button type="button" class="btn btn-sm ${stuBan ? 'btn-success' : 'btn-danger'}" data-action="student-ban" data-student-id="${sid}" data-ban-op="${stuBan ? 'unban' : 'ban'}">${stuBan ? 'Unban account' : 'Ban account'}</button>` : ''}
        <button type="button" class="btn btn-sm btn-quiet" data-action="copy" data-copy-val="${escapeHtml(did)}" data-copy-label="Device UUID">Copy UUID</button>
        <button type="button" class="btn btn-sm btn-danger" data-action="delete-tel" data-device-id="${escapeHtml(did)}">Delete</button>
      </div>
      <dl class="spec-list">${fields.map(([k, v]) => `<div><dt>${escapeHtml(k)}</dt><dd>${escapeHtml(v)}</dd></div>`).join('')}</dl>`;

    document.getElementById('deviceInspector').classList.add('open');
    document.getElementById('deviceInspector').setAttribute('aria-hidden', 'false');
    document.getElementById('inspectorBackdrop').classList.add('open');
  }

  _closeDrawers() {
    ['deviceInspector', 'fbModal'].forEach(id => {
      const el = document.getElementById(id);
      el.classList.remove('open');
      el.setAttribute('aria-hidden', 'true');
    });
    document.getElementById('inspectorBackdrop').classList.remove('open');
    document.getElementById('fbBackdrop').classList.remove('open');
  }

  _populateControls() {
    const c = this.config;
    document.getElementById('cfgMinVersion').value = c.min_version_code ?? 1;
    document.getElementById('cfgRecVersion').value = c.min_recommended_version_code ?? 0;
    document.getElementById('cfgLatestVersion').value = c.latest_version_name || '';
    document.getElementById('cfgOtaChannel').value = c.ota_channel || 'stable';
    document.getElementById('cfgDownloadUrl').value = c.download_url || '';
    document.getElementById('cfgSha256').value = c.sha256 || '';
    document.getElementById('cfgPauseUpdates').checked = Boolean(c.pause_updates);
    document.getElementById('cfgBroadcastNotice').value = c.broadcast_notice || '';
    document.getElementById('cfgBroadcastSeverity').value = c.broadcast_severity || 'info';
    document.getElementById('cfgBroadcastExpires').value = this._toLocalDatetimeValue(c.broadcast_expires_at);
    document.getElementById('cfgNotificationsEnabled').checked = c.notifications_enabled !== false;
    document.getElementById('cfgTelemetryEnabled').checked = c.telemetry_enabled !== false;
    document.getElementById('cfgFeedbackEnabled').checked = c.feedback_enabled !== false;
    document.getElementById('cfgMaintenanceMode').checked = Boolean(c.maintenance_mode);
    document.getElementById('cfgSyncInterval').value = c.force_refresh_interval_min ?? 60;
    document.getElementById('cfgDefaultGoal').value = c.default_goal ?? 75;
    document.getElementById('cfgSupportUrl').value = c.support_url || '';
    document.getElementById('cfgMaintenanceMessage').value = c.maintenance_message || '';
    const flags = { ...DEFAULT_FLAGS, ...(c.feature_flags || {}) };
    Object.keys(DEFAULT_FLAGS).forEach(k => {
      document.getElementById(`flag_${k}`).checked = Boolean(flags[k]);
    });
    this.savedConfigJson = JSON.stringify(this._readControlsPayload());
    document.getElementById('jsonPreview').textContent = JSON.stringify(this.config, null, 2);
  }

  _toLocalDatetimeValue(iso) {
    if (!iso) return '';
    const d = new Date(iso);
    if (!Number.isFinite(d.getTime())) return '';
    const pad = n => String(n).padStart(2, '0');
    return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
  }

  _readIntOr(raw, fallback) {
    const trimmed = String(raw ?? '').trim();
    if (!trimmed) return fallback;
    const n = parseInt(trimmed, 10);
    return Number.isNaN(n) ? fallback : n;
  }

  _readControlsPayload() {
    const expRaw = document.getElementById('cfgBroadcastExpires').value;
    const flags = {};
    Object.keys(DEFAULT_FLAGS).forEach(k => { flags[k] = document.getElementById(`flag_${k}`).checked; });
    return {
      min_version_code: Math.max(0, this._readIntOr(document.getElementById('cfgMinVersion').value, 1)),
      min_recommended_version_code: Math.max(0, this._readIntOr(document.getElementById('cfgRecVersion').value, 0)),
      latest_version_name: document.getElementById('cfgLatestVersion').value.trim() || null,
      ota_channel: document.getElementById('cfgOtaChannel').value,
      download_url: document.getElementById('cfgDownloadUrl').value.trim() || null,
      sha256: document.getElementById('cfgSha256').value.trim() || null,
      pause_updates: document.getElementById('cfgPauseUpdates').checked,
      broadcast_notice: document.getElementById('cfgBroadcastNotice').value.trim() || null,
      broadcast_severity: document.getElementById('cfgBroadcastSeverity').value,
      broadcast_expires_at: expRaw ? new Date(expRaw).toISOString() : null,
      notifications_enabled: document.getElementById('cfgNotificationsEnabled').checked,
      telemetry_enabled: document.getElementById('cfgTelemetryEnabled').checked,
      feedback_enabled: document.getElementById('cfgFeedbackEnabled').checked,
      maintenance_mode: document.getElementById('cfgMaintenanceMode').checked,
      force_refresh_interval_min: Math.min(1440, Math.max(15, this._readIntOr(document.getElementById('cfgSyncInterval').value, 60))),
      default_goal: Math.min(100, Math.max(0, this._readIntOr(document.getElementById('cfgDefaultGoal').value, 75))),
      support_url: document.getElementById('cfgSupportUrl').value.trim() || null,
      maintenance_message: document.getElementById('cfgMaintenanceMessage').value.trim() || 'Lloyd ERP service is currently undergoing routine maintenance.',
      feature_flags: flags,
    };
  }

  _isDirty() {
    if (!this.savedConfigJson) return false;
    return JSON.stringify(this._readControlsPayload()) !== this.savedConfigJson;
  }

  _updateDirtyState() {
    const dirty = this._isDirty();
    const bar = document.getElementById('saveBar');
    bar.classList.toggle('is-dirty', dirty);
    document.getElementById('saveBarText').textContent = dirty ? 'Unsaved changes ready to deploy' : 'All settings synced';
    document.getElementById('revertConfigBtn').disabled = !dirty;
  }

  async _saveControls() {
    const payload = this._readControlsPayload();
    const btn = document.getElementById('saveConfigBtn');
    btn.disabled = true;
    btn.textContent = 'Deploying…';
    try {
      const res = await fetch(this._api('/config'), {
        method: 'POST',
        headers: this._headers(true),
        body: JSON.stringify(payload),
      });
      if (res.status === 401) { this.lockPortal(); return; }
      const data = await res.json().catch(() => ({}));
      if (!res.ok) { this._toast(data.error || `Save failed (HTTP ${res.status})`, 'error'); return; }
      this.config = { ...this.config, ...(data.config || payload) };
      this._persistConfig();
      this._populateControls();
      this._renderBanners();
      this._updateDirtyState();
      this._toast('App controls deployed', 'success');
    } catch (_) {
      this._toast('Network error saving config', 'error');
    } finally {
      btn.disabled = false;
      btn.textContent = 'Save & deploy';
    }
  }

  async _quickPatchConfig(patch, okMsg) {
    try {
      const res = await fetch(this._api('/config'), {
        method: 'POST',
        headers: this._headers(true),
        body: JSON.stringify(patch),
      });
      if (res.status === 401) { this.lockPortal(); return; }
      const data = await res.json().catch(() => ({}));
      if (!res.ok) { this._toast(data.error || 'Update failed', 'error'); return; }
      this.config = { ...this.config, ...(data.config || patch) };
      this._persistConfig();
      this._populateControls();
      this._renderBanners();
      this._updateDirtyState();
      this._toast(okMsg, 'success');
    } catch (_) {
      this._toast('Network error updating setting', 'error');
    }
  }

  async _syncGitHub() {
    try {
      const res = await fetch(this._api('/ota?current_version=0.0.0'), { headers: { Accept: 'application/json' } });
      if (!res.ok) throw new Error();
      const data = await res.json();
      if (data.latest_version) document.getElementById('cfgLatestVersion').value = data.latest_version;
      if (data.download_url) document.getElementById('cfgDownloadUrl').value = data.download_url;
      if (data.sha256) document.getElementById('cfgSha256').value = data.sha256;
      this._updateDirtyState();
      this._toast(`Synced GitHub release v${data.latest_version || '?'}`, 'success');
    } catch (_) {
      this._toast('Could not fetch live GitHub release', 'error');
    }
  }

  _quickManualBan(action) {
    const type = document.getElementById('quickBanType').value;
    const raw = (document.getElementById('quickBanInput').value || '').trim();
    if (!raw) { this._toast('Enter a Device UUID or Student ID', 'error'); return; }
    if (type === 'STUDENT') {
      if (!/^\d+$/.test(raw) || Number(raw) <= 0) { this._toast('Student ID must be a positive integer', 'error'); return; }
      this._mutateBan({ studentId: Number(raw), action });
    } else {
      this._mutateBan({ deviceId: raw, action });
    }
  }

  async _mutateBan({ deviceId = null, studentId = null, action }) {
    try {
      const body = { action };
      if (deviceId) body.device_id = deviceId;
      if (studentId) body.student_id = studentId;
      const res = await fetch(this._api('/ban'), {
        method: 'POST',
        headers: this._headers(true),
        body: JSON.stringify(body),
      });
      if (res.status === 401) { this.lockPortal(); return; }
      const data = await res.json().catch(() => ({}));
      if (!res.ok) { this._toast(data.error || 'Ban update failed', 'error'); return; }
      if (action === 'unban' && ((deviceId && data.is_device_banned) || (studentId && data.is_student_banned))) {
        this._toast('Restore did not persist on server. Please retry.', 'error');
        return;
      }
      this.config.banned_devices = data.banned_devices || [];
      this.config.banned_students = data.banned_students || [];
      this._persistConfig();
      this._renderBans();
      this._renderOverview();
      this._applyFilters();
      this._updateNavBadges();
      if (this.inspectedId && document.getElementById('deviceInspector').classList.contains('open')) {
        this._openInspector(this.inspectedId);
      }
      this._toast(action === 'ban' ? 'Restriction applied' : 'Access restored', action === 'ban' ? 'error' : 'success');
    } catch (_) {
      this._toast('Network error updating restriction', 'error');
    }
  }

  _renderBans() {
    const devs = this.config.banned_devices || [];
    const stus = this.config.banned_students || [];
    document.getElementById('bannedDevCount').textContent = String(devs.length);
    document.getElementById('bannedStudentCount').textContent = String(stus.length);
    document.getElementById('bannedDevChips').innerHTML = devs.length
      ? devs.map(d => `<span class="ban-chip">${escapeHtml(String(d))}<button type="button" data-action="device-ban" data-device-id="${escapeHtml(String(d))}" aria-label="Restore device">×</button></span>`).join('')
      : '<span class="muted">No devices currently revoked.</span>';
    document.getElementById('bannedStudentChips').innerHTML = stus.length
      ? stus.map(s => `<span class="ban-chip">#${parseInt(s, 10)}<button type="button" data-action="student-ban" data-student-id="${parseInt(s, 10)}" aria-label="Unban student">×</button></span>`).join('')
      : '<span class="muted">No student accounts currently banned.</span>';
  }

  async _deleteTelemetry(deviceId) {
    if (!deviceId || !confirm(`Delete telemetry record for ${deviceId}?`)) return;
    try {
      const res = await fetch(this._api(`/telemetry?device_id=${encodeURIComponent(deviceId)}`), {
        method: 'DELETE',
        headers: this._headers(false),
      });
      if (res.status === 401) { this.lockPortal(); return; }
      if (!res.ok) { this._toast('Delete failed', 'error'); return; }
      this.records = this.records.filter(r => String(r.device_id) !== deviceId);
      this._closeDrawers();
      this._renderOverview();
      this._applyFilters();
      this._updateNavBadges();
      this._toast('Record deleted', 'success');
    } catch (_) {
      this._toast('Network error deleting record', 'error');
    }
  }

  async _purgeTests() {
    if (!confirm('Purge all simulated test telemetry pings?')) return;
    try {
      const res = await fetch(this._api('/telemetry?purge=test'), {
        method: 'DELETE',
        headers: this._headers(false),
      });
      if (res.status === 401) { this.lockPortal(); return; }
      const data = await res.json().catch(() => ({}));
      if (!res.ok) { this._toast(data.error || 'Purge failed', 'error'); return; }
      this._toast(`Purged ${data.purged_count || 0} test ping(s)`, 'success');
      this.refreshAll();
    } catch (_) {
      this._toast('Network error purging tests', 'error');
    }
  }

  async _loadFeedback() {
    try {
      const res = await fetch(this._api('/feedback?limit=200'), { headers: this._headers(false) });
      if (res.status === 401) { this.lockPortal(); return; }
      if (res.ok) {
        const data = await res.json();
        this.feedback = Array.isArray(data.feedback) ? data.feedback : [];
        this._renderFeedback();
        this._updateNavBadges();
      }
    } catch (_) {
      this._toast('Failed to load feedback', 'error');
    }
  }

  _renderFeedback() {
    const q = (document.getElementById('fbSearch').value || '').trim().toLowerCase();
    const st = document.getElementById('fbStatusFilter').value;
    const cat = document.getElementById('fbCategoryFilter').value;
    document.getElementById('fbTotal').textContent = String(this.feedback.length);
    document.getElementById('fbNewCount').textContent = String(this.feedback.filter(f => f.status === 'new').length);
    document.getElementById('fbActionedCount').textContent = String(this.feedback.filter(f => f.status === 'actioned').length);
    document.getElementById('fbClosedCount').textContent = String(this.feedback.filter(f => f.status === 'closed').length);

    const rows = this.feedback.filter(f => {
      if (st && f.status !== st) return false;
      if (cat && f.category !== cat) return false;
      if (q && !`${f.message || ''} ${f.student_id || ''} ${f.admin_notes || ''}`.toLowerCase().includes(q)) return false;
      return true;
    });
    const container = document.getElementById('fbCards');
    const empty = document.getElementById('fbEmpty');
    if (!rows.length) { container.innerHTML = ''; empty.hidden = false; return; }
    empty.hidden = true;
    container.innerHTML = rows.map(f => `
      <div class="fb-row" data-fb-id="${escapeHtml(String(f.id))}">
        <div class="fb-row-head">
          <span class="badge ${f.status === 'new' ? 'badge-warn' : f.status === 'closed' ? 'badge-online' : ''}">${escapeHtml(f.status || 'new')}</span>
          <span class="badge badge-plain">${escapeHtml(f.category || 'general')}</span>
          ${f.student_id ? `<span class="mono">#${escapeHtml(f.student_id)}</span>` : ''}
          ${f.app_version ? `<span>v${escapeHtml(f.app_version)}</span>` : ''}
          <span class="push-right">${f.submitted_at ? escapeHtml(new Date(f.submitted_at).toLocaleString()) : ''}</span>
        </div>
        <div class="fb-msg">${escapeHtml(String(f.message || '').slice(0, 220))}${String(f.message || '').length > 220 ? '…' : ''}</div>
      </div>`).join('');
  }

  _openFeedbackDrawer(id) {
    const f = this.feedback.find(x => String(x.id) === String(id));
    if (!f) return;
    this.activeFbId = f.id;
    const safeId = escapeHtml(String(f.id));
    document.getElementById('fbModalContent').innerHTML = `
      <div class="btn-row">
        <span class="badge ${f.status === 'new' ? 'badge-warn' : f.status === 'closed' ? 'badge-online' : ''}">${escapeHtml(f.status)}</span>
        <span class="badge badge-plain">${escapeHtml(f.category)}</span>
      </div>
      <dl class="spec-list">
        <div><dt>Submitted</dt><dd>${f.submitted_at ? escapeHtml(new Date(f.submitted_at).toLocaleString()) : '--'}</dd></div>
        <div><dt>Student ID</dt><dd class="mono">${escapeHtml(f.student_id || '--')}</dd></div>
        <div><dt>App version</dt><dd>${escapeHtml(f.app_version || '--')}</dd></div>
        <div><dt>Device</dt><dd>${escapeHtml(f.device_model || '--')}</dd></div>
      </dl>
      <div class="panel" style="background:var(--bg);white-space:pre-wrap;">${escapeHtml(f.message || '')}</div>
      <div>
        <div class="kpi-label" style="margin-bottom:6px;">Set status</div>
        <div class="btn-row">
          ${['new', 'read', 'actioned', 'closed'].map(s => `<button type="button" class="btn btn-sm ${f.status === s ? 'btn-primary' : 'btn-quiet'}" data-fb-owner="${safeId}" data-fb-status="${s}">${s}</button>`).join('')}
        </div>
      </div>
      <label class="field">
        <span>Admin notes</span>
        <textarea id="fbNotesInput" rows="3">${escapeHtml(f.admin_notes || '')}</textarea>
      </label>
      <div class="btn-row">
        <button type="button" class="btn btn-primary" data-fb-save="${safeId}">Save notes</button>
        <button type="button" class="btn btn-danger" data-fb-del="${safeId}">Delete</button>
      </div>`;
    document.getElementById('fbModal').classList.add('open');
    document.getElementById('fbModal').setAttribute('aria-hidden', 'false');
    document.getElementById('fbBackdrop').classList.add('open');
  }

  async _patchFeedback(id, patch) {
    try {
      const res = await fetch(this._api(`/feedback?id=${encodeURIComponent(id)}`), {
        method: 'PATCH',
        headers: this._headers(true),
        body: JSON.stringify(patch),
      });
      if (res.status === 401) { this.lockPortal(); return; }
      const data = await res.json().catch(() => ({}));
      if (!res.ok) { this._toast(data.error || 'Update failed', 'error'); return; }
      const idx = this.feedback.findIndex(x => String(x.id) === String(id));
      if (idx !== -1 && data.feedback) this.feedback[idx] = data.feedback;
      this._renderFeedback();
      this._updateNavBadges();
      this._openFeedbackDrawer(id);
      this._toast('Feedback updated', 'success');
    } catch (_) {
      this._toast('Network error updating feedback', 'error');
    }
  }

  async _deleteFeedback(id) {
    if (!confirm('Delete this feedback entry permanently?')) return;
    try {
      const res = await fetch(this._api(`/feedback?id=${encodeURIComponent(id)}`), {
        method: 'DELETE',
        headers: this._headers(false),
      });
      if (res.status === 401) { this.lockPortal(); return; }
      if (!res.ok) { this._toast('Delete failed', 'error'); return; }
      this.feedback = this.feedback.filter(x => String(x.id) !== String(id));
      this._closeDrawers();
      this._renderFeedback();
      this._updateNavBadges();
      this._toast('Feedback deleted', 'success');
    } catch (_) {
      this._toast('Network error deleting feedback', 'error');
    }
  }

  async _loadHealth(notify = false) {
    try {
      const res = await fetch(this._api('/health'), { headers: { Accept: 'application/json' } });
      if (!res.ok) throw new Error();
      this.health = await res.json();
      this._renderHealth();
      if (notify) this._toast('Backend healthy', 'success');
    } catch (_) {
      document.getElementById('healthBadge').textContent = 'Offline';
      if (notify) this._toast('Health probe failed', 'error');
    }
  }

  _renderHealth() {
    const h = this.health;
    if (!h) return;
    document.getElementById('healthBadge').textContent = h.status || (h.ok ? 'online' : 'degraded');
    document.getElementById('hStore').textContent = h.store || (h.upstash_set ? 'upstash' : h.redis_url_set ? 'redis' : 'local');
    document.getElementById('hAuth').textContent = typeof h.admin_auth === 'boolean' ? (h.admin_auth ? 'Set' : 'Missing') : '--';
    document.getElementById('hGh').textContent = typeof h.github_token === 'boolean' ? (h.github_token ? 'Configured' : 'Public API') : '--';
    const up = Math.round(Number(h.uptime || h.uptime_s || 0));
    document.getElementById('hUptime').textContent = up > 3600 ? `${Math.floor(up / 3600)}h ${Math.floor((up % 3600) / 60)}m` : `${up}s`;
    document.getElementById('hTime').textContent = h.timestamp ? new Date(h.timestamp).toLocaleTimeString() : '--';
  }

  async _sendTestPing() {
    try {
      const id = `test-admin-${Date.now()}`;
      const res = await fetch(this._api('/telemetry'), {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          device_id: id,
          student_name: 'Test Ping',
          app_version: '2.0.0',
          version_code: 1081,
          os_version: 'Android 16',
          device_model: 'Admin Console Probe',
          home_layout: 'editorial',
          theme_mode: 'light',
          attendance_goal: 75,
          last_sync_ok: true,
          is_test: true,
        }),
      });
      if (!res.ok) { this._toast('Test ping rejected', 'error'); return; }
      this._toast('Test ping sent (tagged is_test)', 'success');
      this.refreshAll();
    } catch (_) {
      this._toast('Test ping failed', 'error');
    }
  }

  _toggleServer() {
    const isLocal = this.endpointUrl.includes('localhost') || this.endpointUrl.includes('127.0.0.1');
    const next = isLocal ? 'https://lloyd-erp-sand.vercel.app' : 'http://localhost:8080';
    if (window.location.protocol === 'https:' && next.startsWith('http://')) {
      this._toast('HTTPS console cannot connect to HTTP localhost', 'error');
      return;
    }
    this.endpointUrl = next;
    localStorage.setItem('telemetry_api_url', next);
    this._updateServerLabel();
    this._toast(`Switched to ${isLocal ? 'Cloud' : 'Local'}`);
    this.refreshAll();
  }

  _promptCustomServer() {
    const entered = prompt('Enter HTTPS API origin (or http://localhost:8080 for local dev):', this.endpointUrl);
    if (entered === null) return;
    const cleaned = entered.trim().replace(/\/+$/, '');
    if (!cleaned) {
      localStorage.removeItem('telemetry_api_url');
      this.endpointUrl = window.location.origin;
    } else {
      try {
        const u = new URL(cleaned);
        const isLocal = u.protocol === 'http:' && (u.hostname === 'localhost' || u.hostname === '127.0.0.1');
        if (u.protocol !== 'https:' && !isLocal) { this._toast('Must use HTTPS origin', 'error'); return; }
        if (u.username || u.password) { this._toast('Credentials not allowed in URL', 'error'); return; }
        this.endpointUrl = u.origin;
        localStorage.setItem('telemetry_api_url', u.origin);
      } catch (_) {
        this._toast('Invalid URL', 'error');
        return;
      }
    }
    this._updateServerLabel();
    this.refreshAll();
  }

  _exportCsv() {
    const header = ['Student', 'StudentID', 'DeviceUUID', 'Version', 'VersionCode', 'DeviceModel', 'OS', 'Section', 'Layout', 'Theme', 'Goal', 'AppLock', 'Notifications', 'LastSyncOK', 'LastActive'];
    const lines = [header.join(',')];
    for (const r of this.filtered) {
      lines.push([
        r.student_name || '', r.student_id || '', r.device_id || '', r.app_version || '', r.version_code || r.app_version_code || '',
        r.device_model || '', r.os_version || '', r.section || '', r.home_layout || '', r.theme_mode || '',
        typeof r.attendance_goal === 'number' ? r.attendance_goal : '',
        typeof r.app_lock_enabled === 'boolean' ? r.app_lock_enabled : '',
        typeof r.notifications_enabled === 'boolean' ? r.notifications_enabled : '',
        typeof r.last_sync_ok === 'boolean' ? r.last_sync_ok : '',
        r.timestamp || r.server_received_at || '',
      ].map(csvCell).join(','));
    }
    const blob = new Blob([lines.join('\n')], { type: 'text/csv;charset=utf-8' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = `lloyd_fleet_${new Date().toISOString().slice(0, 10)}.csv`;
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 500);
  }

  _downloadJson() {
    const blob = new Blob([JSON.stringify(this.config, null, 2)], { type: 'application/json' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = 'fleet_config.json';
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 500);
  }

  _copy(val, label) {
    navigator.clipboard?.writeText(String(val || ''))
      .then(() => this._toast(`${label || 'Value'} copied`, 'success'))
      .catch(() => this._toast('Clipboard unavailable', 'error'));
  }

  _displayName(r) {
    const raw = String((r && (r.student_name || r.studentName || r.name)) || '').trim();
    if (raw) return raw;
    const sid = r && r.student_id ? parseInt(r.student_id, 10) : 0;
    if (Number.isInteger(sid) && sid > 0) return `Student #${sid}`;
    return 'Unnamed device';
  }

  _timeAgo(ts) {
    const diff = Date.now() - ts;
    const m = Math.floor(diff / 60000);
    if (m < 1) return 'Just now';
    if (m < 60) return `${m}m ago`;
    const h = Math.floor(m / 60);
    if (h < 24) return `${h}h ago`;
    return `${Math.floor(h / 24)}d ago`;
  }
}

document.addEventListener('DOMContentLoaded', () => {
  window.lloydAdmin = new LloydAdminConsole();
});
