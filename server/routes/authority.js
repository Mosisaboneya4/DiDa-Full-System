const express = require('express');
const router = express.Router();
const { verifyToken, requireRole } = require('../middleware/auth');
const {
  getRoutes,
  createRoute,
  updateRoute,
  deleteRoute,
  updateFare,
  registerBus,
  updateBus,
  assignRouteToBus,
  getAuthorityBuses,
  getReports,
  getDashboardStats
} = require('../controllers/authorityController');

// All authority routes require transport_authority role
router.use(verifyToken, requireRole('transport_authority'));

router.get('/routes', getRoutes);
router.post('/routes', createRoute);
router.put('/routes/:id', updateRoute);
router.delete('/routes/:id', deleteRoute);

router.put('/fares', updateFare);

router.post('/buses', registerBus);
router.get('/buses', getAuthorityBuses);
router.put('/buses/:id', updateBus);
router.post('/assign-route', assignRouteToBus);

router.get('/reports', getReports);

router.get('/dashboard-stats', getDashboardStats);

module.exports = router;
