const { verifyToken } = require('../config/jwt');
const { unauthorized } = require('../utils/errors');

function auth(req, res, next) {
  const header = req.headers.authorization;
  if (!header || !header.startsWith('Bearer ')) return next(unauthorized());

  const token = header.slice('Bearer '.length).trim();
  try {
    const payload = verifyToken(token);
    req.user = payload;
    return next();
  } catch (e) {
    return next(unauthorized());
  }
}

module.exports = auth;
