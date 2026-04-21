const router = require('express').Router();

const auth = require('../middlewares/auth');
const { requireRole } = require('../middlewares/roles');
const qrpayController = require('../controllers/qrpay.controller');

// Étudiant : génère son token QR (avec le montant)
router.post(
  '/qrpay/token',
  auth,
  requireRole(['student']),
  ...qrpayController.generateQrToken
);

// Caissier : info d'un token (nom étudiant, montant, solde)
router.get(
  '/qrpay/info/:token',
  auth,
  requireRole(['staff', 'admin']),
  ...qrpayController.getQrTokenInfo
);

// Caissier : scanner + débiter
router.post(
  '/qrpay/charge',
  auth,
  requireRole(['staff', 'admin']),
  ...qrpayController.scanAndCharge
);

module.exports = router;
