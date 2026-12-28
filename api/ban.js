/**
 * Lloyd ERP — Targeted Device & Student Revocation API (Vercel Serverless / Cloud)
 * Uses atomic Redis Set mutations via api/lib/db.js (safe on Upstash REST & TCP Redis).
 */

const db = require('./lib/db');
const { verifyAdminAuth } = require('./lib/auth');
const { getClientIp, checkRateLimit } = require('./lib/rate-limit');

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

        const deviceId = typeof body.device_id === 'string' ? body.device_id.trim().slice(0, 128) : '';
        let studentId = null;
        if (body.student_id !== undefined && body.student_id !== null && String(body.student_id).trim() !== '') {
            const rawStu = String(body.student_id).trim();
            if (!/^\d+$/.test(rawStu) || Number(rawStu) <= 0) {
                res.status(400).json({ error: 'student_id must be a positive integer' });
                return;
            }
            studentId = Number(rawStu);
        }

        if (!deviceId && !studentId) {
            res.status(400).json({ error: 'device_id or student_id is required' });
            return;
        }

        const action = (body.action || '').toLowerCase();
        if (action !== 'ban' && action !== 'unban') {
            res.status(400).json({
                error: "action must be explicitly 'ban' or 'unban'. 'toggle' is not permitted."
            });
            return;
        }

        const saveResult = await db.updateBanSets({ deviceId: deviceId || null, studentId, action });
        if (!saveResult || !saveResult.ok) {
            res.status(503).json({ error: saveResult?.error || 'Failed to persist ban configuration' });
            return;
        }
        const saved = saveResult.config;

        res.status(200).json({
            success: true,
            device_id: deviceId || null,
            student_id: studentId || null,
            is_device_banned: saveResult.isDeviceBanned,
            is_student_banned: saveResult.isStudentBanned,
            banned_devices: saved.banned_devices || [],
            banned_students: saved.banned_students || []
        });
    } catch (err) {
        console.error('[API/BAN] Handler error:', err);
        res.status(500).json({ error: 'Internal server error' });
    }
};
