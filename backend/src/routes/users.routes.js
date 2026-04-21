const router = require('express').Router();

const auth = require('../middlewares/auth');
const { requireRole } = require('../middlewares/roles');
const usersController = require('../controllers/users.controller');

router.get('/', auth, requireRole(['admin', 'staff']), usersController.listUsers);
router.get('/by-email', auth, requireRole(['admin', 'staff']), usersController.getUserByEmail);
router.patch('/:id/role', auth, requireRole(['admin']), usersController.patchRole);
router.patch('/:id/tickets', auth, requireRole(['admin']), usersController.patchTickets);

module.exports = router;
