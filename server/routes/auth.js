const express = require('express');
const router = express.Router();
const passengerController = require('../controllers/passengerController');
const authController = require('../controllers/authController');

// Email/password auth routes
router.post('/login', authController.login);

// Native Google Sign-In: the app posts a Google ID token, the server
// verifies it and returns a DiDa JWT.
router.post('/google', passengerController.googleSignIn);

module.exports = router;
