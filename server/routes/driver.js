const express = require('express');
const router = express.Router();
const { verifyToken, requireRole } = require('../middleware/auth');
const driverController = require('../controllers/driverController');

// Auth
router.post('/login', driverController.login);

// All non-login driver routes require authentication and driver role
router.use(verifyToken);
router.use(requireRole('driver'));

// Card Verification
router.post('/verify-card', driverController.verifyCard);

// Driver Status
router.post('/go-online', driverController.goOnline);
router.post('/go-offline', driverController.goOffline);
router.post('/location', driverController.updateLocation);

// Trip Info
router.get('/trip-summary', driverController.getTripSummary);
router.get('/assigned-route', driverController.getAssignedRoute);

module.exports = router;
