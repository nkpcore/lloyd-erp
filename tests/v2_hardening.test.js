/**
 * v2.0.0 Security & Hardening Regression Tests
 * Runs with: node --test tests/v2_hardening.test.js
 */

'use strict';

const { test, describe } = require('node:test');
const assert = require('node:assert/strict');

const { isValidOtaUrl, isNewerVersion, isSelfOtaLoopUrl } = require('../api/lib/ota-utils.js');
const { verifyAdminAuth, issueToken, isValidSession } = require('../api/lib/auth.js');
const { getClientIp, checkRateLimit, resetMemoryBuckets } = require('../api/lib/rate-limit.js');
const accessCheckHandler = require('../api/access-check.js');
const authHandler = require('../api/auth.js');
const telemetryHandler = require('../api/telemetry.js');
const configHandler = require('../api/config.js');
const db = require('../api/lib/db.js');

describe('api/lib/ota-utils.js strict parsed URL allowlist & semver', () => {
    test('accepts official HTTPS release URLs', () => {
        assert.equal(
            isValidOtaUrl('https://github.com/nkpcore/lloyd-erp/releases/download/v2.0.0/LloydAttendance-v2.0.0-arm64.apk'),
            true
        );
        assert.equal(
            isValidOtaUrl('https://objects.githubusercontent.com/github-production-release-asset/123'),
            true
        );
        assert.equal(
            isValidOtaUrl('https://objects.githubassets.com/asset/123'),
            true
        );
        assert.equal(
            isValidOtaUrl('https://github-releases.githubusercontent.com/asset/123'),
            true
        );
        assert.equal(
            isValidOtaUrl('https://release-assets.githubusercontent.com/github-production-release-asset/123'),
            true
        );
        assert.equal(
            isValidOtaUrl('https://lloyd-erp-sand.vercel.app/api/ota/download'),
            true
        );
    });

    test('rejects substring bypasses, encoded traversal, non-443 ports, other repos, http, and credentials', () => {
        assert.equal(isValidOtaUrl('https://evil.com/?github.com/nkpcore/lloyd-erp/releases/'), false);
        assert.equal(isValidOtaUrl('https://github.com/attacker/repo/releases/download/v1/x.apk'), false);
        assert.equal(isValidOtaUrl('https://github.com/nkpcore/lloyd-erp/releases/../blob/main/x.apk'), false);
        assert.equal(isValidOtaUrl('https://github.com/nkpcore/lloyd-erp/releases/%2e%2e/blob/main/x.apk'), false);
        assert.equal(isValidOtaUrl('https://github.com/nkpcore/lloyd-erp/releases/download%2fv2/x.apk'), false);
        assert.equal(isValidOtaUrl('https://github.com:8443/nkpcore/lloyd-erp/releases/download/v2/x.apk'), false);
        assert.equal(isValidOtaUrl('http://lloyd-erp-sand.vercel.app/api/ota/download'), false);
        assert.equal(isValidOtaUrl('https://user:pass@github.com/nkpcore/lloyd-erp/releases/download/v2/x.apk'), false);
        assert.equal(isValidOtaUrl('https://github.com.evil.com/nkpcore/lloyd-erp/releases/'), false);
        assert.equal(isValidOtaUrl('https://raw.githubusercontent.com/nkpcore/lloyd-erp/main/x.apk'), false);
        assert.equal(isValidOtaUrl(''), false);
    });

    test('isSelfOtaLoopUrl blocks both /api/ota and /ota/download', () => {
        assert.equal(isSelfOtaLoopUrl('https://lloyd-erp-sand.vercel.app/api/ota/download'), true);
        assert.equal(isSelfOtaLoopUrl('https://lloyd-erp-sand.vercel.app/ota/download'), true);
        assert.equal(isSelfOtaLoopUrl('https://github.com/nkpcore/lloyd-erp/releases/download/v2.0.0/app.apk'), false);
    });

    test('isNewerVersion compares 2.0.0+1077 above 1.0.47 and handles prereleases', () => {
        assert.equal(isNewerVersion('2.0.0+1077', '1.0.47'), true);
        assert.equal(isNewerVersion('v1.0.10', '1.0.9'), true);
        assert.equal(isNewerVersion('2.0.0', '2.0.0+1077'), false);
        assert.equal(isNewerVersion('1.0.47', '2.0.0'), false);
        assert.equal(isNewerVersion('2.0.0-beta.1', '2.0.0'), false);
        assert.equal(isNewerVersion('2.0.0', '2.0.0-beta.1'), true);
        assert.equal(isNewerVersion('2.0.0-beta.2', '2.0.0-beta.1'), true);
    });
});

describe('api/lib/auth.js fail-closed guard', () => {
    test('rejects default lloyderp password whenever ADMIN_PASSWORD is unset unless explicitly opted in', () => {
        const savedPw = process.env.ADMIN_PASSWORD;
        const savedNodeEnv = process.env.NODE_ENV;
        const savedVercel = process.env.VERCEL;
        const savedAllow = process.env.ALLOW_DEV_DEFAULT_PASSWORD;
        try {
            delete process.env.ADMIN_PASSWORD;
            delete process.env.NODE_ENV;
            delete process.env.VERCEL;
            delete process.env.ALLOW_DEV_DEFAULT_PASSWORD;
            assert.equal(
                verifyAdminAuth({ headers: { authorization: 'Bearer lloyderp' } }),
                false
            );
            assert.equal(isValidSession('12345.deadbeef'), false);

            process.env.ALLOW_DEV_DEFAULT_PASSWORD = '1';
            assert.equal(
                verifyAdminAuth({ headers: { authorization: 'Bearer lloyderp' } }),
                true
            );

            process.env.NODE_ENV = 'production';
            assert.equal(
                verifyAdminAuth({ headers: { authorization: 'Bearer lloyderp' } }),
                false
            );
        } finally {
            if (savedPw === undefined) delete process.env.ADMIN_PASSWORD;
            else process.env.ADMIN_PASSWORD = savedPw;
            if (savedNodeEnv === undefined) delete process.env.NODE_ENV;
            else process.env.NODE_ENV = savedNodeEnv;
            if (savedVercel === undefined) delete process.env.VERCEL;
            else process.env.VERCEL = savedVercel;
            if (savedAllow === undefined) delete process.env.ALLOW_DEV_DEFAULT_PASSWORD;
            else process.env.ALLOW_DEV_DEFAULT_PASSWORD = savedAllow;
        }
    });
});

describe('api/access-check.js non-enumerating status check', () => {
    function makeMockRes() {
        return {
            statusCode: 200,
            headers: {},
            body: null,
            setHeader(k, v) { this.headers[k] = v; },
            status(c) { this.statusCode = c; return this; },
            json(d) { this.body = d; },
            end() {},
        };
    }

    test('returns 400 when neither device_id nor student_id is supplied', async () => {
        const res = makeMockRes();
        await accessCheckHandler({ method: 'POST', body: {} }, res);
        assert.equal(res.statusCode, 400);
    });

    test('returns only booleans for requested device/student without exposing ban arrays', async () => {
        const res = makeMockRes();
        await accessCheckHandler({ method: 'POST', body: { device_id: 'dev-clean-xyz', student_id: 999999 } }, res);
        assert.equal(res.statusCode, 200);
        assert.equal(res.body.is_banned, false);
        assert.equal('banned_devices' in res.body, false);
        assert.equal('banned_students' in res.body, false);
    });
});

describe('claude-bughunter hardening regressions', () => {
    function makeMockRes() {
        return {
            statusCode: 200,
            headers: {},
            body: null,
            setHeader(k, v) { this.headers[k.toLowerCase()] = v; },
            status(c) { this.statusCode = c; return this; },
            json(d) { this.body = d; return this; },
            end() {},
        };
    }

    test('issueToken emits 3-part nonce HMAC token and verifyAdminAuth blocks body password by default', () => {
        const saved = process.env.ADMIN_PASSWORD;
        process.env.ADMIN_PASSWORD = 'super-secret-unit-test-pw';
        try {
            const tok = issueToken();
            assert.equal(tok.split('.').length, 3);
            assert.equal(isValidSession(tok), true);
            assert.equal(isValidSession(tok.replace(/[0-9a-f]$/, c => (c === '0' ? '1' : '0'))), false);
            assert.equal(
                verifyAdminAuth({ headers: {}, body: { password: 'super-secret-unit-test-pw' } }),
                false
            );
            assert.equal(
                verifyAdminAuth({ headers: {}, body: { password: 'super-secret-unit-test-pw' } }, null, { allowBodyPassword: true }),
                true
            );
        } finally {
            if (saved === undefined) delete process.env.ADMIN_PASSWORD;
            else process.env.ADMIN_PASSWORD = saved;
        }
    });

    test('getClientIp prefers edge-managed headers over spoofed first X-Forwarded-For hop', () => {
        assert.equal(
            getClientIp({ headers: { 'x-vercel-forwarded-for': '203.0.113.9', 'x-forwarded-for': '1.2.3.4, 203.0.113.9' } }),
            '203.0.113.9'
        );
        assert.equal(
            getClientIp({ headers: { 'x-forwarded-for': '1.2.3.4, 198.51.100.7' } }),
            '198.51.100.7'
        );
    });

    test('api/auth.js returns 429 after repeated attempts from same IP', async () => {
        resetMemoryBuckets();
        const saved = process.env.ADMIN_PASSWORD;
        process.env.ADMIN_PASSWORD = 'super-secret-unit-test-pw';
        try {
            let lastStatus = 0;
            for (let i = 0; i < 13; i++) {
                const res = makeMockRes();
                await authHandler(
                    { method: 'POST', headers: { 'x-real-ip': '198.51.100.42' }, body: { password: 'wrong' } },
                    res
                );
                lastStatus = res.statusCode;
            }
            assert.equal(lastStatus, 429);
        } finally {
            resetMemoryBuckets();
            if (saved === undefined) delete process.env.ADMIN_PASSWORD;
            else process.env.ADMIN_PASSWORD = saved;
        }
    });

    test('isValidOtaUrl blocks non-APK GitHub release paths and arbitrary vercel paths', () => {
        assert.equal(isValidOtaUrl('https://github.com/nkpcore/lloyd-erp/releases/tag/v2.0.0'), false);
        assert.equal(isValidOtaUrl('https://github.com/nkpcore/lloyd-erp/releases/download/v2.0.0/notes.txt'), false);
        assert.equal(isValidOtaUrl('https://lloyd-erp-sand.vercel.app/admin'), false);
        assert.equal(
            isValidOtaUrl('https://github.com/nkpcore/lloyd-erp/releases/download/v2.0.0/app.apk.sha256'),
            true
        );
    });

    test('api/telemetry.js clamps future timestamps and api/config.js ignores telemetry for latest_version_name', async () => {
        const os = require('node:os');
        const fs = require('node:fs');
        const path = require('node:path');
        const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'lloyd-sec-'));
        const origCwd = process.cwd();
        const origFetch = global.fetch;
        process.chdir(tmpDir);
        resetMemoryBuckets();
        try {
            global.fetch = async () => new Response('Not Found', { status: 404 });
            const postRes = makeMockRes();
            await telemetryHandler({
                method: 'POST',
                headers: { 'x-real-ip': '203.0.113.55' },
                body: { device_id: 'poison-dev', app_version: '99.9.9', timestamp: '2099-01-01T00:00:00.000Z' },
            }, postRes);
            assert.equal(postRes.statusCode, 200);

            const cfgRes = makeMockRes();
            await configHandler({ method: 'GET', url: '/api/config', query: {}, headers: {} }, cfgRes);
            assert.equal(cfgRes.statusCode, 200);
            assert.notEqual(cfgRes.body.latest_version_name, '99.9.9');

            const records = await db.getTelemetryRecords();
            const poisoned = records.find(r => r.device_id === 'poison-dev');
            assert.ok(poisoned);
            assert.ok(Date.parse(poisoned.timestamp) <= Date.now() + 300_000);
        } finally {
            process.chdir(origCwd);
            global.fetch = origFetch;
            resetMemoryBuckets();
            fs.rmSync(tmpDir, { recursive: true, force: true });
        }
    });

    test('updateBanSets unbans mixed-case device IDs cleanly', async () => {
        const os = require('node:os');
        const fs = require('node:fs');
        const path = require('node:path');
        const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'lloyd-ban-'));
        const origCwd = process.cwd();
        process.chdir(tmpDir);
        try {
            const pathKey = require.resolve('../api/lib/db.js');
            delete require.cache[pathKey];
            const freshDb = require('../api/lib/db.js');
            const banRes = await freshDb.updateBanSets({ deviceId: 'ABC-Device-1', action: 'ban' });
            assert.equal(banRes.ok, true);
            assert.equal(banRes.isDeviceBanned, true);
            const unbanRes = await freshDb.updateBanSets({ deviceId: 'abc-device-1', action: 'unban' });
            assert.equal(unbanRes.ok, true);
            assert.equal(unbanRes.isDeviceBanned, false);
            const sets = await freshDb.getBanSets();
            assert.equal(sets.bannedDevicesLower.has('abc-device-1'), false);
        } finally {
            process.chdir(origCwd);
            fs.rmSync(tmpDir, { recursive: true, force: true });
        }
    });
});

describe('admin v2 telemetry & remote config contracts', () => {
    function makeMockRes() {
        return {
            statusCode: 200,
            headers: {},
            body: null,
            setHeader(k, v) { this.headers[k.toLowerCase()] = v; },
            status(c) { this.statusCode = c; return this; },
            json(d) { this.body = d; return this; },
            end() {},
        };
    }

    test('api/telemetry.js stores operational fields, sanitizes enums/ranges, and drops forbidden keys', async () => {
        const os = require('node:os');
        const fs = require('node:fs');
        const path = require('node:path');
        const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'lloyd-telv2-'));
        const origCwd = process.cwd();
        process.chdir(tmpDir);
        resetMemoryBuckets();
        try {
            const pathKey = require.resolve('../api/lib/db.js');
            delete require.cache[pathKey];
            const telKey = require.resolve('../api/telemetry.js');
            delete require.cache[telKey];
            const freshDb = require('../api/lib/db.js');
            const freshTelemetry = require('../api/telemetry.js');

            const res = makeMockRes();
            await freshTelemetry({
                method: 'POST',
                headers: { 'x-real-ip': '198.51.100.88' },
                body: {
                    device_id: 'v2-dev-01',
                    app_version: '2.0.0',
                    section: 'B-2',
                    semester: '4',
                    home_layout: 'editorial',
                    theme_mode: 'light',
                    palette_id: 'honey',
                    attendance_goal: 80,
                    sdk_int: 36,
                    app_lock_enabled: true,
                    notifications_enabled: true,
                    last_sync_ok: true,
                    // Forbidden sensitive fields must be dropped
                    password: 'secret',
                    access_token: 'tok',
                    overall_pct: 84.5,
                    marks: { math: 90 },
                    fees: 50000,
                    email: 'x@example.com',
                    phone: '9999999999',
                },
            }, res);
            assert.equal(res.statusCode, 200);

            const badEnumRes = makeMockRes();
            await freshTelemetry({
                method: 'POST',
                headers: { 'x-real-ip': '198.51.100.89' },
                body: {
                    device_id: 'v2-dev-02',
                    home_layout: 'invalid_layout',
                    theme_mode: 'neon',
                    attendance_goal: 200,
                    sdk_int: 5,
                },
            }, badEnumRes);
            assert.equal(badEnumRes.statusCode, 200);

            const recs = await freshDb.getTelemetryRecords();
            const r1 = recs.find(r => r.device_id === 'v2-dev-01');
            assert.ok(r1);
            assert.equal(r1.section, 'B-2');
            assert.equal(r1.home_layout, 'editorial');
            assert.equal(r1.attendance_goal, 80);
            assert.equal(r1.app_lock_enabled, true);
            for (const forbidden of ['password', 'access_token', 'overall_pct', 'marks', 'fees', 'email', 'phone']) {
                assert.equal(forbidden in r1, false, `forbidden key ${forbidden} leaked`);
            }

            const r2 = recs.find(r => r.device_id === 'v2-dev-02');
            assert.ok(r2);
            assert.equal('home_layout' in r2, false);
            assert.equal('theme_mode' in r2, false);
            assert.equal('attendance_goal' in r2, false);
            assert.equal('sdk_int' in r2, false);
        } finally {
            process.chdir(origCwd);
            resetMemoryBuckets();
            fs.rmSync(tmpDir, { recursive: true, force: true });
        }
    });

    test('api/config.js validates remote controls, feature_flags, empty download_url, and support_url', async () => {
        const os = require('node:os');
        const fs = require('node:fs');
        const path = require('node:path');
        const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'lloyd-cfgv2-'));
        const origCwd = process.cwd();
        const savedPw = process.env.ADMIN_PASSWORD;
        process.env.ADMIN_PASSWORD = 'cfg-test-password-123';
        process.chdir(tmpDir);
        resetMemoryBuckets();
        try {
            const dbKey = require.resolve('../api/lib/db.js');
            delete require.cache[dbKey];
            const cfgKey = require.resolve('../api/config.js');
            delete require.cache[cfgKey];
            const freshCfg = require('../api/config.js');
            const token = issueToken();
            const authHeaders = { authorization: `Bearer ${token}` };

            // Valid full control update including clearing download_url with ''
            const okRes = makeMockRes();
            await freshCfg({
                method: 'POST',
                headers: authHeaders,
                body: {
                    broadcast_severity: 'warn',
                    ota_channel: 'beta',
                    force_refresh_interval_min: 120,
                    default_goal: 0,
                    download_url: '',
                    support_url: 'https://github.com/nkpcore/lloyd-erp/issues',
                    feature_flags: { simulator: false, extra_bogus_flag: false },
                },
            }, okRes);
            assert.equal(okRes.statusCode, 200);
            assert.equal(okRes.body.config.broadcast_severity, 'warn');
            assert.equal(okRes.body.config.ota_channel, 'beta');
            assert.equal(okRes.body.config.force_refresh_interval_min, 120);
            assert.equal(okRes.body.config.default_goal, 0);
            assert.equal(okRes.body.config.download_url, null);
            assert.equal(okRes.body.config.feature_flags.simulator, false);
            assert.equal(okRes.body.config.feature_flags.receipts, true);
            assert.equal('extra_bogus_flag' in okRes.body.config.feature_flags, false);

            // Invalid support_url (http)
            const badSup = makeMockRes();
            await freshCfg({
                method: 'POST',
                headers: authHeaders,
                body: { support_url: 'http://insecure.example.com' },
            }, badSup);
            assert.equal(badSup.statusCode, 400);

            // Out-of-range refresh interval
            const badIv = makeMockRes();
            await freshCfg({
                method: 'POST',
                headers: authHeaders,
                body: { force_refresh_interval_min: 5 },
            }, badIv);
            assert.equal(badIv.statusCode, 400);

            // Invalid broadcast severity
            const badSev = makeMockRes();
            await freshCfg({
                method: 'POST',
                headers: authHeaders,
                body: { broadcast_severity: 'critical' },
            }, badSev);
            assert.equal(badSev.statusCode, 400);
        } finally {
            process.chdir(origCwd);
            resetMemoryBuckets();
            if (savedPw === undefined) delete process.env.ADMIN_PASSWORD;
            else process.env.ADMIN_PASSWORD = savedPw;
            fs.rmSync(tmpDir, { recursive: true, force: true });
        }
    });

    test('api/ota.js suppresses update popup for legacy 1.x while keeping 0.0.0 and 2.x active', async () => {
        const origFetch = global.fetch;
        try {
            global.fetch = async (url) => {
                if (String(url).includes('/releases/latest')) {
                    return new Response(JSON.stringify({
                        tag_name: 'v2.0.1',
                        body: 'Release notes',
                        assets: [{
                            name: 'LloydAttendance-v2.0.1-arm64.apk',
                            browser_download_url: 'https://github.com/nkpcore/lloyd-erp/releases/download/v2.0.1/LloydAttendance-v2.0.1-arm64.apk',
                            digest: 'sha256:79bbba385d5c86962c356774e12ab0eed51df04ce400694b1349de2f2ad341e2',
                        }],
                    }), { status: 200, headers: { 'Content-Type': 'application/json' } });
                }
                return new Response('Not Found', { status: 404 });
            };
            const otaKey = require.resolve('../api/ota.js');
            delete require.cache[otaKey];
            const freshOta = require('../api/ota.js');

            const v1 = makeMockRes();
            await freshOta({ method: 'GET', query: { current_version: '1.0.47' } }, v1);
            assert.equal(v1.statusCode, 200);
            assert.equal(v1.body.has_update, false);
            assert.equal(v1.body.download_url, null);
            assert.equal(v1.body.source, 'legacy_v1_suppressed');

            const v1Ua = makeMockRes();
            await freshOta({ method: 'GET', query: {}, headers: { 'user-agent': 'LloydERP-Android/1.0.49' } }, v1Ua);
            assert.equal(v1Ua.statusCode, 200);
            assert.equal(v1Ua.body.has_update, false);
            assert.equal(v1Ua.body.source, 'legacy_v1_suppressed');

            const v2 = makeMockRes();
            await freshOta({ method: 'GET', query: { current_version: '2.0.0' } }, v2);
            assert.equal(v2.statusCode, 200);
            assert.equal(v2.body.has_update, true);
            assert.equal(v2.body.latest_version, '2.0.1');

            const dl = makeMockRes();
            await freshOta({ method: 'GET', query: { current_version: '0.0.0' } }, dl);
            assert.equal(dl.statusCode, 200);
            assert.equal(dl.body.has_update, true);
        } finally {
            global.fetch = origFetch;
        }
    });

    test('updateBanSets unbanning the LAST banned device/student in Redis does not resurrect legacy config bans', async () => {
        const origFetch = global.fetch;
        const savedUrl = process.env.UPSTASH_REDIS_REST_URL;
        const savedTok = process.env.UPSTASH_REDIS_REST_TOKEN;
        const kv = new Map();
        const sets = new Map();
        kv.set('lloyd_fleet_config', JSON.stringify({
            banned_devices: ['LAST-DEV-1'],
            banned_students: [42424],
        }));
        sets.set('lloyd_fleet_banned_devices', new Set(['LAST-DEV-1']));
        sets.set('lloyd_fleet_banned_students', new Set(['42424']));

        process.env.UPSTASH_REDIS_REST_URL = 'https://mock-upstash.local';
        process.env.UPSTASH_REDIS_REST_TOKEN = 'mock-token';
        try {
            global.fetch = async (_url, opts) => {
                const cmd = JSON.parse(opts.body);
                const [op, key, ...args] = cmd;
                const upper = String(op).toUpperCase();
                let result = null;
                if (upper === 'GET') result = kv.has(key) ? kv.get(key) : null;
                else if (upper === 'SET') { kv.set(key, args[0]); result = 'OK'; }
                else if (upper === 'EXISTS') result = (sets.has(key) && sets.get(key).size > 0) ? 1 : 0;
                else if (upper === 'SMEMBERS') result = sets.has(key) ? Array.from(sets.get(key)) : [];
                else if (upper === 'SADD') {
                    if (!sets.has(key)) sets.set(key, new Set());
                    let added = 0;
                    for (const a of args) { if (!sets.get(key).has(a)) { sets.get(key).add(a); added++; } }
                    result = added;
                } else if (upper === 'SREM') {
                    let removed = 0;
                    const s = sets.get(key);
                    if (s) {
                        for (const a of args) { if (s.delete(a)) removed++; }
                        // Mirror real Redis behavior: deleting the last member deletes the set key!
                        if (s.size === 0) sets.delete(key);
                    }
                    result = removed;
                }
                return new Response(JSON.stringify({ result }), { status: 200, headers: { 'Content-Type': 'application/json' } });
            };

            const dbKey = require.resolve('../api/lib/db.js');
            delete require.cache[dbKey];
            const freshDb = require('../api/lib/db.js');

            const devUnban = await freshDb.updateBanSets({ deviceId: 'last-dev-1', action: 'unban' });
            assert.equal(devUnban.ok, true);
            assert.equal(devUnban.isDeviceBanned, false);
            assert.deepEqual(devUnban.config.banned_devices, []);
            assert.deepEqual(devUnban.config.banned_students, [42424]);

            const stuUnban = await freshDb.updateBanSets({ studentId: 42424, action: 'unban' });
            assert.equal(stuUnban.ok, true);
            assert.equal(stuUnban.isStudentBanned, false);
            assert.deepEqual(stuUnban.config.banned_devices, []);
            assert.deepEqual(stuUnban.config.banned_students, []);

            const afterSets = await freshDb.getBanSets();
            assert.equal(afterSets.bannedDevices.size, 0);
            assert.equal(afterSets.bannedStudents.size, 0);
        } finally {
            global.fetch = origFetch;
            if (savedUrl === undefined) delete process.env.UPSTASH_REDIS_REST_URL;
            else process.env.UPSTASH_REDIS_REST_URL = savedUrl;
            if (savedTok === undefined) delete process.env.UPSTASH_REDIS_REST_TOKEN;
            else process.env.UPSTASH_REDIS_REST_TOKEN = savedTok;
        }
    });

    test('upsertTelemetryRecord preserves existing student_name and student_id across blank boot pings', async () => {
        const os = require('node:os');
        const fs = require('node:fs');
        const path = require('node:path');
        const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'lloyd-merge-'));
        const origCwd = process.cwd();
        process.chdir(tmpDir);
        try {
            const dbKey = require.resolve('../api/lib/db.js');
            delete require.cache[dbKey];
            const freshDb = require('../api/lib/db.js');

            const r1 = await freshDb.upsertTelemetryRecord({
                device_id: 'merge-dev-1',
                student_id: 55501,
                student_name: 'Sample Name',
                section: 'A-1',
                app_version: '2.0.1',
            });
            assert.equal(r1.ok, true);

            const r2 = await freshDb.upsertTelemetryRecord({
                device_id: 'merge-dev-1',
                student_id: 0,
                student_name: '   ',
                section: '',
                app_version: '2.0.1',
                device_model: 'Pixel 8',
            });
            assert.equal(r2.ok, true);
            assert.equal(r2.record.student_name, 'Sample Name');
            assert.equal(r2.record.student_id, 55501);
            assert.equal(r2.record.section, 'A-1');
            assert.equal(r2.record.device_model, 'Pixel 8');
        } finally {
            process.chdir(origCwd);
            fs.rmSync(tmpDir, { recursive: true, force: true });
        }
    });
});
