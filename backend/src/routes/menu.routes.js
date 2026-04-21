const router = require('express').Router();

const auth = require('../middlewares/auth');
const { requireRole } = require('../middlewares/roles');
const menuController = require('../controllers/menu.controller');

router.get('/categories', menuController.listCategories);
router.post('/categories', auth, requireRole(['admin']), ...menuController.createCategory);

router.get('/menu-items', menuController.listMenuItems);
router.get('/menu-items/admin', auth, requireRole(['admin', 'staff']), menuController.listMenuItemsAdmin);
router.get('/menu-schedule/week', auth, requireRole(['admin', 'staff']), menuController.getWeeklyMenu);
router.put('/menu-schedule/week', auth, requireRole(['admin', 'staff']), ...menuController.updateWeeklyMenu);
router.get(
  '/menu-items/low-stock',
  auth,
  requireRole(['admin', 'staff']),
  menuController.listLowStockMenuItems
);
router.get('/menu-items/:id', ...menuController.getMenuItem);
router.get('/menu-items/:id/options', menuController.listMenuItemOptions);
router.get(
  '/menu-items/:id/options/admin',
  auth,
  requireRole(['admin', 'staff']),
  menuController.listMenuItemOptionsAdmin
);
router.post(
  '/menu-items/:id/options',
  auth,
  requireRole(['admin', 'staff']),
  ...menuController.createMenuItemOption
);
router.patch(
  '/menu-items/:id/options/:optionId',
  auth,
  requireRole(['admin', 'staff']),
  ...menuController.updateMenuItemOption
);
router.delete(
  '/menu-items/:id/options/:optionId',
  auth,
  requireRole(['admin', 'staff']),
  menuController.deleteMenuItemOption
);
router.post('/menu-items', auth, requireRole(['admin', 'staff']), ...menuController.createMenuItem);
router.patch('/menu-items/:id', auth, requireRole(['admin', 'staff']), ...menuController.updateMenuItem);
router.patch('/menu-items/:id/stock', auth, requireRole(['admin', 'staff']), ...menuController.updateMenuItemStock);
router.delete('/menu-items/:id', auth, requireRole(['admin', 'staff']), ...menuController.deleteMenuItem);

module.exports = router;
