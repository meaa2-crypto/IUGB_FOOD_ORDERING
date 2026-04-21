const router = require('express').Router();

const auth = require('../middlewares/auth');
const { requireRole } = require('../middlewares/roles');
const pushController = require('../controllers/push.controller');

router.post('/push/register-token', auth, ...pushController.registerDeviceToken);
router.post('/push/unregister-token', auth, ...pushController.unregisterDeviceToken);
router.post(
  '/push/test',
  auth,
  requireRole(['admin', 'staff']),
  ...pushController.sendTestNotification
);

module.exports = router;
