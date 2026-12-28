/**
 * Lloyd ERP — Shared Edge-Safe Rate Limiter
 * Uses Upstash REST -> TCP Redis -> bounded in-memory Map fallback for local dev/tests.
 */

'use strict';

const memBuckets = new Map();
const MAX_MEM_BUCKETS = 10_000;

function getUpstashConf() {
    const url = process.env.KV_REST_API_URL || process.env.UPSTASH_REDIS_REST_URL;
    const token = process.env.KV_REST_API_TOKEN || process.env.UPSTASH_REDIS_REST_TOKEN;
    if (url && token) return { url: url.replace(/\/+$/, ''), token };
    return null;
}

function getClientIp(req) {
    const headers = (req && req.headers) || {};
    // On Vercel, edge-managed x-vercel-forwarded-for / x-real-ip cannot be forged by prepending XFF.
    const vercelIp = String(headers['x-vercel-forwarded-for'] || headers['x-real-ip'] || '')
        .split(',')[0]
        .trim();
    if (vercelIp) return vercelIp.slice(0, 64);

    const xff = String(headers['x-forwarded-for'] || '').trim();
    if (xff) {
        const parts = xff.split(',').map(p => p.trim()).filter(Boolean);
        if (parts.length > 0) {
            return parts[parts.length - 1].slice(0, 64);
        }
    }
    return String(req?.socket?.remoteAddress || req?.connection?.remoteAddress || 'anon').slice(0, 64);
}

function checkMemLimit(bucketKey, maxHits, windowMs) {
    const now = Date.now();
    if (memBuckets.size > MAX_MEM_BUCKETS) {
        for (const [k, v] of memBuckets) {
            if (v.resetAt <= now) memBuckets.delete(k);
        }
        if (memBuckets.size > MAX_MEM_BUCKETS) {
            const firstKey = memBuckets.keys().next().value;
            if (firstKey !== undefined) memBuckets.delete(firstKey);
        }
    }
    const existing = memBuckets.get(bucketKey);
    if (!existing || existing.resetAt <= now) {
        memBuckets.set(bucketKey, { count: 1, resetAt: now + windowMs });
        return { allowed: true, count: 1, retryAfterSec: Math.ceil(windowMs / 1000) };
    }
    existing.count += 1;
    const retryAfterSec = Math.max(1, Math.ceil((existing.resetAt - now) / 1000));
    return { allowed: existing.count <= maxHits, count: existing.count, retryAfterSec };
}

async function checkRateLimit(bucketKey, { maxHits, windowMs, failClosed = false }) {
    const windowSec = Math.max(1, Math.ceil(windowMs / 1000));
    const safeKey = `lloyd_rl:${String(bucketKey).slice(0, 160)}`;
    const conf = getUpstashConf();

    if (conf) {
        try {
            const incrResp = await fetch(conf.url, {
                method: 'POST',
                headers: {
                    Authorization: `Bearer ${conf.token}`,
                    'Content-Type': 'application/json',
                },
                body: JSON.stringify(['INCR', safeKey]),
                signal: AbortSignal.timeout(1000),
            });
            if (!incrResp.ok) {
                if (failClosed) return { allowed: false, unavailable: true, retryAfterSec: windowSec };
                return checkMemLimit(safeKey, maxHits, windowMs);
            }
            const incrData = await incrResp.json();
            const count = Number(incrData?.result || 0);
            if (count === 1) {
                await fetch(conf.url, {
                    method: 'POST',
                    headers: {
                        Authorization: `Bearer ${conf.token}`,
                        'Content-Type': 'application/json',
                    },
                    body: JSON.stringify(['EXPIRE', safeKey, String(windowSec)]),
                    signal: AbortSignal.timeout(1000),
                }).catch(() => {});
            }
            return { allowed: count <= maxHits, count, retryAfterSec: windowSec };
        } catch (_) {
            if (failClosed) return { allowed: false, unavailable: true, retryAfterSec: windowSec };
            return checkMemLimit(safeKey, maxHits, windowMs);
        }
    }

    return checkMemLimit(safeKey, maxHits, windowMs);
}

function resetMemoryBuckets() {
    memBuckets.clear();
}

module.exports = {
    getClientIp,
    checkRateLimit,
    resetMemoryBuckets,
};
