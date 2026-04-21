const { z } = require('zod');
const asyncHandler = require('../utils/asyncHandler');
const validate = require('../middlewares/validate');
const { notFound, forbidden } = require('../utils/errors');
const { Reviews, Orders } = require('../models');

const createReview = [
  validate({
    body: z.object({
      rating: z.number().int().min(1).max(5),
      comment: z.string().optional(),
    }),
  }),
  asyncHandler(async (req, res) => {
    const { rating, comment } = req.body;
    const orderID = req.params.id; // From URL: /api/orders/:id/review
    
    const order = await Orders.findByPk(orderID);
    if (!order) throw notFound('Order not found');
    if (order.userID !== req.user.id) throw forbidden('Not your order');

    // Check if review already exists for this order
    const existing = await Reviews.findOne({ where: { orderID } });
    if (existing) throw forbidden('Review already exists for this order');

    const review = await Reviews.create({
      userID: req.user.id,
      orderID,
      rating,
      comment
    });

    return res.status(201).json({ id: review.id });
  }),
];

const getReviewByOrder = asyncHandler(async (req, res) => {
  const review = await Reviews.findOne({
    where: { orderID: req.params.orderID }
  });
  if (!review) throw notFound('Review not found');
  return res.json({ review });
});

const listReviewsForMenuItem = asyncHandler(async (req, res) => {
  const { OrderItems } = require('../models');
  const menuItemID = req.params.id;

  // Find all reviews where the order contains this menu item
  const reviews = await Reviews.findAll({
    include: [{
      model: Orders,
      required: true,
      include: [{
        model: OrderItems,
        where: { menuItemID },
        required: true
      }]
    }, {
        model: require('../models').Users,
        attributes: ['name']
    }]
  });
  return res.json({ reviews });
});

module.exports = {
  createReview,
  getReviewByOrder,
  listReviewsForMenuItem,
};
