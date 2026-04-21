const { Server } = require('socket.io');
const { verifyToken } = require('./jwt');
const { getEnv } = require('./env');

function initSocket(httpServer, app) {
  const corsOriginsRaw = getEnv('CORS_ORIGINS', { required: false, defaultValue: '*' });
  const corsOrigins = corsOriginsRaw
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);

  const io = new Server(httpServer, {
    cors: {
      origin: corsOrigins.includes('*') ? '*' : corsOrigins,
      methods: ['GET', 'POST', 'PATCH', 'PUT', 'DELETE'],
    },
  });

  io.use((socket, next) => {
    try {
      const token = socket.handshake.auth?.token;
      if (!token) return next(new Error('Unauthorized'));
      const payload = verifyToken(token);
      socket.user = payload;
      return next();
    } catch (e) {
      return next(new Error('Unauthorized'));
    }
  });

  io.on('connection', (socket) => {
    const userId = socket.user?.id;
    const role = socket.user?.role;

    if (userId) socket.join(`user:${userId}`);
    if (role) socket.join(`role:${role}`);

    socket.on('join.order', (orderId) => {
      if (!orderId) return;
      socket.join(`order:${orderId}`);
    });

    socket.on('leave.order', (orderId) => {
      if (!orderId) return;
      socket.leave(`order:${orderId}`);
    });
  });

  app.set('io', io);
  return io;
}

module.exports = {
  initSocket,
};
