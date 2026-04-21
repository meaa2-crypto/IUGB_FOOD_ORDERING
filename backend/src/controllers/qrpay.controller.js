const { z } = require('zod');
const crypto = require('crypto');
const asyncHandler = require('../utils/asyncHandler');
const validate = require('../middlewares/validate');
const { badRequest, forbidden } = require('../utils/errors');
const { Wallet, WalletTransactions, Users, sequelize } = require('../models');
const { getEnv } = require('../config/env');

// QR token validity duration: 3 minutes
const QR_TOKEN_TTL_MS = 3 * 60 * 1000;

function amountsMatch(orderTotal, requested) {
  return Math.round(Number(orderTotal) * 100) === Math.round(Number(requested) * 100);
}

/**
 * Generates the HMAC-SHA256 signature for the payload.
 * payload = "uid|amount|exp"
 */
function signPayload(uid, amount, exp, orderId) {
  const secret = getEnv('QR_PAY_SECRET', { required: false, defaultValue: 'qr-pay-default-secret-changeme' });
  const message = `${uid}|${amount}|${exp}|${orderId || ''}`;
  return crypto.createHmac('sha256', secret).update(message).digest('hex');
}

/**
 * Encodes uid + amount + exp + orderId into a Base64URL string for the QR Code.
 */
function encodeToken(uid, amount, exp, orderId) {
  const sig = signPayload(uid, amount, exp, orderId);
  const payload = JSON.stringify({ uid, amount, exp, orderId, sig });
  return Buffer.from(payload).toString('base64url');
}

/**
 * Decodes + validates a QR token. Throws HttpError if invalid/expired.
 */
function decodeAndVerifyToken(raw) {
  let parsed;
  try {
    const json = Buffer.from(raw, 'base64url').toString('utf8');
    parsed = JSON.parse(json);
  } catch {
    throw badRequest('Invalid QR token');
  }

  const { uid, amount, exp, orderId, sig } = parsed;
  if (!uid || !amount || !exp || !sig) throw badRequest('Invalid QR token');

  // Vérifier la signature
  const expected = signPayload(uid, amount, exp, orderId);
  if (!crypto.timingSafeEqual(Buffer.from(sig, 'hex'), Buffer.from(expected, 'hex'))) {
    throw badRequest('Invalid QR token (incorrect signature)');
  }

  // Vérifier l'expiration
  if (Date.now() > exp) {
    throw badRequest('QR token expired');
  }

  return { uid, amount: Number(amount), exp, orderId };
}

// ─── POST /api/qrpay/token ────────────────────────────────────────────────────
// Called by the student: generates a signed QR token with the amount
const generateQrToken = [
  validate({
    body: z.object({
      amount: z.number().positive().max(500000),
      orderId: z.string().optional()
    }),
  }),
  asyncHandler(async (req, res) => {
    if (req.user.role !== 'student') throw forbidden('Reserved for students');

    const uid = req.user.id;
    const amount = req.body.amount;
    const orderId = req.body.orderId;
    const exp = Date.now() + QR_TOKEN_TTL_MS;

    const token = encodeToken(uid, amount, exp, orderId);

    return res.json({ token, exp, amount, orderId });
  }),
];

// ─── GET /api/qrpay/info/:token ───────────────────────────────────────────────
// Called by the cashier after scan: shows name + amount + balance
const getQrTokenInfo = [
  validate({
    params: z.object({ token: z.string().min(1) }),
  }),
  asyncHandler(async (req, res) => {
    if (!['staff', 'admin'].includes(req.user.role)) throw forbidden();

    const { uid, amount, orderId } = decodeAndVerifyToken(req.params.token);

    const user = await Users.findByPk(uid, { attributes: ['userID', 'name', 'email'] });
    if (!user) throw badRequest('Student not found');

    if (orderId) {
      const { Orders } = require('../models');
      const order = await Orders.findByPk(orderId);
      if (!order) throw badRequest('Order not found');
      if (order.status !== 'pending') throw badRequest(`Order already processed (${order.status})`);
      if (!amountsMatch(order.totalPrice, amount)) throw badRequest('Order amount differs from request');
    }

    const wallet = await Wallet.findOne({ where: { userID: uid } });
    const balance = wallet ? Number(wallet.balance) : 0;

    return res.json({
      name: user.name,
      email: user.email,
      amount,
      balance,
      sufficient: balance >= amount,
      orderId,
    });
  }),
];

// ─── POST /api/qrpay/charge ───────────────────────────────────────────────────
// Called by the cashier after confirmation: validates token and debits wallet
const scanAndCharge = [
  validate({
    body: z.object({
      token: z.string().min(1),
    }),
  }),
  asyncHandler(async (req, res) => {
    if (!['staff', 'admin'].includes(req.user.role)) throw forbidden();

    const { uid, amount, orderId } = decodeAndVerifyToken(req.body.token);

    const result = await sequelize.transaction(async (t) => {
      const { Orders, Payments } = require('../models');
      const { generateID } = require('../utils/crypto');

      let order = null;
      if (orderId) {
        order = await Orders.findByPk(orderId, { transaction: t, lock: t.LOCK.UPDATE });
        if (!order) throw badRequest('Order not found');
        if (order.status !== 'pending' && order.status !== 'in_progress') {
           throw badRequest(`Order already processed (${order.status})`);
        }
        if (!amountsMatch(order.totalPrice, amount)) throw badRequest('Unexpected order amount');
      }

      // 1. Check if already paid
      let alreadyPaid = false;
      if (orderId) {
        const existingPayment = await Payments.findOne({ 
          where: { orderID: orderId, status: 'paid' },
          transaction: t 
        });
        if (existingPayment) alreadyPaid = true;
      }

      let txId = null;
      let newBalance = null;

      if (!alreadyPaid) {
        // Récupérer le wallet avec verrou pour éviter les doubles débits
        const wallet = await Wallet.findOne({
          where: { userID: uid },
          transaction: t,
          lock: t.LOCK.UPDATE,
        });

        if (!wallet || Number(wallet.balance) < amount) {
          throw badRequest('Insufficient balance');
        }

        // Débiter le wallet
        wallet.balance = Number(wallet.balance) - amount;
        await wallet.save({ transaction: t });

        // Enregistrer la transaction
        const tx = await WalletTransactions.create(
          {
            userID: uid,
            type: 'debit',
            amount,
            orderID: orderId || null,
          },
          { transaction: t }
        );
        txId = tx.id;
        newBalance = Number(wallet.balance);

        // Enregistrer le paiement si lié à une commande
        if (orderId) {
          await Payments.create({
            paymentID: generateID('PAY', 10),
            orderID: orderId,
            paymentMethodID: 'PM-WALLET',
            amount,
            status: 'paid'
          }, { transaction: t });
        }
      } else {
        // Already paid, just fetching current balance for display (optional)
        const wallet = await Wallet.findOne({ where: { userID: uid }, transaction: t });
        newBalance = wallet ? Number(wallet.balance) : 0;
      }

      // 2. Mettre à jour le statut de la commande
      if (orderId && order) {
        // Si c'est en boutique ou si demandé par le client : "picked_up"
        // On peut baser cela sur le deliveryTypeID
        if (order.deliveryTypeID === 'DT-ONSITE' || order.deliveryTypeID === 'DT-PICKUP') {
          order.status = 'picked_up';
        } else {
          order.status = 'in_progress';
        }
        await order.save({ transaction: t });
      }

      return { newBalance, txId, alreadyPaid };
    });

    return res.json({
      ok: true,
      amount,
      newBalance: result.newBalance,
      transactionId: result.txId,
      alreadyPaid: result.alreadyPaid,
      message: result.alreadyPaid ? 'Order already paid - Pickup validation' : 'Payment successful and validated'
    });
  }),
];

module.exports = {
  generateQrToken,
  getQrTokenInfo,
  scanAndCharge,
};
