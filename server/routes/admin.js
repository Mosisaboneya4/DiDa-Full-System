const express = require('express');
const router = express.Router();
const { verifyToken, requireRole } = require('../middleware/auth');
const {
  getUsers,
  createUser,
  updateUser,
  deleteUser,
  getNfcCards,
  createNfcCard,
  updateNfcCard,
  deleteNfcCard,
  getConfig,
  updateConfig,
  getDashboardStats
} = require('../controllers/adminController');

// All admin routes require admin role
router.use(verifyToken, requireRole('admin'));

router.get('/users', getUsers);
router.post('/users', createUser);
router.put('/users/:id', updateUser);
router.delete('/users/:id', deleteUser);

router.get('/nfc-cards', getNfcCards);
router.post('/nfc-cards', createNfcCard);
router.put('/nfc-cards/:id', updateNfcCard);
router.delete('/nfc-cards/:id', deleteNfcCard);

router.get('/config', getConfig);
router.put('/config', updateConfig);

router.get('/dashboard-stats', getDashboardStats);

module.exports = router;
