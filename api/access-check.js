/**
 * Lloyd ERP — Non-Enumerating Device/Student Access Status Check API
 * Clients POST { device_id, student_id } to check ONLY their own ban status.
 * Never returns the full banned_devices or banned_students lists.
 */

'use strict';

const db = require('./lib/db');

function setCors(res) {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Accept');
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
            try {
                body = JSON.parse(body);
            } catch (_) {
                res.status(400).json({ error: 'Invalid JSON body' });
                return;
            }
        }
        body = body || {};

        const rawDeviceId = typeof body.device_id === 'string' ? body.device_id.trim() : '';
        const deviceId = rawDeviceId.slice(0, 128);
        const rawStudent = body.student_id;
        const parsedStudent =
            rawStudent !== undefined && rawStudent !== null && String(rawStudent).trim() !== ''
                ? Number(rawStudent)
                : 0;
        const studentId = Number.isInteger(parsedStudent) && parsedStudent > 0 ? parsedStudent : 0;

        if (!deviceId && studentId <= 0) {
            res.status(400).json({ error: 'device_id or valid positive student_id is required' });
            return;
        }

        const sets = await db.getBanSets();
        const lowerDevice = deviceId.toLowerCase();
        const deviceBanned = Boolean(
            deviceId &&
                (sets.bannedDevices.has(deviceId) ||
                    sets.bannedDevicesLower.has(lowerDevice))
        );
        const studentBanned = Boolean(studentId > 0 && sets.bannedStudents.has(studentId));
        const isBanned = deviceBanned || studentBanned;

        res.status(200).json({
            is_banned: isBanned,
            device_banned: deviceBanned,
            student_banned: studentBanned,
            reason: deviceBanned
                ? 'This device has been restricted.'
                : studentBanned
                    ? 'This student account has been restricted.'
                    : null,
        });
    } catch (err) {
        res.status(503).json({ error: 'Access check service temporarily unavailable' });
    }
};
