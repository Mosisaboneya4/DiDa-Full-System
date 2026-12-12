const express = require('express');
const router = express.Router();
const { verifyToken, requireRole } = require('../middleware/auth');
const {
  getBuses,
  updateBus,
  getDrivers,
  createDriver,
  assignDriverToBus,
  getRevenue,
  getComplaints,
  updateComplaint,
  getDashboardStats
} = require('../controllers/operatorController');

// All operator routes require bus_operator role
router.use(verifyToken, requireRole('bus_operator'));

router.get('/buses', getBuses);
router.put('/buses/:id', updateBus);

router.get('/drivers', getDrivers);
router.post('/drivers', createDriver);
router.post('/assign-driver', assignDriverToBus);

router.get('/revenue', getRevenue);

router.get('/complaints', getComplaints);
router.put('/complaints/:id', updateComplaint);

router.get('/dashboard-stats', getDashboardStats);

module.exports = router;
