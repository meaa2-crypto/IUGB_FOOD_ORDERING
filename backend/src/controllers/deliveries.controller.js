const { z } = require('zod');
const asyncHandler = require('../utils/asyncHandler');
const validate = require('../middlewares/validate');
const { notFound, forbidden } = require('../utils/errors');
const { Deliveries, Orders, Users } = require('../models');

const listDeliveries = asyncHandler(async (req, res) => {
  if (!['admin', 'delivery'].includes(req.user.role)) throw forbidden();
  
  const where = {};
  if (req.user.role === 'delivery') {
    where.assignedTo = req.user.id;
  }

  const deliveries = await Deliveries.findAll({
    where,
    include: [{ model: Orders, include: [Users] }]
  });
  return res.json({ deliveries });
});

const getDelivery = [
  validate({ params: z.object({ id: z.coerce.number().int().positive() }) }),
  asyncHandler(async (req, res) => {
    const delivery = await Deliveries.findByPk(req.params.id, {
      include: [Orders]
    });
    if (!delivery) throw notFound('Delivery not found');
    
    const canSee = req.user.role === 'admin' || delivery.assignedTo === req.user.id;
    if (!canSee) throw forbidden();

    return res.json({ delivery });
  }),
];

const updateDeliveryStatus = [
  validate({
    params: z.object({ id: z.coerce.number().int().positive() }),
    body: z.object({ status: z.string().min(2) }),
  }),
  asyncHandler(async (req, res) => {
    const delivery = await Deliveries.findByPk(req.params.id);
    if (!delivery) throw notFound('Delivery not found');

    const canUpdate = req.user.role === 'admin' || delivery.assignedTo === req.user.id;
    if (!canUpdate) throw forbidden();

    delivery.status = req.body.status;
    await delivery.save();

    return res.json({ ok: true });
  }),
];

const assignDelivery = [
  validate({
    params: z.object({ id: z.coerce.number().int().positive() }),
    body: z.object({ assignedTo: z.string().min(1).max(20) }),
  }),
  asyncHandler(async (req, res) => {
    if (req.user.role !== 'admin') throw forbidden();
    
    const delivery = await Deliveries.findByPk(req.params.id);
    if (!delivery) throw notFound('Delivery not found');

    delivery.assignedTo = req.body.assignedTo;
    await delivery.save();

    return res.json({ ok: true });
  }),
];

module.exports = {
  listDeliveries,
  getDelivery,
  updateDeliveryStatus,
  assignDelivery,
};
