/**
 * Lloyd ERP — Fleet Governance Configuration API (Vercel Serverless / Cloud)
 * Uses api/lib/db.js for instant non-hanging persistence with Redis and memory/disk fallbacks.
 */

const db = require('./lib/db');
const { verifyAdminAuth } = require('./lib/auth');
const { getClientIp, checkRateLimit } = require('./lib/rate-limit');
const {
    cleanVersion,
    isValidOtaUrl,
    normalizeSha256,
    pickApkAsset,
    resolvePublicBaseUrl,
} = require('./lib/ota-utils');

function setCors(res) {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization, x-admin-key, x-admin-password, Accept');
    res.setHeader('Cache-Control', 'no-store');
}

function parseStrictInt(raw) {
    if (typeof raw === 'number') return Number.isInteger(raw) ? raw : NaN;
    if (typeof raw === 'string' && /^\d+$/.test(raw.trim())) return Number(raw.trim());
    return NaN;
}

let cachedGhRelease = null;
let lastGhCheckTime = 0;
let lastGhFailureTime = 0;
const GH_NEG_CACHE_MS = 60000;

async function getLiveGitHubRelease() {
    const token = process.env.GITHUB_TOKEN || process.env.GH_TOKEN;
    const repo = process.env.GITHUB_REPOSITORY || 'nkpcore/lloyd-erp';
    const now = Date.now();

    if (cachedGhRelease && (now - lastGhCheckTime < 60000)) {
        return cachedGhRelease;
    }
    if (lastGhFailureTime && (now - lastGhFailureTime < GH_NEG_CACHE_MS)) {
        return null;
    }

    try {
        const headers = {
            'User-Agent': 'LloydERP-Config-Server',
            'Accept': 'application/vnd.github.v3+json'
        };
        if (token) {
            headers['Authorization'] = `Bearer ${token}`;
        }

        const resp = await fetch(`https://api.github.com/repos/${repo}/releases/latest`, {
            headers,
            signal: AbortSignal.timeout(1500)
        });
        if (!resp.ok) {
            lastGhFailureTime = now;
            return null;
        }

        const release = await resp.json();
        const apkAsset = pickApkAsset(release.assets);

        cachedGhRelease = {
            version: cleanVersion(release.tag_name || release.name || ''),
            download_url: apkAsset ? apkAsset.browser_download_url : null,
            notes: release.body || release.name || null
        };
        lastGhCheckTime = now;
        lastGhFailureTime = 0;
        return cachedGhRelease;
    } catch (_) {
        lastGhFailureTime = now;
        return null;
    }
}

module.exports = async function handler(req, res) {
    setCors(res);

    if (req.method === 'OPTIONS') {
        res.status(204).end();
        return;
    }

    try {
        if (req.method === 'GET') {
            const urlPath = (req.url || '').split('?')[0].replace(/\/+$/, '');
            const isAdminRoute = req.query?.admin === '1' || req.query?.admin === 'true' || urlPath.endsWith('/admin');

            if (isAdminRoute && !verifyAdminAuth(req)) {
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

            // Clone before enriching so transient GitHub metadata never mutates memConfig in place.
            const rawConfig = await db.getConfig();
            const config = { ...rawConfig };

            // Prioritize live GitHub Release dynamically; never fall back to untrusted client telemetry.
            const gh = await getLiveGitHubRelease();
            if (gh && gh.version) {
                config.latest_version_name = gh.version;
                if (gh.download_url && isValidOtaUrl(gh.download_url)) {
                    config.download_url = gh.download_url;
                }
            }

            if (isAdminRoute) {
                const banSets = await db.getBanSets();
                res.status(200).json({
                    ...config,
                    banned_devices: Array.from(banSets.bannedDevices),
                    banned_students: Array.from(banSets.bannedStudents),
                    github_release: gh
                });
                return;
            }

            // SECURITY: Strip ban lists from public response and expose the streaming proxy URL
            // so legacy v1.0.x clients don't fail redirect checks on release-assets.githubusercontent.com.
            const { banned_devices, banned_students, ...publicConfig } = config;
            void banned_devices; void banned_students;
            if (gh && gh.download_url && isValidOtaUrl(gh.download_url)) {
                publicConfig.download_url = `${resolvePublicBaseUrl()}/ota/LloydAttendance-latest.apk`;
            }
            res.status(200).json(publicConfig);
            return;
        }

        if (req.method === 'POST') {
            let body = req.body;
            if (typeof body === 'string') {
                try { body = JSON.parse(body); } catch (_) {
                    res.status(400).json({ error: 'Invalid JSON body' });
                    return;
                }
            }
            body = body || {};

            if (!verifyAdminAuth(req, body)) {
                const rl = await checkRateLimit(`admin_fail:${getClientIp(req)}`, {
                    maxHits: 12,
                    windowMs: 15 * 60 * 1000,
                });
                if (!rl.allowed) {
                    res.setHeader('Retry-After', String(rl.retryAfterSec));
                    res.status(429).json({ error: 'Too many failed authorization attempts.' });
                    return;
                }
                res.status(401).json({ error: 'Unauthorized: Invalid admin password' });
                return;
            }

            const current = await db.getConfig();

            // Strict field allowlist — unknown/extra body properties are dropped
            const ALLOWED_CONFIG_KEYS = [
                'latest_version_code', 'latest_version_name', 'min_version_code',
                'min_recommended_version_code', 'ota_channel',
                'download_url', 'broadcast_notice', 'broadcast_severity', 'broadcast_expires_at',
                'mandatory_update', 'sha256',
                'maintenance_mode', 'maintenance_message', 'pause_updates',
                'notifications_enabled', 'telemetry_enabled', 'feedback_enabled',
                'force_refresh_interval_min', 'default_goal', 'support_url',
                'feature_flags',
            ];
            const ALLOWED_FEATURE_FLAGS = [
                'simulator', 'receipts', 'syllabus', 'widget_studio', 'appearance', 'auto_ota',
            ];
            const ALLOWED_SEVERITIES = new Set(['info', 'warn', 'urgent']);
            const ALLOWED_CHANNELS = new Set(['stable', 'beta']);

            const update = {};
            for (const key of ALLOWED_CONFIG_KEYS) {
                if (body[key] === undefined) continue;
                update[key] = body[key];
            }

            if (update.notifications_enabled !== undefined) {
                update.notifications_enabled = Boolean(update.notifications_enabled);
            }
            if (update.telemetry_enabled !== undefined) {
                update.telemetry_enabled = Boolean(update.telemetry_enabled);
            }
            if (update.feedback_enabled !== undefined) {
                update.feedback_enabled = Boolean(update.feedback_enabled);
            }
            if (update.latest_version_code !== undefined) {
                const vc = parseStrictInt(update.latest_version_code);
                if (!Number.isInteger(vc) || vc <= 0) {
                    res.status(400).json({ error: 'latest_version_code must be a positive integer' });
                    return;
                }
                update.latest_version_code = vc;
            }
            if (update.min_version_code !== undefined) {
                const mvc = parseStrictInt(update.min_version_code);
                if (!Number.isInteger(mvc) || mvc < 0) {
                    res.status(400).json({ error: 'min_version_code must be a non-negative integer' });
                    return;
                }
                update.min_version_code = mvc;
            }
            if (update.min_recommended_version_code !== undefined) {
                const rvc = parseStrictInt(update.min_recommended_version_code);
                if (!Number.isInteger(rvc) || rvc < 0) {
                    res.status(400).json({ error: 'min_recommended_version_code must be a non-negative integer' });
                    return;
                }
                update.min_recommended_version_code = rvc;
            }
            if (update.force_refresh_interval_min !== undefined) {
                const iv = parseStrictInt(update.force_refresh_interval_min);
                if (!Number.isInteger(iv) || iv < 15 || iv > 1440) {
                    res.status(400).json({ error: 'force_refresh_interval_min must be between 15 and 1440' });
                    return;
                }
                update.force_refresh_interval_min = iv;
            }
            if (update.default_goal !== undefined) {
                const dg = parseStrictInt(update.default_goal);
                if (!Number.isInteger(dg) || dg < 0 || dg > 100) {
                    res.status(400).json({ error: 'default_goal must be between 0 and 100' });
                    return;
                }
                update.default_goal = dg;
            }
            if (update.broadcast_severity !== undefined) {
                const sev = String(update.broadcast_severity || '').trim().toLowerCase();
                if (!ALLOWED_SEVERITIES.has(sev)) {
                    res.status(400).json({ error: 'broadcast_severity must be info, warn, or urgent' });
                    return;
                }
                update.broadcast_severity = sev;
            }
            if (update.ota_channel !== undefined) {
                const ch = String(update.ota_channel || '').trim().toLowerCase();
                if (!ALLOWED_CHANNELS.has(ch)) {
                    res.status(400).json({ error: 'ota_channel must be stable or beta' });
                    return;
                }
                update.ota_channel = ch;
            }
            if (update.broadcast_expires_at !== undefined) {
                if (update.broadcast_expires_at === null || String(update.broadcast_expires_at).trim() === '') {
                    update.broadcast_expires_at = null;
                } else {
                    const parsedExp = Date.parse(String(update.broadcast_expires_at));
                    if (!Number.isFinite(parsedExp)) {
                        res.status(400).json({ error: 'broadcast_expires_at must be a valid ISO timestamp' });
                        return;
                    }
                    update.broadcast_expires_at = new Date(parsedExp).toISOString();
                }
            }
            if (update.support_url !== undefined) {
                if (update.support_url === null || String(update.support_url).trim() === '') {
                    update.support_url = null;
                } else {
                    try {
                        const su = new URL(String(update.support_url).trim());
                        if (su.protocol !== 'https:' || su.username || su.password) {
                            res.status(400).json({ error: 'support_url must be a valid HTTPS URL' });
                            return;
                        }
                        update.support_url = su.toString();
                    } catch (_) {
                        res.status(400).json({ error: 'support_url must be a valid HTTPS URL' });
                        return;
                    }
                }
            }
            if (update.feature_flags !== undefined) {
                if (!update.feature_flags || typeof update.feature_flags !== 'object' || Array.isArray(update.feature_flags)) {
                    res.status(400).json({ error: 'feature_flags must be an object of booleans' });
                    return;
                }
                const nextFlags = {
                    simulator: true,
                    receipts: true,
                    syllabus: true,
                    widget_studio: true,
                    appearance: true,
                    auto_ota: true,
                    ...(current.feature_flags && typeof current.feature_flags === 'object' ? current.feature_flags : {}),
                };
                for (const flagKey of ALLOWED_FEATURE_FLAGS) {
                    if (update.feature_flags[flagKey] !== undefined) {
                        nextFlags[flagKey] = Boolean(update.feature_flags[flagKey]);
                    }
                }
                update.feature_flags = nextFlags;
            }
            if (update.latest_version_name !== undefined && update.latest_version_name !== null) {
                if (typeof update.latest_version_name !== 'string' || update.latest_version_name.length > 64) {
                    res.status(400).json({ error: 'latest_version_name must be a string up to 64 chars' });
                    return;
                }
                update.latest_version_name = cleanVersion(update.latest_version_name) || null;
            }
            if (update.broadcast_notice !== undefined && update.broadcast_notice !== null) {
                if (typeof update.broadcast_notice !== 'string' || update.broadcast_notice.length > 500) {
                    res.status(400).json({ error: 'broadcast_notice must be a string up to 500 chars' });
                    return;
                }
                update.broadcast_notice = update.broadcast_notice.trim() || null;
            }
            if (update.maintenance_message !== undefined && update.maintenance_message !== null) {
                if (typeof update.maintenance_message !== 'string' || update.maintenance_message.length > 500) {
                    res.status(400).json({ error: 'maintenance_message must be a string up to 500 chars' });
                    return;
                }
                update.maintenance_message = update.maintenance_message.trim();
            }
            if (update.download_url !== undefined && update.download_url !== null) {
                if (typeof update.download_url === 'string' && update.download_url.trim() === '') {
                    update.download_url = null;
                } else if (typeof update.download_url !== 'string' || !isValidOtaUrl(update.download_url)) {
                    res.status(400).json({ error: 'download_url must be an authorized HTTPS release URL' });
                    return;
                } else {
                    update.download_url = update.download_url.trim();
                }
            }
            if (update.sha256 !== undefined && update.sha256 !== null && String(update.sha256).trim() !== '') {
                const normalized = normalizeSha256(String(update.sha256));
                if (!normalized) {
                    res.status(400).json({ error: 'sha256 must be a valid 64-character hex digest' });
                    return;
                }
                update.sha256 = normalized;
            } else if (update.sha256 === '') {
                update.sha256 = null;
            }
            if (update.maintenance_mode !== undefined) {
                update.maintenance_mode = Boolean(update.maintenance_mode);
            }
            if (update.mandatory_update !== undefined) {
                update.mandatory_update = Boolean(update.mandatory_update);
            }
            if (update.pause_updates !== undefined) {
                update.pause_updates = Boolean(update.pause_updates);
            }

            // Preserve authoritative ban lists so concurrent config saves never overwrite bans.
            const banSets = await db.getBanSets();
            const updated = {
                ...current,
                ...update,
                banned_devices: Array.from(banSets.bannedDevices),
                banned_students: Array.from(banSets.bannedStudents),
            };

            const saveResult = await db.saveConfig(updated);
            if (!saveResult || !saveResult.ok) {
                res.status(503).json({ error: saveResult?.error || 'Failed to persist configuration' });
                return;
            }

            const { banned_devices: _bd, banned_students: _bs, ...safeUpdated } = saveResult.config;
            res.status(200).json({ success: true, config: safeUpdated });
            return;
        }

        res.status(405).json({ error: 'Method not allowed' });
    } catch (err) {
        console.error('[API/CONFIG] Handler error:', err);
        res.status(500).json({ error: 'Internal server error' });
    }
};
