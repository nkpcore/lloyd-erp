/**
 * Lloyd ERP — Fleet Telemetry & Admin Governance Server
 * Uses Node stdlib plus optional `redis` dependency from package.json via api/lib/db.
 * ZERO HARDCODED VERSIONS / MOCK DATA.
 *
 * Routes
 * ──────
 * Public (no auth):
 *   GET  /health              → liveness + uptime + env check
 *   GET  /config              → public config (no ban lists)
 *   GET  /ota                 → update check (?current_version=X.Y.Z)
 *   GET  /ota/download        → redirect to latest APK asset (GitHub token required)
 *   POST /telemetry           → device heartbeat (rate-limited per device)
 *
 * Admin (Bearer / x-admin-key / body.admin_key):
 *   POST /auth                → verify admin creds (returns 200 OK, no secret echo)
 *   POST /config              → update public config fields (no ban array access)
 *   GET  /telemetry           → full telemetry records
 *   DELETE /telemetry         → delete or purge test records
 *   POST /ban                 → explicit ban/unban device or student
 *   GET  /stats               → aggregated fleet KPIs
 *   GET  /config/admin        → full config including ban lists
 */

'use strict';

const http  = require('http');
const fs    = require('fs');
const path  = require('path');

const PORT      = parseInt(process.env.PORT || '8080', 10);
const ADMIN_DIR = path.join(__dirname, 'web', 'admin');
const SERVER_START = Date.now();

const DEV_DEFAULT_AUTH = !process.env.ADMIN_PASSWORD
    && !process.env.VERCEL
    && process.env.NODE_ENV !== 'production'
    && process.env.ALLOW_DEV_DEFAULT_PASSWORD === '1';

const db                      = require('./api/lib/db');
const { verifyAdminAuth, issueToken } = require('./api/lib/auth');
const { getClientIp, checkRateLimit: checkSharedRateLimit } = require('./api/lib/rate-limit');
const accessCheckHandler      = require('./api/access-check');
const {
    cleanVersion,
    isNewerVersion,
    isValidOtaUrl,
    isSelfOtaLoopUrl,
    normalizeSha256,
    resolvePublicBaseUrl,
    pickApkAsset,
} = require('./api/lib/ota-utils');

// ── Helpers ──────────────────────────────────────────────────────────────────

const MIME = {
    '.html': 'text/html; charset=utf-8',
    '.css':  'text/css; charset=utf-8',
    '.js':   'application/javascript; charset=utf-8',
    '.json': 'application/json; charset=utf-8',
    '.svg':  'image/svg+xml',
    '.png':  'image/png',
    '.jpg':  'image/jpeg',
    '.ico':  'image/x-icon',
    '.txt':  'text/plain; charset=utf-8',
    '.woff2':'font/woff2',
};

function setCors(res) {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, DELETE, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers',
        'Content-Type, Authorization, Accept, x-admin-key, x-admin-password');
    res.setHeader('Cache-Control', 'no-store');
}

const CSP_POLICY = "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; font-src 'self' https://fonts.gstatic.com data:; img-src 'self' data: https:; connect-src 'self' https://erp.lloydcollege.in https://api.github.com https://lloyd-erp-sand.vercel.app; frame-ancestors 'none'";

function setSecurityHeaders(res) {
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('X-Frame-Options', 'DENY');
    res.setHeader('X-XSS-Protection', '1; mode=block');
    res.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin');
    res.setHeader('Content-Security-Policy', CSP_POLICY);
    res.setHeader('Permissions-Policy', 'geolocation=(), microphone=(), camera=()');
}

function json(res, status, data) {
    const body = JSON.stringify(data, null, 2);
    res.writeHead(status, {
        'Content-Type': 'application/json; charset=utf-8',
        'Content-Length': Buffer.byteLength(body),
    });
    res.end(body);
}

function parseBody(req) {
    return new Promise((resolve, reject) => {
        let raw = '';
        req.on('data', chunk => {
            raw += chunk;
            if (raw.length > 512_000) { req.destroy(); reject(new Error('Payload too large')); }
        });
        req.on('end', () => {
            if (!raw.trim()) return resolve({});
            try { resolve(JSON.parse(raw)); } catch { reject(new Error('Invalid JSON')); }
        });
        req.on('error', reject);
    });
}

function serveStatic(filePath, res) {
    fs.stat(filePath, (err, stats) => {
        if (err || !stats.isFile()) {
            res.writeHead(404, { 'Content-Type': 'text/plain' });
            res.end('404 Not Found');
            return;
        }
        const ext  = path.extname(filePath).toLowerCase();
        const mime = MIME[ext] || 'application/octet-stream';
        if (ext === '.html') {
            res.setHeader('Content-Security-Policy', CSP_POLICY);
        }
        res.writeHead(200, {
            'Content-Type':   mime,
            'Content-Length': stats.size,
            'Cache-Control':  'no-cache',
        });
        fs.createReadStream(filePath).pipe(res);
    });
}

// ── GitHub Release Cache ──────────────────────────────────────────────────────

let ghCache     = null;
let ghCacheTime = 0;
const GH_TTL    = 60_000; // 60 s

async function getGitHubRelease() {
    const now = Date.now();
    if (ghCache && now - ghCacheTime < GH_TTL) return ghCache;

    const token = process.env.GITHUB_TOKEN || process.env.GH_TOKEN;
    const repo  = process.env.GITHUB_REPOSITORY || 'nkpcore/lloyd-erp';
    const headers = {
        'User-Agent': 'LloydERP-Server',
        'Accept':     'application/vnd.github.v3+json',
    };
    if (token) headers['Authorization'] = `Bearer ${token}`;

    try {
        const resp = await fetch(`https://api.github.com/repos/${repo}/releases/latest`, {
            headers,
            signal: AbortSignal.timeout(2500),
        });
        if (!resp.ok) return ghCache; // serve stale on error
        const release  = await resp.json();
        const apk      = pickApkAsset(release.assets);
        const sha256Asset = (release.assets || []).find(a => String(a?.name || '').toLowerCase().endsWith('.sha256'));
        let sha256 = normalizeSha256(apk?.digest);
        if (!sha256 && sha256Asset && sha256Asset.browser_download_url && isValidOtaUrl(sha256Asset.browser_download_url)) {
            try {
                const hashResp = await fetch(sha256Asset.browser_download_url, {
                    headers: { 'User-Agent': 'LloydERP-Server' },
                    signal: AbortSignal.timeout(2000),
                });
                if (hashResp.ok) {
                    const text = await hashResp.text();
                    sha256 = normalizeSha256(text.trim().split(/\s+/)[0]);
                }
            } catch { /* ignore hash fetch error */ }
        }
        ghCache = {
            version:            cleanVersion(release.tag_name || release.name || ''),
            notes:              release.body || release.name || '',
            assetId:            apk?.id ?? null,
            assetUrl:           apk?.url ?? null,
            browserDownloadUrl: apk?.browser_download_url ?? null,
            publishedAt:        release.published_at || null,
            sha256:             sha256 || null,
        };
        ghCacheTime = now;
    } catch { /* serve stale or null */ }
    return ghCache;
}

// ── Rate limiter (telemetry POST, per device_id, memory only) ────────────────

const rateLimiter = new Map(); // device_id → last_hit_ms
const RATE_WINDOW = 30_000;   // 30 s per device
const MAX_RATE_ENTRIES = 5000;

function checkRateLimit(deviceId) {
    const now  = Date.now();
    if (rateLimiter.size > MAX_RATE_ENTRIES) {
        const cutoff = now - RATE_WINDOW * 4;
        for (const [k, t] of rateLimiter) {
            if (t < cutoff) rateLimiter.delete(k);
        }
        if (rateLimiter.size > MAX_RATE_ENTRIES) {
            const firstKey = rateLimiter.keys().next().value;
            if (firstKey !== undefined) rateLimiter.delete(firstKey);
        }
    }
    const last = rateLimiter.get(deviceId) || 0;
    if (now - last < RATE_WINDOW) return false; // blocked
    rateLimiter.set(deviceId, now);
    return true; // allowed
}

// Prune rate limiter map every 5 min to avoid memory growth
setInterval(() => {
    const cutoff = Date.now() - RATE_WINDOW * 4;
    for (const [k, t] of rateLimiter) {
        if (t < cutoff) rateLimiter.delete(k);
    }
}, 300_000).unref();

// ── Allowed config keys for POST /config ────────────────────────────────────

const CONFIG_ALLOWLIST = new Set([
    'latest_version_code', 'latest_version_name', 'min_version_code',
    'min_recommended_version_code', 'ota_channel',
    'download_url', 'broadcast_notice', 'broadcast_severity', 'broadcast_expires_at',
    'mandatory_update', 'sha256',
    'maintenance_mode', 'maintenance_message', 'pause_updates',
    'notifications_enabled', 'telemetry_enabled', 'feedback_enabled',
    'force_refresh_interval_min', 'default_goal', 'support_url',
    'feature_flags',
]);

// ── Fleet stats aggregation ───────────────────────────────────────────────────

function computeStats(allRecords, config) {
    const records    = (allRecords || []).filter(r => r && r.is_test !== true);
    const now        = Date.now();
    const dayMs      = 86_400_000;
    const bannedSet  = new Set((config.banned_devices || []).map(String));
    const stuBanSet  = new Set((config.banned_students || []).map(Number));

    const versionMap = {};
    const osMap      = {};
    const modelMap   = {};
    let activeToday  = 0;
    let activeWeek   = 0;

    for (const r of records) {
        const ts       = new Date(r.timestamp || r.server_received_at || 0).getTime();
        const age      = now - ts;
        if (age < dayMs)    activeToday++;
        if (age < dayMs*7)  activeWeek++;

        const ver = cleanVersion(r.app_version_name || r.app_version || '');
        if (ver) versionMap[ver] = (versionMap[ver] || 0) + 1;

        const os = (r.os_version || '').split(' ')[0] || 'Unknown';
        osMap[os] = (osMap[os] || 0) + 1;

        const model = r.device_model || 'Unknown';
        modelMap[model] = (modelMap[model] || 0) + 1;
    }

    const topVersions = Object.entries(versionMap)
        .sort((a, b) => b[1] - a[1])
        .slice(0, 10)
        .map(([v, c]) => ({ version: v, count: c }));

    const topModels = Object.entries(modelMap)
        .sort((a, b) => b[1] - a[1])
        .slice(0, 10)
        .map(([m, c]) => ({ model: m, count: c }));

    const topOS = Object.entries(osMap)
        .sort((a, b) => b[1] - a[1])
        .slice(0, 10)
        .map(([o, c]) => ({ os: o, count: c }));

    const latest = topVersions[0]?.version || config.latest_version_name || null;
    const latestCount = latest ? (versionMap[latest] || 0) : 0;
    const adoption = records.length ? Math.round((latestCount / records.length) * 100) : 0;

    const bannedDeviceCount  = records.filter(r => bannedSet.has(String(r.device_id))).length;
    const bannedStudentCount = records.filter(r => stuBanSet.has(Number(r.student_id))).length;

    return {
        total_devices:         records.length,
        active_today:          activeToday,
        active_last_7_days:    activeWeek,
        latest_version:        latest,
        latest_version_adoption_pct: adoption,
        banned_device_count:   bannedDeviceCount,
        banned_student_count:  bannedStudentCount,
        version_distribution:  topVersions,
        top_device_models:     topModels,
        top_os_versions:       topOS,
        maintenance_mode:      config.maintenance_mode || false,
        pause_updates:         config.pause_updates || false,
        computed_at:           new Date().toISOString(),
    };
}

// ── Request router ────────────────────────────────────────────────────────────

const server = http.createServer(async (req, res) => {
    setCors(res);
    setSecurityHeaders(res);

    if (req.method === 'OPTIONS') {
        res.writeHead(204); res.end(); return;
    }

    let parsed;
    try {
        parsed = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
    } catch {
        json(res, 400, { error: 'Bad URL' }); return;
    }

    const path_  = parsed.pathname.replace(/\/+$/, '') || '/';
    const method = req.method.toUpperCase();
    const query  = Object.fromEntries(parsed.searchParams);

    // ── GET /health ──────────────────────────────────────────────────────────
    if (method === 'GET' && (path_ === '/health' || path_ === '/api/health')) {
        json(res, 200, {
            ok:            true,
            uptime_s:      Math.floor((Date.now() - SERVER_START) / 1000),
            redis_url_set: Boolean(process.env.REDIS_URL || process.env.KV_URL),
            upstash_set:   Boolean(process.env.KV_REST_API_URL || process.env.UPSTASH_REDIS_REST_URL),
            github_token:  Boolean(process.env.GITHUB_TOKEN || process.env.GH_TOKEN),
            admin_auth:    Boolean((process.env.ADMIN_PASSWORD || '').trim()),
            timestamp:     new Date().toISOString(),
        });
        return;
    }

    // ── POST /auth ───────────────────────────────────────────────────────────
    if (method === 'POST' && (path_ === '/auth' || path_ === '/api/auth')) {
        try {
            const rl = await checkSharedRateLimit(`auth:${getClientIp(req)}`, {
                maxHits: 12,
                windowMs: 15 * 60 * 1000,
                failClosed: true,
            });
            if (!rl.allowed) {
                res.setHeader('Retry-After', String(rl.retryAfterSec));
                json(res, rl.unavailable ? 503 : 429, { error: 'Too many authentication attempts. Try again later.' });
                return;
            }
            const body = await parseBody(req);
            if (verifyAdminAuth(req, body, { allowBodyPassword: true })) {
                const token = issueToken();
                json(res, 200, { success: true, authenticated: true, token, message: 'Admin access authorized' });
            } else {
                json(res, 401, { success: false, error: 'Incorrect admin password' });
            }
        } catch (err) {
            json(res, 400, { error: err.message });
        }
        return;
    }

    // ── POST /access-check (non-enumerating device/student ban check) ────────
    if (path_ === '/access-check' || path_ === '/api/access-check') {
        try {
            if (method === 'POST') {
                req.body = await parseBody(req);
            }
            res.status = function(code) { this.statusCode = code; return this; };
            res.json = function(data) { json(res, this.statusCode || 200, data); };
            await accessCheckHandler(req, res);
        } catch (err) {
            json(res, 400, { error: err.message });
        }
        return;
    }

    // ── GET /config  (public) ────────────────────────────────────────────────
    if (method === 'GET' && (path_ === '/config' || path_ === '/api/config')) {
        try {
            const config   = await db.getConfig();
            const gh       = await getGitHubRelease();
            const records  = await db.getTelemetryRecords();

            const latestVersion = (gh?.version) || config.latest_version_name || null;
            const downloadUrl   = (gh?.assetUrl)
                ? `/ota/download`
                : (config.download_url?.startsWith('https://') ? config.download_url : null);

            // Never leak ban lists in public endpoint
            const {
                banned_devices,    // eslint-disable-line no-unused-vars
                banned_students,   // eslint-disable-line no-unused-vars
                ...publicConfig
            } = config;

            json(res, 200, {
                ...publicConfig,
                latest_version_name:  latestVersion,
                download_url:         downloadUrl,
                live_active_devices:  records.filter(r => r && r.is_test !== true).length,
                release_source:       gh ? 'github_release' : 'persisted',
            });
        } catch (err) {
            json(res, 503, { error: 'Configuration service unavailable' });
        }
        return;
    }

    // ── GET /config/admin  (admin, full with ban lists) ──────────────────────
    if (method === 'GET' && (path_ === '/config/admin' || path_ === '/api/config/admin')) {
        if (!verifyAdminAuth(req, {})) { json(res, 401, { error: 'Unauthorized' }); return; }
        try {
            const [config, banSets, gh] = await Promise.all([
                db.getConfig(),
                db.getBanSets(),
                getGitHubRelease(),
            ]);
            json(res, 200, {
                ...config,
                banned_devices: Array.from(banSets.bannedDevices),
                banned_students: Array.from(banSets.bannedStudents),
                github_release: gh,
            });
        } catch (err) {
            json(res, 503, { error: 'Configuration service unavailable' });
        }
        return;
    }

    // ── POST /config (admin — public fields only, ban lists via /ban) ────────
    if (method === 'POST' && (path_ === '/config' || path_ === '/api/config')) {
        try {
            const body = await parseBody(req);
            if (!verifyAdminAuth(req, body)) { json(res, 401, { error: 'Unauthorized' }); return; }

            const current = await db.getConfig();
            const update  = {};

            for (const key of CONFIG_ALLOWLIST) {
                if (body[key] === undefined) continue;
                update[key] = body[key];
            }

            // Type gates
            if (update.latest_version_code !== undefined) {
                const v = parseInt(update.latest_version_code);
                if (!Number.isInteger(v) || v <= 0) {
                    json(res, 400, { error: 'latest_version_code must be positive integer' }); return;
                }
                update.latest_version_code = v;
            }
            if (update.min_version_code !== undefined) {
                const v = parseInt(update.min_version_code);
                if (!Number.isInteger(v) || v < 0) {
                    json(res, 400, { error: 'min_version_code must be non-negative integer' }); return;
                }
                update.min_version_code = v;
            }
            if (update.download_url !== undefined && update.download_url !== null) {
                if (typeof update.download_url === 'string' && update.download_url.trim() === '') {
                    update.download_url = null;
                } else if (typeof update.download_url !== 'string' || !isValidOtaUrl(update.download_url)) {
                    json(res, 400, { error: 'download_url must be an authorized HTTPS URL' }); return;
                } else {
                    update.download_url = update.download_url.trim();
                }
            }
            if (update.sha256 !== undefined && update.sha256 !== null && String(update.sha256).trim() !== '') {
                const norm = normalizeSha256(String(update.sha256));
                if (!norm) { json(res, 400, { error: 'sha256 must be a 64-character hex digest' }); return; }
                update.sha256 = norm;
            } else if (update.sha256 === '') {
                update.sha256 = null;
            }
            if (update.broadcast_expires_at !== undefined) {
                if (update.broadcast_expires_at === null || String(update.broadcast_expires_at).trim() === '') {
                    update.broadcast_expires_at = null;
                } else {
                    const parsedExp = Date.parse(String(update.broadcast_expires_at));
                    if (!Number.isFinite(parsedExp)) {
                        json(res, 400, { error: 'broadcast_expires_at must be a valid ISO timestamp' }); return;
                    }
                    update.broadcast_expires_at = new Date(parsedExp).toISOString();
                }
            }
            if (update.maintenance_mode !== undefined)
                update.maintenance_mode = Boolean(update.maintenance_mode);
            if (update.mandatory_update !== undefined)
                update.mandatory_update = Boolean(update.mandatory_update);
            if (update.pause_updates !== undefined)
                update.pause_updates = Boolean(update.pause_updates);
            if (update.notifications_enabled !== undefined)
                update.notifications_enabled = Boolean(update.notifications_enabled);
            if (update.telemetry_enabled !== undefined)
                update.telemetry_enabled = Boolean(update.telemetry_enabled);
            if (update.feedback_enabled !== undefined)
                update.feedback_enabled = Boolean(update.feedback_enabled);
            if (update.min_recommended_version_code !== undefined) {
                const rv = parseInt(update.min_recommended_version_code, 10);
                if (!Number.isInteger(rv) || rv < 0) {
                    json(res, 400, { error: 'min_recommended_version_code must be non-negative integer' }); return;
                }
                update.min_recommended_version_code = rv;
            }
            if (update.force_refresh_interval_min !== undefined) {
                const iv = parseInt(update.force_refresh_interval_min, 10);
                if (!Number.isInteger(iv) || iv < 15 || iv > 1440) {
                    json(res, 400, { error: 'force_refresh_interval_min must be 15..1440' }); return;
                }
                update.force_refresh_interval_min = iv;
            }
            if (update.default_goal !== undefined) {
                const dg = parseInt(update.default_goal, 10);
                if (!Number.isInteger(dg) || dg < 0 || dg > 100) {
                    json(res, 400, { error: 'default_goal must be 0..100' }); return;
                }
                update.default_goal = dg;
            }
            if (update.broadcast_severity !== undefined) {
                const sev = String(update.broadcast_severity || '').trim().toLowerCase();
                if (!['info', 'warn', 'urgent'].includes(sev)) {
                    json(res, 400, { error: 'broadcast_severity must be info, warn, or urgent' }); return;
                }
                update.broadcast_severity = sev;
            }
            if (update.ota_channel !== undefined) {
                const ch = String(update.ota_channel || '').trim().toLowerCase();
                if (!['stable', 'beta'].includes(ch)) {
                    json(res, 400, { error: 'ota_channel must be stable or beta' }); return;
                }
                update.ota_channel = ch;
            }
            if (update.feature_flags !== undefined && update.feature_flags && typeof update.feature_flags === 'object' && !Array.isArray(update.feature_flags)) {
                const allowed = ['simulator', 'receipts', 'syllabus', 'widget_studio', 'appearance', 'auto_ota'];
                const next = { ...(current.feature_flags || {}) };
                for (const k of allowed) {
                    if (update.feature_flags[k] !== undefined) next[k] = Boolean(update.feature_flags[k]);
                }
                update.feature_flags = next;
            }
            if (update.support_url !== undefined) {
                if (update.support_url === null || String(update.support_url).trim() === '') {
                    update.support_url = null;
                } else {
                    try {
                        const su = new URL(String(update.support_url).trim());
                        if (su.protocol !== 'https:' || su.username || su.password) {
                            json(res, 400, { error: 'support_url must be https' }); return;
                        }
                        update.support_url = su.toString();
                    } catch {
                        json(res, 400, { error: 'support_url must be https' }); return;
                    }
                }
            }

            // Preserve authoritative ban lists — immutable via /config
            const banSets = await db.getBanSets();
            const saveResult = await db.saveConfig({
                ...current,
                ...update,
                banned_devices:  Array.from(banSets.bannedDevices),
                banned_students: Array.from(banSets.bannedStudents),
            });
            if (!saveResult || !saveResult.ok) {
                json(res, 503, { error: saveResult?.error || 'Failed to persist configuration' });
                return;
            }

            const { banned_devices, banned_students, ...safe } = saveResult.config; // eslint-disable-line no-unused-vars
            json(res, 200, { success: true, config: safe });
        } catch (err) {
            json(res, 400, { error: err.message });
        }
        return;
    }

    // ── GET /ota ─────────────────────────────────────────────────────────────
    if (method === 'GET' && (path_ === '/ota' || path_ === '/api/ota')) {
        try {
            const config     = await db.getConfig();
            const gh         = await getGitHubRelease();
            const clientVer  = (query.current_version || '').trim();
            const latestVer  = gh?.version || config.latest_version_name || clientVer;

            if (config.pause_updates) {
                json(res, 200, {
                    has_update:       false,
                    latest_version:   cleanVersion(latestVer),
                    current_version:  cleanVersion(clientVer),
                    download_url:     null,
                    release_notes:    config.broadcast_notice || 'Updates temporarily paused.',
                    source:           'admin_paused',
                    paused:           true,
                });
                return;
            }

            // Never trust raw Host headers; prefer validated PUBLIC_BASE_URL
            const publicBase = resolvePublicBaseUrl();
            let dlUrl = null;
            let expectedSha256 = null;
            if (gh?.browserDownloadUrl && isValidOtaUrl(gh.browserDownloadUrl)) {
                dlUrl = gh.browserDownloadUrl;
                expectedSha256 = gh.sha256 || null;
            } else if (!gh && config.download_url && !isSelfOtaLoopUrl(config.download_url) && isValidOtaUrl(config.download_url)) {
                dlUrl = config.download_url;
                expectedSha256 = normalizeSha256(config.sha256) || null;
            } else if (gh?.assetUrl) {
                dlUrl = `${publicBase}/ota/download`;
                expectedSha256 = gh.sha256 || null;
            }

            const hasUpdate = Boolean(latestVer && clientVer && isNewerVersion(latestVer, clientVer) && dlUrl);

            json(res, 200, {
                has_update:       hasUpdate,
                latest_version:   cleanVersion(latestVer),
                current_version:  cleanVersion(clientVer),
                download_url:     hasUpdate ? dlUrl : null,
                release_notes:    hasUpdate ? (gh?.notes || config.broadcast_notice || '') : 'You are on the latest version.',
                mandatory_update: config.mandatory_update || false,
                min_version_code: config.min_version_code || 1,
                sha256:           hasUpdate ? expectedSha256 : null,
                source:           gh ? 'github_release' : 'persisted',
                published_at:     gh?.publishedAt || null,
            });
        } catch (err) {
            json(res, 503, { error: 'OTA service unavailable' });
        }
        return;
    }

    // ── GET /ota/download ─────────────────────────────────────────────────────
    if (method === 'GET' && (path_ === '/ota/download' || path_ === '/api/ota/download')) {
        const token = process.env.GITHUB_TOKEN || process.env.GH_TOKEN;
        const gh    = await getGitHubRelease();

        if (gh?.assetUrl && token) {
            try {
                const r = await fetch(gh.assetUrl, {
                    headers: {
                        'User-Agent':    'LloydERP-Server',
                        'Authorization': `Bearer ${token}`,
                        'Accept':        'application/octet-stream',
                    },
                    redirect: 'manual',
                    signal:   AbortSignal.timeout(3000),
                });
                const loc = r.headers.get('location');
                if (loc) {
                    if (!isValidOtaUrl(loc)) {
                        json(res, 403, { error: 'Redirected to untrusted host' });
                        return;
                    }
                    res.writeHead(302, { 'Location': loc }); res.end(); return;
                }
            } catch { /* fall through */ }
        }

        // Public browser URL fallback (no token needed for public repos)
        if (gh?.browserDownloadUrl) {
            if (!isValidOtaUrl(gh.browserDownloadUrl)) {
                json(res, 403, { error: 'Untrusted browser URL' });
                return;
            }
            res.writeHead(302, { 'Location': gh.browserDownloadUrl }); res.end(); return;
        }

        const config = await db.getConfig();
        if (config.download_url) {
            if (!isValidOtaUrl(config.download_url)) {
                json(res, 403, { error: 'Untrusted config download URL' });
                return;
            }
            res.writeHead(302, { 'Location': config.download_url }); res.end(); return;
        }

        json(res, 404, { error: 'No APK asset available' });
        return;
    }

    // ── POST /telemetry (public heartbeat, rate-limited) ─────────────────────
    if (method === 'POST' && (path_ === '/telemetry' || path_ === '/api/telemetry')) {
        try {
            const payload = await parseBody(req);
            if (!payload?.device_id) {
                json(res, 400, { error: 'device_id required' }); return;
            }

            if (!checkRateLimit(String(payload.device_id))) {
                json(res, 429, { error: 'Too many requests. Retry after 30s.' }); return;
            }

            const ALLOWED_TELEM = [
                'device_id', 'student_id', 'student_name',
                'app_version', 'version_code',
                'app_version_code', 'app_version_name',
                'os_version', 'device_model', 'timestamp', 'is_test',
                'section', 'semester', 'attendance_goal',
                'home_layout', 'theme_mode', 'palette_id',
                'app_lock_enabled', 'notifications_enabled', 'widget_enabled',
                'sdk_int', 'abi', 'install_source',
                'last_sync_ok', 'sync_error_count',
            ];
            const MAX_STR = 128;
            const sanitized = {};
            for (const key of ALLOWED_TELEM) {
                if (payload[key] === undefined) continue;
                const v = payload[key];
                if (typeof v === 'string')  sanitized[key] = v.trim().replace(/[\x00-\x1F\x7F]/g, '').slice(0, MAX_STR);
                else if (typeof v === 'number' || typeof v === 'boolean') {
                    if (typeof v === 'number' && !Number.isFinite(v)) continue;
                    sanitized[key] = v;
                }
            }
            if (sanitized.attendance_goal !== undefined) {
                const g = Math.round(Number(sanitized.attendance_goal));
                if (Number.isFinite(g) && g >= 0 && g <= 100) sanitized.attendance_goal = g;
                else delete sanitized.attendance_goal;
            }
            if (sanitized.sdk_int !== undefined) {
                const s = Math.round(Number(sanitized.sdk_int));
                if (Number.isFinite(s) && s >= 21 && s <= 50) sanitized.sdk_int = s;
                else delete sanitized.sdk_int;
            }
            if (sanitized.sync_error_count !== undefined) {
                const e = Math.round(Number(sanitized.sync_error_count));
                if (Number.isFinite(e) && e >= 0 && e <= 10000) sanitized.sync_error_count = e;
                else delete sanitized.sync_error_count;
            }
            if (sanitized.home_layout !== undefined && !['editorial', 'minimal', 'dial', 'focus'].includes(sanitized.home_layout)) {
                delete sanitized.home_layout;
            }
            if (sanitized.theme_mode !== undefined && !['light', 'dark', 'system'].includes(sanitized.theme_mode)) {
                delete sanitized.theme_mode;
            }
            if (sanitized.install_source !== undefined && !['self_ota', 'manual', 'play_store', 'unknown'].includes(sanitized.install_source)) {
                delete sanitized.install_source;
            }
            if (payload.is_test === true) {
                sanitized.is_test = true;
            } else {
                delete sanitized.is_test;
            }
            if (sanitized.app_version && !sanitized.app_version_name) {
                sanitized.app_version_name = sanitized.app_version;
            } else if (sanitized.app_version_name && !sanitized.app_version) {
                sanitized.app_version = sanitized.app_version_name;
            }
            if (sanitized.version_code !== undefined && sanitized.app_version_code === undefined) {
                const parsed = parseInt(sanitized.version_code, 10);
                if (!Number.isNaN(parsed)) sanitized.app_version_code = parsed;
            } else if (sanitized.app_version_code !== undefined && sanitized.version_code === undefined) {
                sanitized.version_code = sanitized.app_version_code;
            }
            if (!sanitized.device_id) { json(res, 400, { error: 'device_id empty after sanitize' }); return; }
            if (sanitized.timestamp) {
                const parsedTs = Date.parse(sanitized.timestamp);
                if (!Number.isFinite(parsedTs) || parsedTs > Date.now() + 300_000) {
                    sanitized.timestamp = new Date().toISOString();
                } else {
                    sanitized.timestamp = new Date(parsedTs).toISOString();
                }
            }

            const saveResult = await db.upsertTelemetryRecord(sanitized);
            if (!saveResult || !saveResult.ok) {
                json(res, 503, { error: saveResult?.error || 'Failed to persist telemetry record' });
                return;
            }
            json(res, 200, { success: true, timestamp: new Date().toISOString() });
        } catch (err) {
            json(res, 400, { error: err.message });
        }
        return;
    }

    // ── GET /telemetry (admin) ────────────────────────────────────────────────
    if (method === 'GET' && (path_ === '/telemetry' || path_ === '/api/telemetry')) {
        if (!verifyAdminAuth(req, {})) { json(res, 401, { error: 'Unauthorized' }); return; }
        try {
            const records = await db.getTelemetryRecords();
            records.sort((a, b) => new Date(b.timestamp || b.server_received_at || 0) -
                                    new Date(a.timestamp || a.server_received_at || 0));
            json(res, 200, records);
        } catch (err) {
            json(res, 503, { error: 'Telemetry store unavailable' });
        }
        return;
    }

    // ── DELETE /telemetry (admin) ─────────────────────────────────────────────
    if (method === 'DELETE' && (path_ === '/telemetry' || path_ === '/api/telemetry')) {
        try {
            const body = await parseBody(req).catch(() => ({}));
            if (!verifyAdminAuth(req, body)) { json(res, 401, { error: 'Unauthorized' }); return; }

            const deviceId = query.device_id || body.device_id;
            const purge    = query.purge === 'test' || body.purge === 'test';

            if (purge) {
                const purgeResult = await db.purgeTestTelemetry();
                if (!purgeResult || !purgeResult.ok) {
                    json(res, 503, { error: purgeResult?.error || 'Failed to purge test telemetry' });
                    return;
                }
                const removed = purgeResult.purged || [];
                json(res, 200, { success: true, purged_count: removed.length, purged: removed });
                return;
            }
            if (!deviceId) { json(res, 400, { error: 'device_id required' }); return; }

            const delResult = await db.deleteTelemetryRecord(deviceId);
            if (!delResult || !delResult.ok) {
                json(res, 503, { error: delResult?.error || 'Failed to delete telemetry record' });
                return;
            }
            json(res, 200, { success: true, deleted: deviceId });
        } catch (err) {
            console.error('[SERVER] DELETE /telemetry error:', err);
            json(res, 500, { error: 'Internal server error' });
        }
        return;
    }

    // ── POST /ban (admin — explicit action only) ──────────────────────────────
    if (method === 'POST' && (path_ === '/ban' || path_ === '/api/ban')) {
        try {
            const body = await parseBody(req);
            if (!verifyAdminAuth(req, body)) { json(res, 401, { error: 'Unauthorized' }); return; }

            const deviceId  = typeof body.device_id === 'string' ? body.device_id.trim().slice(0, 128) : '';
            let studentId = null;
            if (body.student_id !== undefined && body.student_id !== null && String(body.student_id).trim() !== '') {
                const rawStu = String(body.student_id).trim();
                if (!/^\d+$/.test(rawStu) || Number(rawStu) <= 0) {
                    json(res, 400, { error: 'student_id must be a positive integer' }); return;
                }
                studentId = Number(rawStu);
            }
            const action    = (body.action || '').toLowerCase();

            if (!deviceId && !studentId) {
                json(res, 400, { error: 'device_id or student_id required' }); return;
            }
            if (action !== 'ban' && action !== 'unban') {
                json(res, 400, { error: "action must be 'ban' or 'unban'" }); return;
            }

            const saveResult = await db.updateBanSets({ deviceId: deviceId || null, studentId, action });
            if (!saveResult || !saveResult.ok) {
                json(res, 503, { error: saveResult?.error || 'Failed to persist ban configuration' });
                return;
            }
            const saved = saveResult.config;

            json(res, 200, {
                success:           true,
                device_id:         deviceId || null,
                student_id:        studentId || null,
                is_device_banned:  saveResult.isDeviceBanned,
                is_student_banned: saveResult.isStudentBanned,
                banned_devices:    saved.banned_devices,
                banned_students:   saved.banned_students,
            });
        } catch (err) {
            console.error('[SERVER] POST /ban error:', err);
            json(res, 500, { error: 'Internal server error' });
        }
        return;
    }

    // ── GET /stats (admin) ────────────────────────────────────────────────────
    if (method === 'GET' && (path_ === '/stats' || path_ === '/api/stats')) {
        if (!verifyAdminAuth(req, {})) { json(res, 401, { error: 'Unauthorized' }); return; }
        try {
            const [records, config] = await Promise.all([db.getTelemetryRecords(), db.getConfig()]);
            json(res, 200, computeStats(records, config));
        } catch (err) {
            json(res, 503, { error: 'Stats service unavailable' });
        }
        return;
    }

    // ── /feedback & /api/feedback (admin GET/PATCH/DELETE, student POST) ─────
    if (path_ === '/feedback' || path_ === '/api/feedback') {
        try {
            const feedbackHandler = require('./api/feedback');
            req.query = query;
            if (method === 'POST' || method === 'PATCH') {
                req.body = await parseBody(req).catch(() => ({}));
            }
            res.status = function(code) {
                this.statusCode = code;
                return this;
            };
            res.json = function(data) {
                json(res, this.statusCode || 200, data);
            };
            await feedbackHandler(req, res);
        } catch (err) {
            console.error('[SERVER] /feedback error:', err);
            json(res, 500, { error: 'Internal server error' });
        }
        return;
    }

    // ── Static files (web admin dashboard) ───────────────────────────────────
    if (path_ === '/' || path_ === '/admin' || path_ === '/admin/') {
        serveStatic(path.join(ADMIN_DIR, 'index.html'), res);
        return;
    }

    const rel    = (path_.startsWith('/admin/') ? path_.slice(7) : path_).replace(/^\/+/, '');
    const safe   = path.normalize(rel).replace(/^(\.\.[\\/])+/, '');
    const target = path.join(ADMIN_DIR, safe);

    if ((target === ADMIN_DIR || target.startsWith(ADMIN_DIR + path.sep)) && fs.existsSync(target)) {
        serveStatic(target, res);
        return;
    }

    json(res, 404, { error: 'Not Found', path: path_ });
});

// ── Logging middleware (post-response) ────────────────────────────────────────
server.on('request', (req, res) => {
    const t0 = Date.now();
    res.on('finish', () => {
        const ms = Date.now() - t0;
        if (res.statusCode >= 400) {
            console.error(`[${new Date().toISOString()}] ${req.method} ${req.url} → ${res.statusCode} (${ms}ms)`);
        } else {
            console.log(`[${new Date().toISOString()}] ${req.method} ${req.url} → ${res.statusCode} (${ms}ms)`);
        }
    });
});

// ── Graceful shutdown ─────────────────────────────────────────────────────────
function shutdown(signal) {
    console.log(`\n[${signal}] Shutting down gracefully...`);
    server.close(() => {
        console.log('Server closed. Bye.');
        process.exit(0);
    });
    setTimeout(() => process.exit(1), 5000).unref();
}
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT',  () => shutdown('SIGINT'));

// ── Start ─────────────────────────────────────────────────────────────────────
const BIND_HOST = DEV_DEFAULT_AUTH ? '127.0.0.1' : '0.0.0.0';
server.listen(PORT, BIND_HOST, () => {
    console.log('═══════════════════════════════════════════════════════════');
    console.log(` Lloyd ERP Fleet Server  →  http://${BIND_HOST === '0.0.0.0' ? 'localhost' : BIND_HOST}:${PORT}`);
    console.log(' Endpoints:');
    console.log(`   GET  /health          liveness check`);
    console.log(`   GET  /config          public config (no ban lists)`);
    console.log(`   GET  /config/admin    full config (admin)`);
    console.log(`   POST /config          update config (admin)`);
    console.log(`   GET  /ota             update check (?current_version=)`);
    console.log(`   GET  /ota/download    latest APK redirect`);
    console.log(`   POST /telemetry       device heartbeat`);
    console.log(`   GET  /telemetry       all records (admin)`);
    console.log(`   DELETE /telemetry     delete/purge (admin)`);
    console.log(`   POST /ban             ban/unban device|student (admin)`);
    console.log(`   GET  /stats           fleet KPIs (admin)`);
    console.log(`   POST /auth            verify admin creds`);
    console.log('═══════════════════════════════════════════════════════════');
});

module.exports = server;
