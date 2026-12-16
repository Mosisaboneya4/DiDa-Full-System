const express = require('express');

const { verifyToken, requireRole } = require('../middleware/auth');
const paymentController = require('../controllers/paymentController');

const router = express.Router();

router.use(verifyToken);
router.use(requireRole('passenger'));

router.post('/initialize', paymentController.initialize);
router.get('/:tx_ref/status', paymentController.status);

module.exports = router;
