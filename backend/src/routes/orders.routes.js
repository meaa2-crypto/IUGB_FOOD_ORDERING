const router = require('express').Router();

const auth = require('../middlewares/auth');
const { requireRole } = require('../middlewares/roles');
const ordersController = require('../controllers/orders.controller');

router.post('/orders', auth, requireRole(['student']), ...ordersController.createOrder);
router.get('/orders/my', auth, requireRole(['student']), ordersController.myOrders);
router.get('/orders', auth, requireRole(['admin', 'staff', 'delivery']), ordersController.listOrdersForAdmin);
router.get('/orders/:id', auth, ...ordersController.getOrder);
router.patch('/orders/:id/status', auth, ...ordersController.updateOrderStatus);

module.exports = router;
