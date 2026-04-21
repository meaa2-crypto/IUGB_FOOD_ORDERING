const router = require('express').Router();

const auth = require('../middlewares/auth');
const authController = require('../controllers/auth.controller');
const { authRateLimiter } = require('../middlewares/rateLimit');

const authLimiter = authRateLimiter();

router.post('/register', authLimiter, ...authController.register);
router.post('/login', authLimiter, ...authController.login);
router.post('/refresh', ...authController.refresh);
router.post('/logout', ...authController.logout);
router.get('/me', auth, authController.me);

module.exports = router;
