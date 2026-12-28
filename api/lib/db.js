/**
 * Lloyd ERP — Unified Fleet Persistence Layer
 * Selects a SINGLE authoritative store (Upstash REST → Redis TCP → local disk/memory)
 * to prevent split-brain writes and resurrected deletions.
 */

'use strict';

const fs = require('fs');
const path = require('path');

let redisClient = null;
let isConnecting = false;
let redisFailedAt = 0;
let lastRedisError = null;
const REDIS_RETRY_COOLDOWN_MS = 5000;

const CONFIG_KEY = 'lloyd_fleet_config';
const TELEMETRY_KEY = 'lloyd_fleet_telemetry';
const FEEDBACK_REDIS_KEY = 'lloyd_fleet_feedback';
const BANNED_DEVICES_SET_KEY = 'lloyd_fleet_banned_devices';
const BANNED_STUDENTS_SET_KEY = 'lloyd_fleet_banned_students';

// Local-dev runtime caches (used ONLY when no remote store is configured).
let memConfig = null;
let memTelemetry = new Map();
let memFeedback = null;
let diskTelemetryLoaded = false;

function getLocalConfigPath() {
    return path.join(process.cwd(), 'fleet_config.json');
}

function getLocalTelemetryPath() {
    return path.join(process.cwd(), 'fleet_telemetry.json');
}

function getLocalFeedbackPath() {
    return path.join(process.cwd(), 'feedback_store.json');
}

function defaultConfig() {
    return {
        min_version_code: 1,
        min_recommended_version_code: 0,
        latest_version_name: null,
        latest_version_code: null,
        download_url: null,
        sha256: null,
        ota_channel: 'stable',
        banned_students: [],
        banned_devices: [],
        broadcast_notice: null,
        broadcast_severity: 'info',
        broadcast_expires_at: null,
        mandatory_update: false,
        maintenance_mode: false,
        maintenance_message: 'Lloyd ERP service is currently undergoing routine maintenance.',
        pause_updates: false,
        notifications_enabled: true,
        telemetry_enabled: true,
        feedback_enabled: true,
        force_refresh_interval_min: 60,
        default_goal: 75,
        support_url: null,
        feature_flags: {
            simulator: true,
            receipts: true,
            syllabus: true,
            widget_studio: true,
            appearance: true,
            auto_ota: true,
        },
    };
}

function readDiskConfig() {
    const defaults = defaultConfig();
    try {
        const p = getLocalConfigPath();
        if (fs.existsSync(p)) {
            const diskData = JSON.parse(fs.readFileSync(p, 'utf8'));
            return { ...defaults, ...diskData };
        }
    } catch (_) {}
    return defaults;
}

function readDiskTelemetry() {
    try {
        const p = getLocalTelemetryPath();
        if (fs.existsSync(p)) {
            const data = JSON.parse(fs.readFileSync(p, 'utf8'));
            if (Array.isArray(data)) return data;
            if (data && typeof data === 'object') return Object.values(data);
        }
    } catch (_) {}
    return [];
}

function readDiskFeedback() {
    try {
        const p = getLocalFeedbackPath();
        if (fs.existsSync(p)) {
            const data = JSON.parse(fs.readFileSync(p, 'utf8'));
            if (Array.isArray(data)) return data;
        }
    } catch (_) {}
    return [];
}

function getUpstashRestConfig() {
    const restUrl = process.env.KV_REST_API_URL || process.env.UPSTASH_REDIS_REST_URL;
    const restToken = process.env.KV_REST_API_TOKEN || process.env.UPSTASH_REDIS_REST_TOKEN;
    if (restUrl && restToken) {
        return { url: restUrl.replace(/\/+$/, ''), token: restToken };
    }
    return null;
}

function hasRedisTcpConfigured() {
    const redisUrl = process.env.REDIS_URL || process.env.KV_URL;
    return Boolean(redisUrl && redisUrl !== '[SENSITIVE]');
}

function getAuthoritativeStore() {
    if (getUpstashRestConfig()) return 'upstash';
    if (hasRedisTcpConfigured()) return 'redis';
    return 'local';
}

async function upstashRestExec(command, ...args) {
    const conf = getUpstashRestConfig();
    if (!conf) return { ok: false, configured: false, error: 'Upstash REST not configured' };
    try {
        const resp = await fetch(`${conf.url}`, {
            method: 'POST',
            headers: {
                'Authorization': `Bearer ${conf.token}`,
                'Content-Type': 'application/json',
            },
            body: JSON.stringify([command, ...args]),
            signal: AbortSignal.timeout(1200),
        });
        if (!resp.ok) {
            const errText = await resp.text().catch(() => '');
            return { ok: false, configured: true, error: `Upstash HTTP ${resp.status}${errText ? ': ' + errText : ''}` };
        }
        const data = await resp.json();
        if (data && data.error) {
            return { ok: false, configured: true, error: String(data.error) };
        }
        return { ok: true, configured: true, result: data ? data.result : null };
    } catch (err) {
        return { ok: false, configured: true, error: (err && err.message) ? err.message : 'Upstash request failed' };
    }
}

async function getRedis() {
    const redisUrl = process.env.REDIS_URL || process.env.KV_URL;
    if (!redisUrl || redisUrl === '[SENSITIVE]') return null;

    if (redisFailedAt && (Date.now() - redisFailedAt < REDIS_RETRY_COOLDOWN_MS)) {
        return null;
    }

    if (redisClient && redisClient.isOpen) return redisClient;
    if (isConnecting) return null;
    isConnecting = true;

    let client = null;
    let timer = null;
    try {
        const { createClient } = require('redis');
        client = createClient({
            url: redisUrl,
            socket: {
                connectTimeout: 1000,
                reconnectStrategy: false,
            },
        });

        client.on('error', (err) => {
            redisFailedAt = Date.now();
            lastRedisError = (err && err.message) ? err.message : 'Redis client error';
        });

        const connectPromise = client.connect();
        const timeoutPromise = new Promise((_, reject) => {
            timer = setTimeout(() => reject(new Error('Redis timeout')), 1000);
        });

        await Promise.race([connectPromise, timeoutPromise]);
        clearTimeout(timer);
        redisClient = client;
        redisFailedAt = 0;
        lastRedisError = null;
        isConnecting = false;
        return client;
    } catch (e) {
        if (timer) clearTimeout(timer);
        // Disconnect timed-out/failed clients to avoid leaked sockets.
        if (client) {
            try {
                await Promise.race([
                    client.disconnect().catch(() => {}),
                    new Promise((resolve) => setTimeout(resolve, 200)),
                ]);
            } catch (_) {}
        }
        redisFailedAt = Date.now();
        lastRedisError = (e && e.message) ? e.message : 'Redis connection failed';
        isConnecting = false;
        return null;
    }
}

async function redisTcpExec(op) {
    if (!hasRedisTcpConfigured()) {
        return { ok: false, configured: false, error: 'Redis TCP not configured' };
    }
    let timer = null;
    try {
        const redis = await getRedis();
        if (!redis) {
            return { ok: false, configured: true, error: lastRedisError || 'Redis client unavailable' };
        }
        const result = await Promise.race([
            op(redis),
            new Promise((_, reject) => {
                timer = setTimeout(() => reject(new Error('Redis operation timeout')), 1500);
            }),
        ]);
        clearTimeout(timer);
        return { ok: true, configured: true, result };
    } catch (err) {
        if (timer) clearTimeout(timer);
        return { ok: false, configured: true, error: (err && err.message) ? err.message : 'Redis operation failed' };
    }
}

async function storeExec(upstashOp, redisOp) {
    const store = getAuthoritativeStore();
    if (store === 'upstash') return upstashOp();
    if (store === 'redis') return redisTcpExec(redisOp);
    return { ok: true, mode: 'local', result: null };
}

function ensureMemTelemetryLoaded() {
    if (!diskTelemetryLoaded) {
        diskTelemetryLoaded = true;
        for (const item of readDiskTelemetry()) {
            if (item && item.device_id && !memTelemetry.has(String(item.device_id))) {
                memTelemetry.set(String(item.device_id), item);
            }
        }
    }
}

function ensureMemFeedbackLoaded() {
    if (memFeedback === null) {
        memFeedback = readDiskFeedback();
    }
}

async function getConfig() {
    const store = getAuthoritativeStore();
    if (store === 'upstash') {
        const res = await upstashRestExec('get', CONFIG_KEY);
        if (res.ok && res.result) {
            const parsed = typeof res.result === 'string' ? JSON.parse(res.result) : res.result;
            memConfig = { ...defaultConfig(), ...parsed };
            return { ...memConfig };
        }
        return memConfig ? { ...memConfig } : defaultConfig();
    }
    if (store === 'redis') {
        const res = await redisTcpExec((redis) => redis.get(CONFIG_KEY));
        if (res.ok && res.result) {
            const parsed = JSON.parse(res.result);
            memConfig = { ...defaultConfig(), ...parsed };
            return { ...memConfig };
        }
        return memConfig ? { ...memConfig } : defaultConfig();
    }

    if (memConfig) return { ...memConfig };
    memConfig = readDiskConfig();
    return { ...memConfig };
}

async function saveConfig(config) {
    const nextConfig = { ...defaultConfig(), ...config };
    const serialized = JSON.stringify(nextConfig);

    const store = getAuthoritativeStore();
    if (store !== 'local') {
        const writeRes = await storeExec(
            () => upstashRestExec('set', CONFIG_KEY, serialized),
            (redis) => redis.set(CONFIG_KEY, serialized)
        );
        if (!writeRes.ok) {
            return { ok: false, error: writeRes.error };
        }
        memConfig = nextConfig;
        return { ok: true, config: { ...nextConfig } };
    }

    memConfig = nextConfig;
    try {
        fs.writeFileSync(getLocalConfigPath(), JSON.stringify(memConfig, null, 2), 'utf8');
    } catch (_) {}
    return { ok: true, config: { ...memConfig } };
}

function normalizeBanSets(devices, students) {
    const devSet = new Set();
    const devLower = new Set();
    for (const d of devices || []) {
        const trimmed = String(d || '').trim();
        if (trimmed) {
            devSet.add(trimmed);
            devLower.add(trimmed.toLowerCase());
        }
    }
    const stuSet = new Set();
    for (const s of students || []) {
        const parsed = Number(s);
        if (Number.isInteger(parsed) && parsed > 0) {
            stuSet.add(parsed);
        }
    }
    return {
        bannedDevices: devSet,
        bannedDevicesLower: devLower,
        bannedStudents: stuSet,
    };
}

/**
 * Returns authoritative ban sets from the active store.
 * Falls back to legacy config.banned_* arrays only if the Redis set key has not been created yet.
 */
async function getBanSets() {
    const store = getAuthoritativeStore();
    if (store === 'local') {
        const cfg = await getConfig();
        return normalizeBanSets(cfg.banned_devices, cfg.banned_students);
    }

    const [devExistsRes, stuExistsRes] = await Promise.all([
        storeExec(() => upstashRestExec('exists', BANNED_DEVICES_SET_KEY), (r) => r.exists(BANNED_DEVICES_SET_KEY)),
        storeExec(() => upstashRestExec('exists', BANNED_STUDENTS_SET_KEY), (r) => r.exists(BANNED_STUDENTS_SET_KEY)),
    ]);

    if (!devExistsRes.ok || !stuExistsRes.ok) {
        throw new Error(devExistsRes.error || stuExistsRes.error || 'Failed to read ban sets');
    }

    let cfgFallback = null;
    let devices = [];
    let students = [];

    if (Number(devExistsRes.result) > 0) {
        const res = await storeExec(
            () => upstashRestExec('smembers', BANNED_DEVICES_SET_KEY),
            (r) => r.sMembers(BANNED_DEVICES_SET_KEY)
        );
        if (!res.ok) throw new Error(res.error || 'Failed to read banned devices');
        devices = Array.isArray(res.result) ? res.result : [];
    } else {
        cfgFallback = await getConfig();
        devices = Array.isArray(cfgFallback.banned_devices) ? cfgFallback.banned_devices : [];
    }

    if (Number(stuExistsRes.result) > 0) {
        const res = await storeExec(
            () => upstashRestExec('smembers', BANNED_STUDENTS_SET_KEY),
            (r) => r.sMembers(BANNED_STUDENTS_SET_KEY)
        );
        if (!res.ok) throw new Error(res.error || 'Failed to read banned students');
        students = Array.isArray(res.result) ? res.result : [];
    } else {
        cfgFallback = cfgFallback || await getConfig();
        students = Array.isArray(cfgFallback.banned_students) ? cfgFallback.banned_students : [];
    }

    return normalizeBanSets(devices, students);
}

/**
 * Atomic ban/unban mutation safe on stateless Upstash REST and TCP Redis via SADD/SREM.
 * Seeds existing config-only bans once before mutating so upgrade never clears legacy bans.
 */
const MAX_TELEMETRY_RECORDS = 5000;

async function updateBanSets({ deviceId = null, studentId = null, action }) {
    const isBan = action === 'ban';
    const cleanDevice = deviceId ? String(deviceId).trim().toLowerCase() : '';
    const parsedStu = studentId !== null && studentId !== undefined ? Number(studentId) : 0;
    const cleanStudent = Number.isInteger(parsedStu) && parsedStu > 0 ? String(parsedStu) : '';
    const store = getAuthoritativeStore();

    if (store === 'local') {
        const cfg = await getConfig();
        const sets = normalizeBanSets(cfg.banned_devices, cfg.banned_students);
        if (cleanDevice) {
            if (isBan) {
                sets.bannedDevices.add(cleanDevice);
                sets.bannedDevicesLower.add(cleanDevice);
            } else {
                for (const d of Array.from(sets.bannedDevices)) {
                    if (d.toLowerCase() === cleanDevice) {
                        sets.bannedDevices.delete(d);
                    }
                }
                sets.bannedDevicesLower.delete(cleanDevice);
            }
        }
        if (cleanStudent) {
            const num = Number(cleanStudent);
            if (isBan) sets.bannedStudents.add(num);
            else sets.bannedStudents.delete(num);
        }
        const saved = await saveConfig({
            ...cfg,
            banned_devices: Array.from(sets.bannedDevices),
            banned_students: Array.from(sets.bannedStudents),
        });
        if (!saved.ok) return saved;
        return {
            ok: true,
            config: saved.config,
            isDeviceBanned: cleanDevice ? sets.bannedDevicesLower.has(cleanDevice) : false,
            isStudentBanned: cleanStudent ? sets.bannedStudents.has(Number(cleanStudent)) : false,
        };
    }

    // One-time seed of legacy config.banned_* into Redis sets if the set key does not exist yet.
    // Track exact post-mutation arrays directly because Redis automatically deletes a set key
    // when SREM removes its last member — calling getBanSets() afterward would resurrect the
    // still-unupdated legacy config.banned_* array!
    const currentConfig = await getConfig();
    let nextDevices = null;
    let nextStudents = null;

    if (cleanDevice) {
        const existsRes = await storeExec(
            () => upstashRestExec('exists', BANNED_DEVICES_SET_KEY),
            (r) => r.exists(BANNED_DEVICES_SET_KEY)
        );
        if (!existsRes.ok) return { ok: false, error: existsRes.error };
        let currentMembers = [];
        if (Number(existsRes.result) === 0) {
            const legacyDevs = Array.from(new Set(
                (Array.isArray(currentConfig.banned_devices) ? currentConfig.banned_devices : [])
                    .map(d => String(d || '').trim().toLowerCase())
                    .filter(Boolean)
            ));
            if (legacyDevs.length > 0) {
                const seedRes = await storeExec(
                    () => upstashRestExec('sadd', BANNED_DEVICES_SET_KEY, ...legacyDevs),
                    (r) => r.sAdd(BANNED_DEVICES_SET_KEY, legacyDevs)
                );
                if (!seedRes.ok) return { ok: false, error: seedRes.error };
            }
            currentMembers = legacyDevs;
        } else {
            const membersRes = await storeExec(
                () => upstashRestExec('smembers', BANNED_DEVICES_SET_KEY),
                (r) => r.sMembers(BANNED_DEVICES_SET_KEY)
            );
            if (!membersRes.ok) return { ok: false, error: membersRes.error };
            currentMembers = Array.isArray(membersRes.result) ? membersRes.result.map(d => String(d || '').trim()).filter(Boolean) : [];
        }

        if (isBan) {
            const mutRes = await storeExec(
                () => upstashRestExec('sadd', BANNED_DEVICES_SET_KEY, cleanDevice),
                (r) => r.sAdd(BANNED_DEVICES_SET_KEY, cleanDevice)
            );
            if (!mutRes.ok) return { ok: false, error: mutRes.error };
            const seen = new Set(currentMembers.map(d => d.toLowerCase()));
            nextDevices = seen.has(cleanDevice) ? currentMembers : [...currentMembers, cleanDevice];
        } else {
            // Remove both canonical lowercase and any legacy mixed-case entries so unban always succeeds.
            const toRemove = currentMembers.filter(d => d.toLowerCase() === cleanDevice);
            if (toRemove.length === 0) toRemove.push(cleanDevice);
            const mutRes = await storeExec(
                () => upstashRestExec('srem', BANNED_DEVICES_SET_KEY, ...toRemove),
                (r) => r.sRem(BANNED_DEVICES_SET_KEY, toRemove)
            );
            if (!mutRes.ok) return { ok: false, error: mutRes.error };
            nextDevices = currentMembers.filter(d => d.toLowerCase() !== cleanDevice);
        }
    }

    if (cleanStudent) {
        const existsRes = await storeExec(
            () => upstashRestExec('exists', BANNED_STUDENTS_SET_KEY),
            (r) => r.exists(BANNED_STUDENTS_SET_KEY)
        );
        if (!existsRes.ok) return { ok: false, error: existsRes.error };
        let currentMembers = [];
        if (Number(existsRes.result) === 0) {
            const legacyStus = Array.from(new Set(
                (Array.isArray(currentConfig.banned_students) ? currentConfig.banned_students : [])
                    .map(s => String(parseInt(s, 10)))
                    .filter(s => /^\d+$/.test(s) && Number(s) > 0)
            ));
            if (legacyStus.length > 0) {
                const seedRes = await storeExec(
                    () => upstashRestExec('sadd', BANNED_STUDENTS_SET_KEY, ...legacyStus),
                    (r) => r.sAdd(BANNED_STUDENTS_SET_KEY, legacyStus)
                );
                if (!seedRes.ok) return { ok: false, error: seedRes.error };
            }
            currentMembers = legacyStus;
        } else {
            const membersRes = await storeExec(
                () => upstashRestExec('smembers', BANNED_STUDENTS_SET_KEY),
                (r) => r.sMembers(BANNED_STUDENTS_SET_KEY)
            );
            if (!membersRes.ok) return { ok: false, error: membersRes.error };
            currentMembers = (Array.isArray(membersRes.result) ? membersRes.result : [])
                .map(s => String(parseInt(s, 10)))
                .filter(s => /^\d+$/.test(s) && Number(s) > 0);
        }

        const mutRes = await storeExec(
            () => upstashRestExec(isBan ? 'sadd' : 'srem', BANNED_STUDENTS_SET_KEY, cleanStudent),
            (r) => (isBan ? r.sAdd(BANNED_STUDENTS_SET_KEY, cleanStudent) : r.sRem(BANNED_STUDENTS_SET_KEY, cleanStudent))
        );
        if (!mutRes.ok) return { ok: false, error: mutRes.error };

        if (isBan) {
            nextStudents = Array.from(new Set([...currentMembers, cleanStudent])).map(Number);
        } else {
            nextStudents = Array.from(new Set(currentMembers.filter(s => s !== cleanStudent))).map(Number);
        }
    }

    // For whichever ban dimension was not modified in this call, preserve its authoritative state.
    if (nextDevices === null || nextStudents === null) {
        const currentSets = await getBanSets();
        if (nextDevices === null) nextDevices = Array.from(currentSets.bannedDevices);
        if (nextStudents === null) nextStudents = Array.from(currentSets.bannedStudents);
    }

    const updatedSets = normalizeBanSets(nextDevices, nextStudents);
    const mirrorConfig = {
        ...currentConfig,
        banned_devices: Array.from(updatedSets.bannedDevices),
        banned_students: Array.from(updatedSets.bannedStudents),
    };
    const saveResult = await saveConfig(mirrorConfig);
    if (!saveResult.ok) return saveResult;

    return {
        ok: true,
        config: saveResult.config,
        isDeviceBanned: cleanDevice ? updatedSets.bannedDevicesLower.has(cleanDevice) : false,
        isStudentBanned: cleanStudent ? updatedSets.bannedStudents.has(Number(cleanStudent)) : false,
    };
}

async function getTelemetryRecords() {
    const store = getAuthoritativeStore();
    const recordsMap = new Map();

    if (store === 'local') {
        ensureMemTelemetryLoaded();
        for (const [id, rec] of memTelemetry.entries()) {
            recordsMap.set(id, rec);
        }
    } else {
        const res = await storeExec(
            () => upstashRestExec('hvals', TELEMETRY_KEY),
            (redis) => redis.hVals(TELEMETRY_KEY)
        );
        if (!res.ok) throw new Error(res.error || 'Telemetry store unavailable');
        const values = Array.isArray(res.result) ? res.result : [];
        for (const v of values) {
            try {
                const parsed = typeof v === 'string' ? JSON.parse(v) : v;
                if (parsed && parsed.device_id) {
                    recordsMap.set(String(parsed.device_id), parsed);
                }
            } catch (_) {}
        }
    }

    const list = Array.from(recordsMap.values());
    list.sort((a, b) => new Date(b.timestamp || b.server_received_at || 0) - new Date(a.timestamp || a.server_received_at || 0));
    return list;
}

function mergeTelemetryRecord(existing, incoming, deviceId) {
    const base = existing && typeof existing === 'object' ? existing : {};
    const merged = { ...base };
    for (const [key, val] of Object.entries(incoming || {})) {
        if (val === undefined || val === null) continue;
        // Preserve previously known identity/profile strings when a partial boot ping sends blank "".
        if (
            typeof val === 'string' &&
            val.trim() === '' &&
            (key === 'student_name' || key === 'section' || key === 'semester' || key === 'device_model' || key === 'os_version') &&
            typeof base[key] === 'string' &&
            base[key].trim() !== ''
        ) {
            continue;
        }
        if (
            key === 'student_id' &&
            (!Number(val) || Number(val) <= 0) &&
            Number(base.student_id) > 0
        ) {
            continue;
        }
        merged[key] = val;
    }
    return {
        ...merged,
        device_id: deviceId,
        server_received_at: new Date().toISOString(),
    };
}

async function upsertTelemetryRecord(record) {
    if (!record || !record.device_id) {
        return { ok: false, error: 'device_id is required' };
    }
    const deviceId = String(record.device_id);
    const store = getAuthoritativeStore();
    if (store !== 'local') {
        const existingRes = await storeExec(
            () => upstashRestExec('hget', TELEMETRY_KEY, deviceId),
            (redis) => redis.hGet(TELEMETRY_KEY, deviceId)
        );
        if (!existingRes.ok) return { ok: false, error: existingRes.error };
        let existing = null;
        if (existingRes.result) {
            try {
                existing = typeof existingRes.result === 'string' ? JSON.parse(existingRes.result) : existingRes.result;
            } catch (_) {}
        } else {
            const lenRes = await storeExec(
                () => upstashRestExec('hlen', TELEMETRY_KEY),
                (redis) => redis.hLen(TELEMETRY_KEY)
            );
            if (!lenRes.ok) return { ok: false, error: lenRes.error };
            if (Number(lenRes.result) >= MAX_TELEMETRY_RECORDS) {
                return { ok: false, error: 'Telemetry store capacity reached' };
            }
        }
        const payload = mergeTelemetryRecord(existing, record, deviceId);
        const serialized = JSON.stringify(payload);
        const writeRes = await storeExec(
            () => upstashRestExec('hset', TELEMETRY_KEY, deviceId, serialized),
            (redis) => redis.hSet(TELEMETRY_KEY, deviceId, serialized)
        );
        if (!writeRes.ok) return { ok: false, error: writeRes.error };
        return { ok: true, record: payload };
    }

    ensureMemTelemetryLoaded();
    const existing = memTelemetry.get(deviceId) || null;
    if (!existing && memTelemetry.size >= MAX_TELEMETRY_RECORDS) {
        return { ok: false, error: 'Telemetry store capacity reached' };
    }
    const payload = mergeTelemetryRecord(existing, record, deviceId);
    memTelemetry.set(deviceId, payload);
    try {
        fs.writeFileSync(getLocalTelemetryPath(), JSON.stringify(Array.from(memTelemetry.values()), null, 2), 'utf8');
    } catch (_) {}
    return { ok: true, record: payload };
}

async function deleteTelemetryRecord(deviceId) {
    if (!deviceId) return { ok: false, error: 'device_id is required' };
    const cleanId = String(deviceId).trim();

    const store = getAuthoritativeStore();
    if (store !== 'local') {
        const writeRes = await storeExec(
            () => upstashRestExec('hdel', TELEMETRY_KEY, cleanId),
            (redis) => redis.hDel(TELEMETRY_KEY, cleanId)
        );
        if (!writeRes.ok) return { ok: false, error: writeRes.error };
        return { ok: true, deleted: cleanId };
    }

    ensureMemTelemetryLoaded();
    memTelemetry.delete(cleanId);
    try {
        fs.writeFileSync(getLocalTelemetryPath(), JSON.stringify(Array.from(memTelemetry.values()), null, 2), 'utf8');
    } catch (_) {}
    return { ok: true, deleted: cleanId };
}

async function purgeTestTelemetry() {
    let records;
    try {
        records = await getTelemetryRecords();
    } catch (err) {
        return { ok: false, error: err?.message || 'Failed to read telemetry records' };
    }
    const removedIds = [];

    for (const rec of records) {
        const id = String(rec?.device_id || '');
        if (!id) continue;
        if (
            rec.is_test === true ||
            /^test[-_]/i.test(id) ||
            /^dev-(unit-)?test-/i.test(id)
        ) {
            removedIds.push(id);
        }
    }

    if (removedIds.length > 0) {
        const store = getAuthoritativeStore();
        if (store !== 'local') {
            const writeRes = await storeExec(
                () => upstashRestExec('hdel', TELEMETRY_KEY, ...removedIds),
                (redis) => redis.hDel(TELEMETRY_KEY, removedIds)
            );
            if (!writeRes.ok) return { ok: false, error: writeRes.error };
        } else {
            ensureMemTelemetryLoaded();
            for (const id of removedIds) memTelemetry.delete(id);
            try {
                fs.writeFileSync(getLocalTelemetryPath(), JSON.stringify(Array.from(memTelemetry.values()), null, 2), 'utf8');
            } catch (_) {}
        }
    }

    return { ok: true, purged: removedIds };
}

async function getFeedbackRecords() {
    const store = getAuthoritativeStore();
    if (store === 'local') {
        ensureMemFeedbackLoaded();
        const copy = [...memFeedback];
        copy.sort((a, b) => new Date(b.submitted_at || 0) - new Date(a.submitted_at || 0));
        return copy;
    }

    const res = await storeExec(
        () => upstashRestExec('get', FEEDBACK_REDIS_KEY),
        (redis) => redis.get(FEEDBACK_REDIS_KEY)
    );
    if (!res.ok) throw new Error(res.error || 'Feedback store unavailable');
    if (!res.result) return [];
    const parsed = typeof res.result === 'string' ? JSON.parse(res.result) : res.result;
    const list = Array.isArray(parsed) ? parsed : [];
    list.sort((a, b) => new Date(b.submitted_at || 0) - new Date(a.submitted_at || 0));
    return list;
}

async function saveFeedback(list) {
    const nextList = Array.isArray(list) ? list : [];
    const serialized = JSON.stringify(nextList);

    const store = getAuthoritativeStore();
    if (store !== 'local') {
        const writeRes = await storeExec(
            () => upstashRestExec('set', FEEDBACK_REDIS_KEY, serialized),
            (redis) => redis.set(FEEDBACK_REDIS_KEY, serialized)
        );
        if (!writeRes.ok) return { ok: false, error: writeRes.error };
        return { ok: true, feedback: nextList };
    }

    memFeedback = nextList;
    try {
        fs.writeFileSync(getLocalFeedbackPath(), JSON.stringify(memFeedback, null, 2), 'utf8');
    } catch (_) {}
    return { ok: true, feedback: [...memFeedback] };
}

let feedbackLock = Promise.resolve();
function withFeedbackLock(fn) {
    const next = feedbackLock.then(fn, fn);
    feedbackLock = next.catch(() => {});
    return next;
}

module.exports = {
    getConfig,
    saveConfig,
    getBanSets,
    updateBanSets,
    getTelemetryRecords,
    upsertTelemetryRecord,
    saveTelemetry: upsertTelemetryRecord,
    deleteTelemetryRecord,
    deleteTelemetry: deleteTelemetryRecord,
    purgeTestTelemetry,
    getFeedbackRecords,
    saveFeedback,
    withFeedbackLock,
};
