const asyncHandler = require('../utils/asyncHandler');
const { 
  Orders, 
  Users, 
  MenuItems, 
  Payments, 
  sequelize 
} = require('../models');
const { Op } = require('sequelize');

const getAdminStats = asyncHandler(async (req, res) => {
  const days = req.query.days ? parseInt(req.query.days) : 7;
  const startDate = new Date();
  startDate.setDate(startDate.getDate() - days);

  const [
    totalOrders,
    totalUsers,
    totalRevenue,
    activeMenuItems,
    recentOrders,
    todayOrders,
    todayRevenue,
    todayDelivered
  ] = await Promise.all([
    Orders.count(),
    Users.count(),
    Payments.sum('amount', { where: { status: 'paid' } }),
    MenuItems.count({ where: { isActive: true } }),
    Orders.findAll({
      limit: 10,
      order: [['createdAt', 'DESC']],
      include: [Users]
    }),
    Orders.count({ where: { 
      createdAt: { [Op.gte]: new Date(Date.now() - 24 * 60 * 60 * 1000) } 
    }}),
    Orders.sum('totalPrice', { where: { 
      createdAt: { [Op.gte]: new Date(Date.now() - 24 * 60 * 60 * 1000) } 
    }}),
    Orders.count({ where: { 
      status: { [Op.in]: ['delivered', 'picked_up'] },
      createdAt: { [Op.gte]: new Date(Date.now() - 24 * 60 * 60 * 1000) } 
    }})
  ]);

  return res.json({
    stats: {
      totalOrders,
      totalUsers,
      totalRevenue: totalRevenue || 0,
      activeMenuItems,
    },
    today: {
      orders: { total: todayOrders || 0 },
      payments: { paidAmount: todayRevenue || 0 },
      delivered: todayDelivered || 0,
    },
    recentOrders
  });
});

module.exports = {
  getAdminStats,
};
