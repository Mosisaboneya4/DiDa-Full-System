const express = require('express');
const router = express.Router();
const authController = require('../controllers/authController');

// Email/password auth routes
router.post('/login', authController.login);

module.exports = router;
