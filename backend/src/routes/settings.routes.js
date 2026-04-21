const router = require('express').Router();

const auth = require('../middlewares/auth');
const { requireRole } = require('../middlewares/roles');
const settingsController = require('../controllers/settings.controller');

router.get(
  '/settings/low-stock-threshold',
  auth,
  requireRole(['admin', 'staff']),
  settingsController.getLowStockThreshold
);

router.put(
  '/settings/low-stock-threshold',
  auth,
  requireRole(['admin', 'staff']),
  settingsController.updateLowStockThreshold
);

module.exports = router;
