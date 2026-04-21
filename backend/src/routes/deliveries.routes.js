const router = require('express').Router();

const auth = require('../middlewares/auth');
const deliveriesController = require('../controllers/deliveries.controller');

router.get('/deliveries', auth, deliveriesController.listDeliveries);
router.post('/orders/:id/delivery/assign', auth, ...deliveriesController.assignDelivery);
router.patch('/deliveries/:id/status', auth, ...deliveriesController.updateDeliveryStatus);

module.exports = router;
