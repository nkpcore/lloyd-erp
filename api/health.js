module.exports = function handler(req, res) {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'GET, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
    res.setHeader('Cache-Control', 'no-store');

    if (req.method === 'OPTIONS') {
        res.status(204).end();
        return;
    }

    const upstash = Boolean(
        (process.env.KV_REST_API_URL || process.env.UPSTASH_REDIS_REST_URL) &&
        (process.env.KV_REST_API_TOKEN || process.env.UPSTASH_REDIS_REST_TOKEN)
    );
    const redis = Boolean(
        (process.env.REDIS_URL || process.env.KV_URL) &&
        (process.env.REDIS_URL || process.env.KV_URL) !== '[SENSITIVE]'
    );

    res.status(200).json({
        status: 'online',
        ok: true,
        store: upstash ? 'upstash' : (redis ? 'redis' : 'local'),
        github_token: Boolean(process.env.GITHUB_TOKEN || process.env.GH_TOKEN),
        admin_auth: Boolean((process.env.ADMIN_PASSWORD || '').trim()),
        uptime: process.uptime(),
        timestamp: new Date().toISOString()
    });
};

