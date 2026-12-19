const express = require('express');
const router = express.Router();
const { verifyToken, requireRole } = require('../middleware/auth');
const {
  getBuses,
  updateBus,
  getDrivers,
  assignDriverToBus,
  getRevenue,
  getComplaints,
  updateComplaint,
  getDashboardStats,
  getDriverPerformance
} = require('../controllers/operatorController');
const profileController = require('../controllers/profileController');

// All operator routes require bus_operator role
router.use(verifyToken, requireRole('bus_operator'));

router.get('/buses', getBuses);
router.put('/buses/:id', updateBus);

router.get('/drivers', getDrivers);
router.get('/drivers/performance', getDriverPerformance);
router.post('/assign-driver', assignDriverToBus);

router.get('/revenue', getRevenue);

router.get('/complaints', getComplaints);
router.put('/complaints/:id', updateComplaint);

router.get('/dashboard-stats', getDashboardStats);

// Own profile (UC-21)
router.get('/profile', profileController.getProfile);
router.put('/profile', profileController.updateProfile);

module.exports = router;
