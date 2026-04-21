const router = require('express').Router();

const auth = require('../middlewares/auth');
const { requireRole } = require('../middlewares/roles');
const adminStatsController = require('../controllers/adminStats.controller');

router.get(
  '/admin/stats',
  auth,
  requireRole(['admin', 'staff']),
  adminStatsController.getAdminStats
);

module.exports = router;
