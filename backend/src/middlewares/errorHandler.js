const { HttpError } = require('../utils/errors');

function errorHandler(err, req, res, next) {
  if (res.headersSent) return next(err);

  const status = err instanceof HttpError ? err.status : 500;
  const message = err instanceof HttpError ? err.message : 'Internal Server Error';

  if (!(err instanceof HttpError)) {
    console.error(err);
  }

  const isProd = String(process.env.NODE_ENV || '').toLowerCase() === 'production';

  return res.status(status).json({
    error: {
      message,
      ...(status === 500 && !isProd
        ? {
            code: err.code,
            details: err.sqlMessage || err.message,
          }
        : {}),
    },
  });
}

module.exports = errorHandler;
