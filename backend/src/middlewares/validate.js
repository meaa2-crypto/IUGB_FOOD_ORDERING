const { ZodError } = require('zod');
const { badRequest } = require('../utils/errors');

function validate({ body, query, params } = {}) {
  return (req, res, next) => {
    try {
      if (body) req.body = body.parse(req.body);
      if (query) req.query = query.parse(req.query);
      if (params) req.params = params.parse(req.params);
      return next();
    } catch (e) {
      if (e instanceof ZodError) {
        const msg = e.issues?.[0]?.message || 'Validation error';
        return next(badRequest(msg));
      }
      return next(e);
    }
  };
}

module.exports = validate;
