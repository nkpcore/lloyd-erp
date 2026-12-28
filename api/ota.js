/**
 * Lloyd ERP — Dynamic In-App OTA Update Resolution API (Vercel Serverless / Cloud)
 * Resolves releases dynamically from GitHub Releases and fleet governance.
 * Zero stale local APK fallbacks; strict parsed URL validation; honest HTTP 503 on outages.
 */

const db = require('./lib/db');
const {
    cleanVersion,
    isNewerVersion,
    isValidOtaUrl,
    isSelfOtaLoopUrl,
    normalizeSha256,
    resolvePublicBaseUrl,
    pickApkAsset,
} = require('./lib/ota-utils');

function setCors(res) {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'GET, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization, Accept');
    res.setHeader('Cache-Control', 'no-store');
}

let cachedGhRelease = null;
let lastGhCheckTime = 0;
let lastGhFailureTime = 0;
const GH_CACHE_MS = 60000;

async function fetchSha256FromAsset(sha256BrowserUrl, headers) {
    if (!sha256BrowserUrl || !isValidOtaUrl(sha256BrowserUrl)) return null;
    try {
        // Never forward Authorization token to third-party redirects; use validated host only.
        const reqHeaders = { 'User-Agent': 'LloydERP-OTA-Server' };
        if (headers && headers.Authorization && new URL(sha256BrowserUrl).hostname.toLowerCase() === 'api.github.com') {
            reqHeaders.Authorization = headers.Authorization;
        }
        const hashResp = await fetch(sha256BrowserUrl, {
            headers: reqHeaders,
            signal: AbortSignal.timeout(2500)
        });
        if (hashResp.ok) {
            const text = await hashResp.text();
            return normalizeSha256(text.trim().split(/\s+/)[0]);
        }
    } catch (_) {}
    return null;
}

async function getLiveGitHubRelease() {
    const token = process.env.GITHUB_TOKEN || process.env.GH_TOKEN;
    const repo = process.env.GITHUB_REPOSITORY || 'nkpcore/lloyd-erp';
    const now = Date.now();
    const headers = {
        'User-Agent': 'LloydERP-OTA-Server',
        'Accept': 'application/vnd.github.v3+json'
    };
    if (token) {
        headers['Authorization'] = `Bearer ${token}`;
    }

    if (cachedGhRelease && (now - lastGhCheckTime < GH_CACHE_MS)) {
        // Retry hash fetch if metadata succeeded earlier but transient .sha256 download failed.
        if (!cachedGhRelease.sha256 && cachedGhRelease.sha256BrowserUrl) {
            cachedGhRelease.sha256 = await fetchSha256FromAsset(cachedGhRelease.sha256BrowserUrl, headers);
        }
        return cachedGhRelease;
    }
    if (lastGhFailureTime && (now - lastGhFailureTime < GH_CACHE_MS)) {
        return null;
    }

    try {
        const resp = await fetch(`https://api.github.com/repos/${repo}/releases/latest`, {
            headers,
            signal: AbortSignal.timeout(2000)
        });
        if (!resp.ok) {
            lastGhFailureTime = now;
            return null;
        }

        const release = await resp.json();
        const assets = Array.isArray(release.assets) ? release.assets : [];
        const apkAsset = pickApkAsset(assets);
        const sha256Asset = assets.find(a => String(a?.name || '').toLowerCase().endsWith('.sha256'));

        let sha256 = normalizeSha256(apkAsset && apkAsset.digest);
        if (!sha256 && sha256Asset && sha256Asset.browser_download_url) {
            sha256 = await fetchSha256FromAsset(sha256Asset.browser_download_url, headers);
        }

        cachedGhRelease = {
            version: cleanVersion(release.tag_name || release.name || ''),
            notes: release.body || release.name || 'New release available from GitHub.',
            assetId: apkAsset ? apkAsset.id : null,
            assetUrl: apkAsset ? apkAsset.url : null,
            browserDownloadUrl: apkAsset ? apkAsset.browser_download_url : null,
            sha256BrowserUrl: sha256Asset ? sha256Asset.browser_download_url : null,
            sha256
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

    if (req.method !== 'GET') {
        res.status(405).json({ error: 'Method not allowed' });
        return;
    }

    try {
        const isDownload = req.query.download === 'latest' || req.query.download === 'true' || req.query.download === '1';
        const isSha256 = req.query.sha256 === 'true' || req.query.sha256 === '1';
        const config = await db.getConfig();
        const ghRelease = await getLiveGitHubRelease();
        const baseUrl = resolvePublicBaseUrl();

        if (isSha256) {
            if (ghRelease && ghRelease.sha256) {
                res.status(200).json({
                    sha256: ghRelease.sha256,
                    version: ghRelease.version,
                    source: 'github_releases'
                });
                return;
            }
            if (ghRelease) {
                res.status(404).json({ error: 'SHA256 checksum unavailable for live GitHub release' });
                return;
            }
            if (config && normalizeSha256(config.sha256)) {
                res.status(200).json({
                    sha256: normalizeSha256(config.sha256),
                    version: config.latest_version_name || null,
                    source: 'fleet_governance'
                });
                return;
            }
            res.status(404).json({ error: 'SHA256 checksum not available for latest release' });
            return;
        }

        if (isDownload) {
            if (ghRelease && ghRelease.browserDownloadUrl) {
                if (isSelfOtaLoopUrl(ghRelease.browserDownloadUrl) || !isValidOtaUrl(ghRelease.browserDownloadUrl)) {
                    res.status(403).json({ error: 'Untrusted download URL' });
                    return;
                }
                res.writeHead(302, { 'Location': ghRelease.browserDownloadUrl });
                res.end();
                return;
            }

            if (config.download_url && !isSelfOtaLoopUrl(config.download_url)) {
                let target = config.download_url.trim();
                if (!target.startsWith('http://') && !target.startsWith('https://')) {
                    target = `${baseUrl}/${target.replace(/^\/+/, '')}`;
                }
                if (!isValidOtaUrl(target)) {
                    res.status(403).json({ error: 'Untrusted download URL' });
                    return;
                }
                res.writeHead(302, { 'Location': target });
                res.end();
                return;
            }

            res.status(503).json({ error: 'Live release APK is temporarily unavailable. Please try again shortly.' });
            return;
        }

        const clientVersion = req.query.current_version || req.query.version || '';
        const cleanClient = cleanVersion(clientVersion);

        let latestVersion = (ghRelease && ghRelease.version)
            || (config && config.latest_version_name)
            || cleanClient;

        latestVersion = cleanVersion(latestVersion);

        if (config && config.pause_updates) {
            res.status(200).json({
                has_update: false,
                latest_version: latestVersion,
                current_version: cleanClient.length > 0 ? cleanClient : latestVersion,
                download_url: null,
                release_notes: config.broadcast_notice || 'Updates are temporarily paused by administrator.',
                sha256: null,
                source: 'admin_paused',
                paused: true
            });
            return;
        }

        const hasUpdate = isNewerVersion(latestVersion, cleanClient);

        let downloadUrl = null;
        let expectedSha256 = null;
        let releaseNotes = config.broadcast_notice || 'You are running the latest version.';

        if (hasUpdate) {
            if (
                ghRelease &&
                ghRelease.browserDownloadUrl &&
                !isSelfOtaLoopUrl(ghRelease.browserDownloadUrl) &&
                isValidOtaUrl(ghRelease.browserDownloadUrl)
            ) {
                downloadUrl = ghRelease.browserDownloadUrl;
                // Never pair a live GitHub release URL with potentially stale config.sha256.
                expectedSha256 = ghRelease.sha256 || null;
            } else if (!ghRelease && config.download_url && !isSelfOtaLoopUrl(config.download_url)) {
                const dl = config.download_url.trim();
                const resolved = (dl.startsWith('http://') || dl.startsWith('https://'))
                    ? dl
                    : `${baseUrl}/${dl.replace(/^\/+/, '')}`;
                if (isValidOtaUrl(resolved)) {
                    downloadUrl = resolved;
                    expectedSha256 = normalizeSha256(config?.sha256) || null;
                }
            }

            releaseNotes = (ghRelease && ghRelease.notes)
                || config.broadcast_notice
                || `Lloyd Attendance v${latestVersion} is now available.`;
        }

        res.status(200).json({
            has_update: hasUpdate,
            latest_version: latestVersion,
            current_version: cleanClient.length > 0 ? cleanClient : latestVersion,
            download_url: downloadUrl,
            release_notes: releaseNotes,
            sha256: hasUpdate ? expectedSha256 : null,
            source: ghRelease ? 'github_releases' : 'fleet_governance'
        });
    } catch (err) {
        console.error('[API/OTA] Handler error:', err);
        res.status(503).json({
            error: 'Update service temporarily unavailable.',
            has_update: false,
            download_url: null,
            sha256: null,
            source: 'service_unavailable'
        });
    }
};

module.exports.isValidOtaUrl = isValidOtaUrl;
module.exports.isNewerVersion = isNewerVersion;
