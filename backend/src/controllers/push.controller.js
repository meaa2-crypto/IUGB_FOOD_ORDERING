const { z } = require('zod');
const asyncHandler = require('../utils/asyncHandler');
const validate = require('../middlewares/validate');
const { UserDeviceTokens } = require('../models');
const { sendToDeviceTokens } = require('../services/push.service');

const registerDeviceToken = [
  validate({
    body: z.object({
      token: z.string().min(10),
      platform: z.string().optional(),
    }),
  }),
  asyncHandler(async (req, res) => {
    const { token, platform } = req.body;
    
    await UserDeviceTokens.upsert({
      userID: req.user.id,
      token,
      platform,
      isActive: true,
      lastSeenAt: new Date()
    });
 
    return res.json({ ok: true });
  }),
];
 
const unregisterDeviceToken = [
  validate({ body: z.object({ token: z.string().min(10) }) }),
  asyncHandler(async (req, res) => {
    await UserDeviceTokens.update(
      { isActive: false },
      { where: { token: req.body.token, userID: req.user.id } }
    );
    return res.json({ ok: true });
  }),
];

const sendTestNotification = [
  validate({
    body: z.object({
      title: z.string().min(1).max(80).optional(),
      body: z.string().min(1).max(240).optional(),
      userId: z.string().min(1).max(36).optional(),
    }).optional(),
  }),
  asyncHandler(async (req, res) => {
    const targetUserId = req.body?.userId || req.user.id;
    const rows = await UserDeviceTokens.findAll({
      where: { userID: targetUserId, isActive: true },
      order: [['updatedAt', 'DESC']],
    });
    const tokens = rows.map((r) => r.token).filter(Boolean);

    const result = await sendToDeviceTokens(tokens, {
      title: req.body?.title || 'Test notification',
      body: req.body?.body || 'Le push FCM fonctionne.',
      data: {
        type: 'order_update',
        orderId: 'TEST-ORDER',
      },
    });

    return res.json({
      ok: true,
      targetUserId,
      tokenCount: tokens.length,
      push: result,
    });
  }),
];
 
module.exports = {
  registerDeviceToken,
  unregisterDeviceToken,
  sendTestNotification,
};
