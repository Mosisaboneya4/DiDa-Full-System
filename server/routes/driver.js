const express = require('express');
const router = express.Router();
const { verifyToken, requireRole } = require('../middleware/auth');
const driverController = require('../controllers/driverController');
const profileController = require('../controllers/profileController');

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

// Own profile (UC-21)
router.get('/profile', profileController.getProfile);
router.put('/profile', profileController.updateProfile);

// Complaints (UC-25)
router.post('/complaint', driverController.createComplaint);
router.get('/complaints', driverController.getMyComplaints);

module.exports = router;
