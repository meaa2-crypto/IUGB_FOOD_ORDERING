const { z } = require('zod');
const asyncHandler = require('../utils/asyncHandler');
const validate = require('../middlewares/validate');
const { notFound, forbidden } = require('../utils/errors');
const { TimeSlots } = require('../models');

const listTimeSlots = asyncHandler(async (req, res) => {
  const slots = await TimeSlots.findAll({ 
    where: { isActive: true },
    order: [['startTime', 'ASC']]
  });
  return res.json({ timeSlots: slots });
});

const createTimeSlot = [
  validate({
    body: z.object({
      startTime: z.string().regex(/^([01]\d|2[0-3]):?([0-5]\d)$/),
      endTime: z.string().regex(/^([01]\d|2[0-3]):?([0-5]\d)$/),
      capacity: z.number().int().min(1).optional().default(10),
    }),
  }),
  asyncHandler(async (req, res) => {
    if (req.user.role !== 'admin') throw forbidden();
    const slot = await TimeSlots.create(req.body);
    return res.status(201).json({ id: slot.id });
  }),
];

const updateTimeSlot = [
  validate({ 
    params: z.object({ id: z.coerce.number().int().positive() }),
    body: z.object({
      startTime: z.string().regex(/^([01]\d|2[0-3]):?([0-5]\d)$/).optional(),
      endTime: z.string().regex(/^([01]\d|2[0-3]):?([0-5]\d)$/).optional(),
      capacity: z.number().int().min(1).optional(),
      isActive: z.boolean().optional(),
    }),
  }),
  asyncHandler(async (req, res) => {
    if (req.user.role !== 'admin') throw forbidden();
    const [updated] = await TimeSlots.update(req.body, { where: { id: req.params.id } });
    if (!updated) throw notFound('Time slot not found');
    return res.json({ ok: true });
  }),
];

module.exports = {
  listTimeSlots,
  createTimeSlot,
  updateTimeSlot,
};
