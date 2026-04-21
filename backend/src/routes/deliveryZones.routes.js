const router = require('express').Router();

const auth = require('../middlewares/auth');
const { requireRole } = require('../middlewares/roles');
const menuController = require('../controllers/menu.controller');

router.get('/delivery-zones', menuController.listDeliveryZones);

router.post(
  '/delivery-zones',
  auth,
  requireRole(['admin', 'staff']),
  ...menuController.createDeliveryZone
);

router.patch(
  '/delivery-zones/:id',
  auth,
  requireRole(['admin', 'staff']),
  ...menuController.updateDeliveryZone
);

router.delete(
  '/delivery-zones/:id',
  auth,
  requireRole(['admin', 'staff']),
  menuController.deleteDeliveryZone
);

module.exports = router;
