const { z } = require('zod');
const asyncHandler = require('../utils/asyncHandler');
const validate = require('../middlewares/validate');
const { badRequest, conflict, forbidden, notFound } = require('../utils/errors');
const { 
  Orders, 
  Payments, 
  PaymentMethods, 
  Wallet, 
  WalletTransactions, 
  MenuItems,
  OrderItems,
  sequelize 
} = require('../models');
const { generateID } = require('../utils/crypto');

const createPayment = [
  validate({
    params: z.object({ id: z.string().min(1).max(20) }),
    body: z.object({
      paymentMethodID: z.string().min(1).max(20).optional(),
      method: z.string().min(1).max(40).optional(),
      status: z.enum(['paid', 'pending', 'unpaid']).default('paid'),
    }),
  }),
  asyncHandler(async (req, res) => {
    const orderID = req.params.id;
    const rawMethodId = req.body.paymentMethodID;
    const rawMethod = req.body.method?.toString().toLowerCase();
    const status = req.body.status === 'unpaid' ? 'pending' : req.body.status;

    const result = await sequelize.transaction(async (t) => {
      // 1. Check order
      const order = await Orders.findByPk(orderID, { 
        transaction: t,
        lock: t.LOCK.UPDATE 
      });
      if (!order) throw notFound('Order not found');
      if (req.user.role === 'student' && order.userID !== req.user.id) throw forbidden();

      // 2. Check if payment already exists
      const existing = await Payments.findOne({ where: { orderID }, transaction: t });
      if (existing) throw badRequest('Payment already exists for this order');

      // Resolve payment method from either paymentMethodID or mobile client `method`
      let paymentMethodID = rawMethodId;
      if (!paymentMethodID) {
        if (rawMethod === 'wallet') {
          const byName = await PaymentMethods.findOne({
            where: sequelize.where(
              sequelize.fn('LOWER', sequelize.col('name')),
              'wallet'
            ),
            transaction: t,
          });
          paymentMethodID = byName?.paymentMethodID;
        } else if (rawMethod === 'mobile_money') {
          const byName =
            (await PaymentMethods.findOne({
              where: sequelize.where(
                sequelize.fn('LOWER', sequelize.col('name')),
                'orange money'
              ),
              transaction: t,
            })) ||
            (await PaymentMethods.findOne({
              where: sequelize.where(
                sequelize.fn('LOWER', sequelize.col('name')),
                'mtn money'
              ),
              transaction: t,
            })) ||
            (await PaymentMethods.findOne({
              where: sequelize.where(
                sequelize.fn('LOWER', sequelize.col('name')),
                'wave'
              ),
              transaction: t,
            })) ||
            (await PaymentMethods.findOne({
              where: sequelize.where(
                sequelize.fn('LOWER', sequelize.col('name')),
                'moov money'
              ),
              transaction: t,
            }));
          paymentMethodID = byName?.paymentMethodID;
        } else if (rawMethod === 'qr_pay') {
          if (status !== 'pending') {
            throw badRequest('QR on-site payment must be created as pending');
          }
          const byName = await PaymentMethods.findOne({
            where: sequelize.where(
              sequelize.fn('LOWER', sequelize.col('name')),
              'wallet'
            ),
            transaction: t,
          });
          paymentMethodID = byName?.paymentMethodID;
        }
      }
      if (!paymentMethodID) {
        throw badRequest('paymentMethodID is required');
      }

      // 3. Logic for 'paid' status
      if (status === 'paid') {
        const method = await PaymentMethods.findByPk(paymentMethodID, { transaction: t });
        if (!method) throw badRequest('Invalid payment method');

        // Wallet payment logic
        if (method.name.toLowerCase() === 'wallet') {
          const wallet = await Wallet.findOne({ 
            where: { userID: order.userID },
            transaction: t,
            lock: t.LOCK.UPDATE
          });

          if (!wallet || Number(wallet.balance) < Number(order.totalPrice)) {
            throw badRequest('Insufficient wallet balance');
          }

          // Debit wallet
          wallet.balance = Number(wallet.balance) - Number(order.totalPrice);
          await wallet.save({ transaction: t });

          // Record transaction
          await WalletTransactions.create({
            userID: order.userID,
            type: 'debit',
            amount: order.totalPrice,
            orderID: order.orderID
          }, { transaction: t });
        }
      }

      // 4. Create Payment
      const payment = await Payments.create({
        paymentID: generateID('PAY', 10),
        amount: order.totalPrice,
        paymentMethodID,
        orderID: order.orderID,
        status: status
      }, { transaction: t });

      return payment;
    });

    return res.status(201).json({ paymentID: result.paymentID, paymentId: result.paymentID });
  }),
];

const getPayment = [
  validate({ params: z.object({ id: z.string().min(1).max(20) }) }),
  asyncHandler(async (req, res) => {
    const payment = await Payments.findOne({
      where: { orderID: req.params.id },
      include: [PaymentMethods]
    });
    if (!payment) throw notFound('Payment not found');
    return res.json({ payment });
  }),
];

const confirmMobileMoneySimulated = asyncHandler(async (req, res) => {
  // Simple simulation of mobile money confirmation
  const orderID = req.params.id;
  const order = await Orders.findByPk(orderID);
  if (!order) throw notFound('Order not found');
  const existing = await Payments.findOne({ where: { orderID: order.orderID } });
  if (existing) {
    existing.status = 'paid';
    await existing.save();
    return res.json({ ok: true, paymentID: existing.paymentID, paymentId: existing.paymentID });
  }

  const fallbackMethod =
    (await PaymentMethods.findOne({
      where: sequelize.where(
        sequelize.fn('LOWER', sequelize.col('name')),
        'orange money'
      ),
    })) ||
    (await PaymentMethods.findOne({
      where: sequelize.where(
        sequelize.fn('LOWER', sequelize.col('name')),
        'mtn money'
      ),
    })) ||
    (await PaymentMethods.findOne({
      where: sequelize.where(
        sequelize.fn('LOWER', sequelize.col('name')),
        'wave'
      ),
    })) ||
    (await PaymentMethods.findOne({
      where: sequelize.where(
        sequelize.fn('LOWER', sequelize.col('name')),
        'moov money'
      ),
    }));
  if (!fallbackMethod) throw badRequest('No mobile money payment method configured');

  const payment = await Payments.create({
    paymentID: generateID('PAY', 10),
    amount: order.totalPrice,
    paymentMethodID: fallbackMethod.paymentMethodID,
    orderID: order.orderID,
    status: 'paid'
  });

  return res.json({ ok: true, paymentID: payment.paymentID, paymentId: payment.paymentID });
});

module.exports = {
  createPayment,
  getPayment,
  confirmMobileMoneySimulated,
};
