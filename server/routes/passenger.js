const express = require('express');
const router = express.Router();
const { verifyToken, requireRole } = require('../middleware/auth');
const passengerController = require('../controllers/passengerController');

// Public routes (no authentication required)
router.post('/register', passengerController.register);
router.post('/login', passengerController.login);

// Protected routes (require authentication and passenger role)
router.use(verifyToken);
router.use(requireRole('passenger'));

// Cards
router.post('/cards/register', passengerController.registerCard);
router.get('/cards', passengerController.getCards);
router.delete('/cards/:id', passengerController.deleteCard);

// Profile & account management
router.get('/profile', passengerController.getProfile);
router.put('/profile', passengerController.updateProfile);
router.post('/profile/change-password', passengerController.changePassword);
router.delete('/account', passengerController.deleteAccount);

// Phone-to-phone NFC payment
router.post('/phone-pay/token', passengerController.createPhonePayToken);

// Wallet
router.get('/wallet/balance', passengerController.getBalance);
router.post('/wallet/topup', passengerController.topUp);
router.get('/wallet/transactions', passengerController.getTransactions);

// Trips
router.get('/trips/history', passengerController.getTripHistory);

// Notifications
router.get('/notifications', passengerController.getNotifications);
router.put('/notifications/read', passengerController.markNotificationsRead);

// Live bus tracking
router.get('/bus/track', passengerController.getBusTracking);

// Complaints
router.post('/complaint', passengerController.createComplaint);
router.get('/complaints', passengerController.getMyComplaints);

module.exports = router;
