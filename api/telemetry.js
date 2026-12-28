/**
 * Lloyd ERP — Student Fleet Telemetry Ingestion API (Vercel Serverless / Cloud)
 * Uses api/lib/db.js for instant non-hanging persistence with Redis and memory/disk fallbacks.
 */

const db = require('./lib/db');
const { verifyAdminAuth } = require('./lib/auth');
const { getClientIp, checkRateLimit } = require('./lib/rate-limit');

function setCors(res) {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, DELETE, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization, Accept, x-admin-key, x-admin-password');
    res.setHeader('Cache-Control', 'no-store');
}

module.exports = async function handler(req, res) {
    setCors(res);

    if (req.method === 'OPTIONS') {
        res.status(204).end();
        return;
    }

    try {
        if (req.method === 'GET') {
            if (!verifyAdminAuth(req)) {
                const rl = await checkRateLimit(`admin_fail:${getClientIp(req)}`, {
                    maxHits: 12,
                    windowMs: 15 * 60 * 1000,
                });
                if (!rl.allowed) {
                    res.setHeader('Retry-After', String(rl.retryAfterSec));
                    res.status(429).json({ error: 'Too many failed authorization attempts.' });
                    return;
                }
                res.status(401).json({ error: 'Unauthorized: Admin access required' });
                return;
            }
            const records = await db.getTelemetryRecords();
            res.status(200).json(records);
            return;
        }

        if (req.method === 'POST') {
            const ipRl = await checkRateLimit(`tel_ip:${getClientIp(req)}`, {
                maxHits: 30,
                windowMs: 60 * 1000,
            });
            if (!ipRl.allowed) {
                res.setHeader('Retry-After', String(ipRl.retryAfterSec));
                res.status(429).json({ error: 'Too many telemetry requests. Retry shortly.' });
                return;
            }

            let body = req.body;
            if (typeof body === 'string') {
                try { body = JSON.parse(body); } catch (_) {
                    res.status(400).json({ error: 'Invalid JSON body' });
                    return;
                }
            }
            body = body || {};

            if (!body.device_id) {
                res.status(400).json({ error: 'device_id is required' });
                return;
            }

            // Strict privacy-safe operational allowlist — never accepts passwords, tokens, marks, fees, email, phone, or attendance %.
            const ALLOWED_TELEMETRY_KEYS = [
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
            const ALLOWED_LAYOUTS = new Set(['editorial', 'minimal', 'dial', 'focus']);
            const ALLOWED_THEMES = new Set(['light', 'dark', 'system']);
            const ALLOWED_SOURCES = new Set(['self_ota', 'manual', 'play_store', 'unknown']);
            const MAX_STR_LEN = 128;
            const sanitized = {};
            for (const key of ALLOWED_TELEMETRY_KEYS) {
                if (body[key] === undefined) continue;
                const val = body[key];
                if (typeof val === 'string') {
                    sanitized[key] = val.trim().replace(/[\x00-\x1F\x7F]/g, '').slice(0, MAX_STR_LEN);
                } else if (typeof val === 'number' || typeof val === 'boolean') {
                    if (typeof val === 'number' && !Number.isFinite(val)) continue;
                    sanitized[key] = val;
                }
            }
            if (typeof sanitized.student_name === 'string' && sanitized.student_name.trim() === '') {
                delete sanitized.student_name;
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
            if (sanitized.home_layout !== undefined && !ALLOWED_LAYOUTS.has(sanitized.home_layout)) {
                delete sanitized.home_layout;
            }
            if (sanitized.theme_mode !== undefined && !ALLOWED_THEMES.has(sanitized.theme_mode)) {
                delete sanitized.theme_mode;
            }
            if (sanitized.install_source !== undefined && !ALLOWED_SOURCES.has(sanitized.install_source)) {
                delete sanitized.install_source;
            }

            if (body.is_test === true) {
                sanitized.is_test = true;
            } else {
                delete sanitized.is_test;
            }

            // Normalize version fields for backwards compatibility and KPI aggregation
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

            if (!sanitized.device_id) {
                res.status(400).json({ error: 'device_id must be a non-empty string' });
                return;
            }

            const devRl = await checkRateLimit(`tel_dev:${sanitized.device_id.toLowerCase()}`, {
                maxHits: 1,
                windowMs: 30 * 1000,
            });
            if (!devRl.allowed) {
                res.setHeader('Retry-After', String(devRl.retryAfterSec));
                res.status(429).json({ error: 'Too many requests for this device. Retry after 30s.' });
                return;
            }

            // Never accept future or malformed timestamps from untrusted clients.
            const nowMs = Date.now();
            if (sanitized.timestamp) {
                const parsedTs = Date.parse(sanitized.timestamp);
                if (!Number.isFinite(parsedTs) || parsedTs > nowMs + 300_000) {
                    sanitized.timestamp = new Date(nowMs).toISOString();
                } else {
                    sanitized.timestamp = new Date(parsedTs).toISOString();
                }
            } else {
                sanitized.timestamp = new Date(nowMs).toISOString();
            }

            const saveResult = await db.upsertTelemetryRecord(sanitized);
            if (!saveResult || !saveResult.ok) {
                res.status(503).json({ error: saveResult?.error || 'Failed to persist telemetry record' });
                return;
            }
            res.status(200).json({ success: true, timestamp: new Date().toISOString() });
            return;
        }

        if (req.method === 'DELETE') {
            let body = req.body;
            if (typeof body === 'string') {
                try { body = JSON.parse(body); } catch (_) {}
            }
            body = body || {};

            if (!verifyAdminAuth(req, body)) {
                res.status(401).json({ error: 'Unauthorized: Admin password required' });
                return;
            }

            const deviceId = req.query?.device_id || body.device_id;
            const purge = req.query?.purge === 'test' || body.purge === 'test';

            if (purge) {
                const purgeResult = await db.purgeTestTelemetry();
                if (!purgeResult || !purgeResult.ok) {
                    res.status(503).json({ error: purgeResult?.error || 'Failed to purge test telemetry' });
                    return;
                }
                const purged = purgeResult.purged || [];
                res.status(200).json({ success: true, purged_count: purged.length, purged });
                return;
            }

            if (!deviceId) {
                res.status(400).json({ error: 'device_id is required' });
                return;
            }

            const delResult = await db.deleteTelemetryRecord(deviceId);
            if (!delResult || !delResult.ok) {
                res.status(503).json({ error: delResult?.error || 'Failed to delete telemetry record' });
                return;
            }
            res.status(200).json({ success: true, deleted: deviceId });
            return;
        }

        res.status(405).json({ error: 'Method not allowed' });
    } catch (err) {
        console.error('[API/TELEMETRY] Handler error:', err);
        res.status(500).json({ error: 'Internal server error' });
    }
};
