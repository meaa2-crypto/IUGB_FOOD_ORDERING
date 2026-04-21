const express = require('express');
const cors = require('cors');
const helmet = require('helmet');

const { getEnv } = require('./config/env');

const errorHandler = require('./middlewares/errorHandler');

const authRoutes = require('./routes/auth.routes');
const usersRoutes = require('./routes/users.routes');
const menuRoutes = require('./routes/menu.routes');
const deliveryZonesRoutes = require('./routes/deliveryZones.routes');
const timeSlotsRoutes = require('./routes/timeSlots.routes');
const ordersRoutes = require('./routes/orders.routes');
const paymentsRoutes = require('./routes/payments.routes');
const deliveriesRoutes = require('./routes/deliveries.routes');
const reviewsRoutes = require('./routes/reviews.routes');
const settingsRoutes = require('./routes/settings.routes');
const walletRoutes = require('./routes/wallet.routes');
const adminStatsRoutes = require('./routes/adminStats.routes');
const adminExportRoutes = require('./routes/adminExport.routes');
const pushRoutes = require('./routes/push.routes');
const qrPayRoutes = require('./routes/qrpay.routes');
const uploadRoutes = require('./routes/upload.routes');
const path = require('path');

function createApp() {
  const app = express();

  // Loose helmet for local development/images
  app.use(helmet({
    crossOriginResourcePolicy: { policy: "cross-origin" },
    contentSecurityPolicy: false, 
  }));

  // Simplified CORS for robustness
  app.use(cors({
    origin: '*',
    methods: ['GET', 'POST', 'PATCH', 'PUT', 'DELETE'],
    allowedHeaders: ['Content-Type', 'Authorization'],
  }));

  app.use((req, res, next) => {
    const start = Date.now();
    res.on('finish', () => {
      const ms = Date.now() - start;
      const isProd = String(process.env.NODE_ENV || '').toLowerCase() === 'production';
      if (!isProd || res.statusCode >= 400) {
        console.log(`${req.method} ${req.originalUrl} -> ${res.statusCode} (${ms}ms)`);
      }
    });
    next();
  });
  app.use(express.json({ limit: '1mb' }));
  
  // Same folder as multer in upload.routes.js (backend/uploads), not project-root/uploads
  app.use('/uploads', express.static(path.join(__dirname, '../uploads'), {
    setHeaders: (res) => {
      res.set('Access-Control-Allow-Origin', '*');
      res.set('Access-Control-Allow-Methods', 'GET, OPTIONS');
      res.set('Access-Control-Allow-Headers', 'Content-Type');
    }
  }));

  app.get('/health', (req, res) => res.json({ ok: true }));

  app.use('/api/auth', authRoutes);
  app.use('/api/users', usersRoutes);
  app.use('/api', menuRoutes);
  app.use('/api', deliveryZonesRoutes);
  app.use('/api', timeSlotsRoutes);
  app.use('/api', ordersRoutes);
  app.use('/api', paymentsRoutes);
  app.use('/api', deliveriesRoutes);
  app.use('/api', reviewsRoutes);
  app.use('/api', settingsRoutes);
  app.use('/api', walletRoutes);
  app.use('/api', adminStatsRoutes);
  app.use('/api', adminExportRoutes);
  app.use('/api', pushRoutes);
  app.use('/api', qrPayRoutes);
  app.use('/api', uploadRoutes);

  app.use(errorHandler);
  return app;
}

module.exports = createApp;
