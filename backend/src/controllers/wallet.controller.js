const { z } = require('zod');
const asyncHandler = require('../utils/asyncHandler');
const validate = require('../middlewares/validate');
const { badRequest, forbidden, notFound } = require('../utils/errors');
const { Wallet, WalletTransactions, Users, sequelize } = require('../models');
const { generateID } = require('../utils/crypto');

const getMyWallet = asyncHandler(async (req, res) => {
  let [wallet] = await Wallet.findOrCreate({
    where: { userID: req.user.id },
    defaults: {
      walletID: generateID('W', 10),
      userID: req.user.id,
      balance: 0
    }
  });

  return res.json({
    wallet: {
      walletID: wallet.walletID,
      userId: wallet.userID,
      balance: Number(wallet.balance),
      updatedAt: wallet.updatedAt
    },
  });
});

const listMyTransactions = [
  validate({
    query: z.object({
      limit: z.coerce.number().int().min(1).max(200).optional().default(50),
    }).optional(),
  }),
  asyncHandler(async (req, res) => {
    const raw = req.query?.limit;
    const limit = Math.min(
      200,
      Math.max(1, Number(raw) || 50),
    );
    const transactions = await WalletTransactions.findAll({
      where: { userID: req.user.id },
      limit,
      order: [['createdAt', 'DESC']]
    });
    return res.json({ transactions });
  }),
];

const topUpUser = [
  validate({
    body: z.object({
      userId: z.string().min(1).max(36),
      amount: z.number().positive(),
    }),
  }),
  asyncHandler(async (req, res) => {
    if (req.user.role !== 'admin') throw forbidden();

    await sequelize.transaction(async (t) => {
      let [wallet] = await Wallet.findOrCreate({
        where: { userID: req.body.userId },
        defaults: {
          walletID: generateID('W', 10),
          userID: req.body.userId,
          balance: 0
        },
        transaction: t
      });

      wallet.balance = Number(wallet.balance) + req.body.amount;
      await wallet.save({ transaction: t });

      await WalletTransactions.create({
        userID: req.body.userId,
        type: 'topup',
        amount: req.body.amount
      }, { transaction: t });
    });

    return res.json({ ok: true });
  }),
];

const topUpMeSimulated = [
  validate({
    body: z.object({
      amount: z.number().positive(),
    }),
  }),
  asyncHandler(async (req, res) => {
    // Simulated top up for students
    await sequelize.transaction(async (t) => {
      let [wallet] = await Wallet.findOrCreate({
        where: { userID: req.user.id },
        defaults: {
          walletID: generateID('W', 10),
          userID: req.user.id,
          balance: 0
        },
        transaction: t
      });

      wallet.balance = Number(wallet.balance) + req.body.amount;
      await wallet.save({ transaction: t });

      await WalletTransactions.create({
        userID: req.user.id,
        type: 'topup',
        amount: req.body.amount
      }, { transaction: t });
    });

    return res.json({ ok: true, simulated: true });
  }),
];

const listAllRecharges = asyncHandler(async (req, res) => {
  if (req.user.role !== 'admin' && req.user.role !== 'staff') throw forbidden();

  const transactions = await WalletTransactions.findAll({
    where: { type: 'topup' },
    include: [
      {
        model: Users,
        attributes: ['name', 'email']
      }
    ],
    order: [['createdAt', 'DESC']],
    limit: 100
  });

  const formatted = transactions.map(t => ({
    id: t.id,
    amount: Number(t.amount),
    createdAt: t.createdAt,
    studentName: t.user?.name || 'Inconnu',
    studentEmail: t.user?.email || ''
  }));

  return res.json({ recharges: formatted });
});

module.exports = {
  getMyWallet,
  listMyTransactions,
  topUpUser,
  topUpMeSimulated,
  listAllRecharges,
};
