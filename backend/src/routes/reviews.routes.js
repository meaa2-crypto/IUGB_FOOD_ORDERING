const router = require('express').Router();

const auth = require('../middlewares/auth');
const { requireRole } = require('../middlewares/roles');
const reviewsController = require('../controllers/reviews.controller');

router.post(
  '/orders/:id/review',
  auth,
  requireRole(['student']),
  ...reviewsController.createReview
);

router.get('/orders/:orderID/review', reviewsController.getReviewByOrder);
router.get('/menu-items/:id/reviews', reviewsController.listReviewsForMenuItem);

module.exports = router;
