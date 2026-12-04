const express = require('express');
const router = express.Router();
const { verifyToken, requireRole } = require('../middleware/auth');
const driverController = require('../controllers/driverController');

// Online drivers with live location, for the passenger live-tracking map.
// Registered before the driver-only block in the shared driver router pattern,
// so this lives in its own namespace: GET /api/drivers/online.
router.get('/online', verifyToken, requireRole('passenger'), driverController.getOnlineDrivers);

module.exports = router;
