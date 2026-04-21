const { z } = require('zod');
const asyncHandler = require('../utils/asyncHandler');
const validate = require('../middlewares/validate');
const { badRequest, conflict, forbidden, notFound, unauthorized } = require('../utils/errors');
const { 
  Orders, 
  OrderItems, 
  MenuItems, 
  DeliveryType,
  Deliveries,
  UserDeviceTokens,
  Users, 
  Reviews,
  sequelize 
} = require('../models');
const { generateID } = require('../utils/crypto');
const { sendToDeviceTokens } = require('../services/push.service');

const createOrder = [
  validate({
    body: z.object({
      deliveryZoneId: z.string().optional(),
      deliveryZoneID: z.string().optional(),
      deliveryTypeID: z.string().optional(),
      deliveryType: z.string().optional(),
      timeSlotID: z.coerce.number().int().positive().optional(),
      timeSlotId: z.coerce.number().int().positive().optional(),
      items: z.array(
        z.object({
          menuItemID: z.string().min(1).max(20).optional(),
          menuItemId: z.string().min(1).max(20).optional(),
          quantity: z.number().int().min(1).max(50),
        })
      ).min(1),
    }),
  }),
  asyncHandler(async (req, res) => {
    let rawDeliveryType = req.body.deliveryZoneId ?? 
                          req.body.deliveryZoneID ?? 
                          req.body.deliveryTypeID ?? 
                          req.body.deliveryType;
                          
    const timeSlotID = req.body.timeSlotID ?? req.body.timeSlotId ?? null;
    const items = (req.body.items || []).map((it) => ({
      ...it,
      menuItemID: it.menuItemID ?? it.menuItemId,
    }));
    
    if (!rawDeliveryType) throw badRequest('Delivery Zone/Type is required');

    let deliveryTypeID = rawDeliveryType;
    if (!deliveryTypeID.startsWith('DT-')) {
      const normalized = deliveryTypeID.toLowerCase();
      if (normalized === 'pickup') deliveryTypeID = 'DT-PICKUP';
      else if (normalized === 'delivery') deliveryTypeID = 'DT-DELIVER';
      else if (normalized === 'on_site' || normalized === 'on-site' || normalized === 'onsite') deliveryTypeID = 'DT-ONSITE';
    }

    const deliveryType = await DeliveryType.findByPk(deliveryTypeID);
    if (!deliveryType) {
      throw badRequest(`Invalid delivery type: ${rawDeliveryType}`);
    }

    const result = await sequelize.transaction(async (t) => {
      let total = 0;
      const computedItems = [];

      // 1. Validate Items & Calculate Total
      for (const it of items) {
        const menuItem = await MenuItems.findByPk(it.menuItemID, { transaction: t });
        if (!menuItem || !menuItem.isActive) {
          throw badRequest(`Invalid menu item: ${it.menuItemID}`);
        }
        if (menuItem.stock < it.quantity) {
          throw badRequest(`Insufficient stock for item: ${menuItem.name}`);
        }

        const unitPrice = Number(menuItem.price);
        total += unitPrice * it.quantity;

        computedItems.push({
          orderItemID: generateID('OI', 10),
          menuItemID: it.menuItemID,
          quantity: it.quantity,
          unit_price: unitPrice
        });

        // Decrement stock
        menuItem.stock -= it.quantity;
        await menuItem.save({ transaction: t });
      }

      // 2. Validate User & Tickets
      const user = await Users.findByPk(req.user.id, { transaction: t });
      if (!user) throw unauthorized();
      if (user.tickets < 1) throw badRequest('Insufficient tickets');

      // 3. Create Order
      const order = await Orders.create({
        orderID: generateID('ORD', 10),
        userID: user.userID,
        status: 'pending',
        deliveryTypeID,
        totalPrice: total,
        timeSlotID,
      }, { transaction: t });

      // 4. Create Order Items
      for (const ci of computedItems) {
        ci.orderID = order.orderID;
        await OrderItems.create(ci, { transaction: t });
      }

      // 5. Decrement user tickets
      user.tickets -= 1;
      await user.save({ transaction: t });

      return order;
    });

    return res.status(201).json({ orderID: result.orderID, orderId: result.orderID });
  }),
];

const getOrder = [
  validate({ params: z.object({ id: z.string().min(1).max(20) }) }),
  asyncHandler(async (req, res) => {
    const order = await Orders.findByPk(req.params.id, {
      include: [
        { model: Users, attributes: ['name', 'email'] },
        { model: OrderItems, include: [MenuItems] },
        { model: Reviews }
      ]
    });
    if (!order) throw notFound('Order not found');

    const canSee =
      ['admin', 'staff', 'delivery'].includes(req.user.role) ||
      order.userID === req.user.id;
    if (!canSee) throw forbidden();

    return res.json({ order });
  }),
];

const myOrders = asyncHandler(async (req, res) => {
  const orders = await Orders.findAll({
    where: { userID: req.user.id },
    order: [['createdAt', 'DESC']]
  });
  return res.json({ orders });
});

const listOrdersForAdmin = asyncHandler(async (req, res) => {
  if (!['admin', 'staff', 'delivery'].includes(req.user.role)) throw forbidden();
  const { status } = req.query;
  const where = {};
  if (status) {
    where.status = status;
  }
  
  const orders = await Orders.findAll({
    where,
    include: [
      { model: Users },
      { 
        model: OrderItems, 
        include: [{ model: MenuItems }] 
      },
      { 
        model: Deliveries, 
        include: [{ model: Users, as: 'Livreur' }] 
      },
      { model: DeliveryType },
      { model: Reviews }
    ],
    order: [['createdAt', 'DESC']]
  });
  return res.json({ orders });
});

const updateOrderStatus = [
  validate({
    params: z.object({ id: z.string().min(1).max(20) }),
    body: z.object({ status: z.string().min(2) }),
  }),
  asyncHandler(async (req, res) => {
    if (!['admin', 'staff'].includes(req.user.role)) throw forbidden();
    const order = await Orders.findByPk(req.params.id);
    if (!order) throw notFound('Order not found');

    const previousStatus = order.status;
    order.status = req.body.status;
    await order.save();

    if (previousStatus !== order.status) {
      try {
        const rows = await UserDeviceTokens.findAll({
          where: { userID: order.userID, isActive: true },
          order: [['updatedAt', 'DESC']],
        });
        const tokens = rows.map((r) => r.token).filter(Boolean);
        await sendToDeviceTokens(tokens, {
          title: 'Mise a jour de commande',
          body: `Commande ${order.orderID}: ${order.status}`,
          data: {
            type: 'order_update',
            orderId: order.orderID,
            status: order.status,
            previousStatus: previousStatus || '',
          },
        });
      } catch (_) {
        // Notification is best-effort; status update must still succeed.
      }
    }

    return res.json({ ok: true, status: order.status });
  }),
];

module.exports = {
  createOrder,
  getOrder,
  myOrders,
  listOrdersForAdmin,
  updateOrderStatus,
};
