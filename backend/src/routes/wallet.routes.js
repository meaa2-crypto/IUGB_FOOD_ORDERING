const router = require('express').Router();

const auth = require('../middlewares/auth');
const { requireRole } = require('../middlewares/roles');
const walletController = require('../controllers/wallet.controller');

router.get('/wallet/me', auth, requireRole(['student', 'admin', 'staff', 'delivery']), walletController.getMyWallet);
router.get(
  '/wallet/me/transactions',
  auth,
  requireRole(['student', 'admin', 'staff', 'delivery']),
  ...walletController.listMyTransactions
);

router.post(
  '/wallet/me/topup',
  auth,
  requireRole(['student']),
  ...walletController.topUpMeSimulated
);

router.post('/wallet/topup', auth, requireRole(['admin', 'staff']), ...walletController.topUpUser);

router.get(
  '/wallet/history/admin',
  auth,
  requireRole(['admin', 'staff']),
  walletController.listAllRecharges
);

module.exports = router;
