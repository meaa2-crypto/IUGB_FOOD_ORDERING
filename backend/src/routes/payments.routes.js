const router = require('express').Router();

const auth = require('../middlewares/auth');
const paymentsController = require('../controllers/payments.controller');

router.post('/orders/:id/payments', auth, ...paymentsController.createPayment);
router.get('/orders/:id/payments', auth, ...paymentsController.getPayment);
router.post(
  '/orders/:id/payments/confirm-simulated',
  auth,
  paymentsController.confirmMobileMoneySimulated
);

module.exports = router;
