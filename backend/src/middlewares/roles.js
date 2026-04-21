const { forbidden, unauthorized } = require('../utils/errors');

function requireRole(roles) {
  const allowed = Array.isArray(roles) ? roles : [roles];
  return (req, res, next) => {
    if (!req.user) return next(unauthorized());
    if (!allowed.includes(req.user.role)) return next(forbidden());
    return next();
  };
}

module.exports = {
  requireRole,
};
