/**
 * Lloyd ERP — Admin Authorization Helper
 * Uses crypto.timingSafeEqual for all comparisons (prevents timing attacks).
 * Stateless HMAC-SHA256 session token generation and verification.
 * Supports raw password fallback as well as cryptographic session tokens.
 */

const crypto = require('crypto');

const SESSION_TTL_MS = 8 * 60 * 60 * 1000; // 8 hours

function getSecret() {
    const configured = (process.env.ADMIN_PASSWORD || '').trim();
    if (configured) return configured;
    // Fail closed unless local dev explicitly opts in (never active on Vercel or production).
    const isProduction = Boolean(process.env.VERCEL) || process.env.NODE_ENV === 'production';
    if (!isProduction && process.env.ALLOW_DEV_DEFAULT_PASSWORD === '1') {
        return 'lloyderp';
    }
    return '';
}

/**
 * Constant-time string equality. Masks both value and length.
 * @param {string} a
 * @param {string} b
 * @returns {boolean}
 */
function safeEqual(a, b) {
    try {
        const ba = Buffer.from(String(a), 'utf8');
        const bb = Buffer.from(String(b), 'utf8');
        const lenMatch = ba.length === bb.length;
        const dummy = Buffer.alloc(ba.length);
        const eq = crypto.timingSafeEqual(ba, lenMatch ? bb : dummy);
        return lenMatch && eq;
    } catch (_) {
        return false;
    }
}

/**
 * Issues a stateless HMAC-signed session token with random nonce.
 * Token format: timestamp.nonce.hmac(timestamp.nonce, secret)
 * @returns {string}
 */
function issueToken() {
    const secret = getSecret();
    if (!secret) {
        throw new Error('ADMIN_PASSWORD is not configured');
    }
    const ts = Date.now().toString();
    const nonce = crypto.randomBytes(12).toString('hex');
    const payload = `${ts}.${nonce}`;
    const sig = crypto.createHmac('sha256', secret).update(payload).digest('hex');
    return `${payload}.${sig}`;
}

/**
 * Verifies if a given string is a valid, unexpired HMAC-signed session token.
 * @param {string} token
 * @returns {boolean}
 */
function isValidSession(token) {
    if (!token || typeof token !== 'string') return false;
    const secret = getSecret();
    if (!secret) return false;
    const parts = token.trim().split('.');
    if (parts.length !== 3) return false;
    const [ts, nonce, sig] = parts;
    if (!/^\d+$/.test(ts) || !/^[0-9a-f]{24}$/.test(nonce) || !/^[0-9a-f]{64}$/.test(sig)) {
        return false;
    }
    const time = Number(ts);
    if (!Number.isSafeInteger(time) || Date.now() - time > SESSION_TTL_MS || time > Date.now() + 60000) {
        return false;
    }
    const expectedSig = crypto.createHmac('sha256', secret).update(`${ts}.${nonce}`).digest('hex');
    return safeEqual(sig, expectedSig);
}

/**
 * Verify admin credentials.
 * Accepts either a valid HMAC session token or raw admin password (body password
 * is restricted to callers that opt in via allowBodyPassword, i.e. POST /auth).
 *
 * @param {object} req - HTTP request
 * @param {object|null} body - parsed request body
 * @param {object} [options]
 * @param {boolean} [options.allowBodyPassword=false]
 * @returns {boolean}
 */
function verifyAdminAuth(req, body = null, { allowBodyPassword = false } = {}) {
    const expected = getSecret();
    if (!expected) return false;

    const headers = (req && req.headers) || {};

    // 1. Authorization Bearer header
    const authHeader = headers['authorization'];
    if (authHeader) {
        const token = String(authHeader).replace(/^Bearer\s+/i, '').trim();
        if (safeEqual(token, expected) || isValidSession(token)) return true;
    }

    // 2. Custom admin-key header
    const adminKey = headers['x-admin-key'] || headers['x-admin-password'];
    if (adminKey) {
        const key = String(adminKey).trim();
        if (safeEqual(key, expected) || isValidSession(key)) return true;
    }

    // 3. Body field (allowed ONLY on login endpoint /api/auth)
    if (allowBodyPassword) {
        const bodyKey = (body && (body.admin_key || body.admin_password || body.password))
            || (req.body && (req.body.admin_key || req.body.admin_password || req.body.password));
        if (bodyKey) {
            const key = String(bodyKey).trim();
            if (safeEqual(key, expected) || isValidSession(key)) return true;
        }
    }

    return false;
}

module.exports = {
    verifyAdminAuth,
    issueToken,
    isValidSession,
    safeEqual
};
