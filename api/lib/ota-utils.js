/**
 * Lloyd ERP — Shared OTA URL, Checksum, and Semver Utilities
 * Used by api/ota.js, api/config.js, and server.js so security rules never drift.
 */

'use strict';

const EXACT_OTA_HOSTS = new Set([
    'objects.githubusercontent.com',
    'objects.githubassets.com',
    'releases.githubusercontent.com',
    'release-assets.githubusercontent.com',
    'github-releases.githubusercontent.com',
    'lloyd-erp-sand.vercel.app',
]);

function cleanVersion(v) {
    return String(v || '').trim().replace(/^[vV]/, '').split('+')[0].trim();
}

/**
 * Compares two semver strings, honoring prerelease ordering (e.g. 2.0.0-beta.1 < 2.0.0)
 * and ignoring +build metadata.
 */
function isNewerVersion(remote, current) {
    const rClean = cleanVersion(remote);
    const cClean = cleanVersion(current);
    if (!rClean) return false;
    if (!cClean) return true;

    const [rCore, rPre = ''] = rClean.split('-', 2);
    const [cCore, cPre = ''] = cClean.split('-', 2);

    const rParts = rCore.split('.').map(n => parseInt(n, 10) || 0);
    const cParts = cCore.split('.').map(n => parseInt(n, 10) || 0);
    const maxLen = Math.max(rParts.length, cParts.length);
    for (let i = 0; i < maxLen; i++) {
        const r = rParts[i] || 0;
        const c = cParts[i] || 0;
        if (r > c) return true;
        if (r < c) return false;
    }

    // Equal core: stable release > prerelease
    if (!rPre && cPre) return true;
    if (rPre && !cPre) return false;
    if (!rPre && !cPre) return false;

    const rIds = rPre.split('.');
    const cIds = cPre.split('.');
    const preLen = Math.max(rIds.length, cIds.length);
    for (let i = 0; i < preLen; i++) {
        const ri = rIds[i];
        const ci = cIds[i];
        if (ri === undefined) return false;
        if (ci === undefined) return true;
        const rNum = /^\d+$/.test(ri);
        const cNum = /^\d+$/.test(ci);
        if (rNum && cNum) {
            const diff = Number(ri) - Number(ci);
            if (diff !== 0) return diff > 0;
        } else if (rNum !== cNum) {
            return !rNum;
        } else if (ri !== ci) {
            return ri > ci;
        }
    }
    return false;
}

function isValidOtaUrl(rawUrl) {
    if (!rawUrl || typeof rawUrl !== 'string') return false;
    const trimmed = rawUrl.trim();
    let parsed;
    try {
        parsed = new URL(trimmed);
    } catch (_) {
        return false;
    }
    if (parsed.protocol !== 'https:') return false;
    if (parsed.username || parsed.password) return false;
    if (parsed.port && parsed.port !== '443') return false;

    const host = parsed.hostname.toLowerCase();
    const rawPath = parsed.pathname || '';
    const lowerPath = rawPath.toLowerCase();

    // Reject path traversal in raw or percent-encoded forms and backslashes.
    if (
        rawPath.includes('..') ||
        rawPath.includes('\\') ||
        lowerPath.includes('%2e') ||
        lowerPath.includes('%2f') ||
        lowerPath.includes('%5c')
    ) {
        return false;
    }

    if (host === 'github.com') {
        return (
            rawPath.startsWith('/nkpcore/lloyd-erp/releases/download/') &&
            (lowerPath.endsWith('.apk') || lowerPath.endsWith('.sha256'))
        );
    }
    if (host === 'lloyd-erp-sand.vercel.app') {
        return (
            lowerPath === '/api/ota/download' ||
            lowerPath === '/ota/download' ||
            lowerPath.endsWith('.apk')
        );
    }
    return EXACT_OTA_HOSTS.has(host);
}

function isSelfOtaLoopUrl(rawUrl) {
    if (!rawUrl || typeof rawUrl !== 'string') return true;
    const lower = rawUrl.toLowerCase();
    return (
        lower.includes('/api/ota') ||
        lower.includes('/ota/download') ||
        lower.includes('/ota/lloydattendance-latest.apk') ||
        lower.includes('downloads/lloydattendance-latest.apk')
    );
}

function normalizeSha256(raw) {
    if (!raw || typeof raw !== 'string') return null;
    const clean = raw.trim().toLowerCase().replace(/^sha256:/, '');
    return /^[0-9a-f]{64}$/.test(clean) ? clean : null;
}

function resolvePublicBaseUrl() {
    const envBase = (process.env.PUBLIC_BASE_URL || '').trim().replace(/\/+$/, '');
    if (envBase && envBase.startsWith('https://')) {
        try {
            const parsed = new URL(envBase);
            if (!parsed.username && !parsed.password && parsed.protocol === 'https:') {
                return envBase;
            }
        } catch (_) {}
    }
    return 'https://lloyd-erp-sand.vercel.app';
}

function pickApkAsset(assets) {
    const list = Array.isArray(assets) ? assets : [];
    return (
        list.find(a => {
            const name = String(a?.name || '').toLowerCase();
            return name.endsWith('.apk') && name.includes('arm64');
        }) || list.find(a => String(a?.name || '').toLowerCase().endsWith('.apk')) || null
    );
}

module.exports = {
    EXACT_OTA_HOSTS,
    cleanVersion,
    isNewerVersion,
    isValidOtaUrl,
    isSelfOtaLoopUrl,
    normalizeSha256,
    resolvePublicBaseUrl,
    pickApkAsset,
};
