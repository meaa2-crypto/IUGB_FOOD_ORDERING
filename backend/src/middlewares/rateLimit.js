const { getEnv } = require('../config/env');
const { tooManyRequests } = require('../utils/errors');

function toInt(v, fallback) {
  const n = Number(v);
  if (!Number.isFinite(n)) return fallback;
  return Math.trunc(n);
}

function createRateLimiter({ windowMs, max, keyFn, message }) {
  const hits = new Map();

  function cleanup(now) {
    for (const [k, entry] of hits.entries()) {
      if (!entry || entry.resetAt <= now) hits.delete(k);
    }
  }

  return function rateLimit(req, res, next) {
    const now = Date.now();
    cleanup(now);

    const key = keyFn(req);
    if (!key) return next();

    const entry = hits.get(key);
    if (!entry || entry.resetAt <= now) {
      hits.set(key, { count: 1, resetAt: now + windowMs });
      return next();
    }

    entry.count += 1;
    hits.set(key, entry);

    if (entry.count > max) {
      return next(tooManyRequests(message));
    }

    return next();
  };
}

function authRateLimiter() {
  const windowMs = toInt(getEnv('AUTH_RATE_LIMIT_WINDOW_MS', { required: false, defaultValue: '60000' }), 60000);
  const max = toInt(getEnv('AUTH_RATE_LIMIT_MAX', { required: false, defaultValue: '10' }), 10);

  return createRateLimiter({
    windowMs,
    max,
    message: 'Too many attempts. Please try again later.',
    keyFn: (req) => {
      const ip = req.ip || req.connection?.remoteAddress;
      const email = (req.body?.email || '').toString().trim().toLowerCase();
      if (email) return `auth:${ip}:${email}`;
      return `auth:${ip}`;
    },
  });
}

module.exports = {
  createRateLimiter,
  authRateLimiter,
};
