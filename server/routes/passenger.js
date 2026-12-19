const express = require('express');
const router = express.Router();
const { verifyToken, requireRole } = require('../middleware/auth');
const passengerController = require('../controllers/passengerController');
const otpController = require('../controllers/otpController');

// Public routes (no authentication required)

// Email OTP registration
router.post('/register/request-otp', otpController.requestRegistrationOtp);
router.post('/register/resend-otp', otpController.resendRegistrationOtp);
router.post('/register/verify-otp', otpController.verifyRegistrationOtp);

// Password reset by email OTP
router.post('/password/forgot', otpController.requestPasswordReset);
router.post('/password/resend-otp', otpController.resendPasswordResetOtp);
router.post('/password/verify-otp', otpController.verifyPasswordResetOtp);
router.post('/password/reset', otpController.resetPassword);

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
router.get('/wallet/transactions', passengerController.getTransactions);

// Trips
router.get('/trips/history', passengerController.getTripHistory);

// Notifications (UC-08)
router.get('/notifications', passengerController.getNotifications);
router.put('/notifications/read', passengerController.markNotificationsRead);
router.put('/notifications/delivered', passengerController.ackNotifications);
router.post('/devices', passengerController.registerDevice);
router.delete('/devices/:token', passengerController.unregisterDevice);

// Live bus tracking
router.get('/bus/track', passengerController.getBusTracking);

// Routes and fares
router.get('/routes', passengerController.getRoutes);

// Complaints
router.post('/complaint', passengerController.createComplaint);
router.get('/complaints', passengerController.getMyComplaints);

module.exports = router;
