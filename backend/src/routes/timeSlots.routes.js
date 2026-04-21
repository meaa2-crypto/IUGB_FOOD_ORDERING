const router = require('express').Router();

const auth = require('../middlewares/auth');
const { requireRole } = require('../middlewares/roles');
const timeSlotsController = require('../controllers/timeSlots.controller');

router.get('/time-slots', timeSlotsController.listTimeSlots);
router.post('/time-slots', auth, requireRole(['admin']), ...timeSlotsController.createTimeSlot);
router.patch('/time-slots/:id', auth, requireRole(['admin']), ...timeSlotsController.updateTimeSlot);

module.exports = router;
