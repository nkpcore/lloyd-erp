/**
 * Lloyd ERP — Admin Portal Authentication Endpoint
 * POST /api/auth — validates admin password, returns opaque session token.
 * Token is a stateless HMAC-signed token, NOT the password itself.
 */

const { verifyAdminAuth, issueToken, isValidSession } = require('./lib/auth');
const { getClientIp, checkRateLimit } = require('./lib/rate-limit');

const AUTH_MAX_ATTEMPTS = 12;
const AUTH_WINDOW_MS = 15 * 60 * 1000;

function setCors(res) {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization, x-admin-key, x-admin-password, Accept');
    res.setHeader('Cache-Control', 'no-store');
}

module.exports = async function handler(req, res) {
    setCors(res);

    if (req.method === 'OPTIONS') {
        res.status(204).end();
        return;
    }

    if (req.method !== 'POST') {
        res.status(405).json({ error: 'Method not allowed' });
        return;
    }

    try {
        const ip = getClientIp(req);
        const rl = await checkRateLimit(`auth:${ip}`, {
            maxHits: AUTH_MAX_ATTEMPTS,
            windowMs: AUTH_WINDOW_MS,
            failClosed: true,
        });
        if (rl.unavailable) {
            res.status(503).json({ error: 'Authentication service temporarily unavailable' });
            return;
        }
        if (!rl.allowed) {
            res.setHeader('Retry-After', String(rl.retryAfterSec));
            res.status(429).json({ error: 'Too many authentication attempts. Please try again later.' });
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

        if (verifyAdminAuth(req, body, { allowBodyPassword: true })) {
            const token = issueToken();
            res.status(200).json({
                success: true,
                authenticated: true,
                token,           // stateless HMAC-signed token
                message: 'Admin access authorized'
            });
            return;
        }

        res.status(401).json({
            success: false,
            authenticated: false,
            error: 'Incorrect admin password'
        });
    } catch (err) {
        res.status(500).json({ error: 'Internal server error' });
    }
};

module.exports.isValidSession = isValidSession;
