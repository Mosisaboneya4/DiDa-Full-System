const Route = require('../models/Route');
const Bus = require('../models/Bus');
const Complaint = require('../models/Complaint');
const Ticket = require('../models/Ticket');

const getRoutes = async (req, res) => {
  try {
    const routes = await Route.find();
    res.json({
      success: true,
      message: 'Routes retrieved successfully',
      data: routes
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const createRoute = async (req, res) => {
  try {
    const route = await Route.create(req.body);
    res.status(201).json({
      success: true,
      message: 'Route created successfully',
      data: route
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const updateRoute = async (req, res) => {
  try {
    const { id } = req.params;
    const route = await Route.findByIdAndUpdate(id, req.body, { new: true });

    if (!route) {
      return res.status(404).json({
        success: false,
        message: 'Route not found',
        data: null
      });
    }

    res.json({
      success: true,
      message: 'Route updated successfully',
      data: route
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const deleteRoute = async (req, res) => {
  try {
    const { id } = req.params;
    const route = await Route.findByIdAndDelete(id);

    if (!route) {
      return res.status(404).json({
        success: false,
        message: 'Route not found',
        data: null
      });
    }

    res.json({
      success: true,
      message: 'Route deleted successfully',
      data: null
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const updateFare = async (req, res) => {
  try {
    const { routeId, fareAmount } = req.body;
    const route = await Route.findByIdAndUpdate(
      routeId,
      { fareAmount },
      { new: true }
    );

    if (!route) {
      return res.status(404).json({
        success: false,
        message: 'Route not found',
        data: null
      });
    }

    res.json({
      success: true,
      message: 'Fare updated successfully',
      data: route
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const registerBus = async (req, res) => {
  try {
    const bus = await Bus.create(req.body);
    res.status(201).json({
      success: true,
      message: 'Bus registered successfully',
      data: bus
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const getAuthorityBuses = async (req, res) => {
  try {
    const buses = await Bus.find()
      .populate('assignedDriverId', 'fullName licenseNumber isOnline')
      .populate('assignedRouteId', 'routeName startStop endStop');
    
    res.json({
      success: true,
      message: 'Buses retrieved successfully',
      data: buses
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const getReports = async (req, res) => {
  try {
    const { startDate, endDate } = req.query;
    const filter = {};
    
    if (startDate || endDate) {
      filter.createdAt = {};
      if (startDate) filter.createdAt.$gte = new Date(startDate);
      if (endDate) filter.createdAt.$lte = new Date(endDate);
    }

    const tickets = await Ticket.find(filter).populate('routeId', 'routeName');
    const complaints = await Complaint.find(filter).populate('reporterId', 'fullName email');

    res.json({
      success: true,
      message: 'Reports retrieved successfully',
      data: {
        tickets,
        complaints
      }
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const getDashboardStats = async (req, res) => {
  try {
    const totalRoutes = await Route.countDocuments();
    const totalBuses = await Bus.countDocuments();
    const activeBuses = await Bus.countDocuments({ status: 'Active' });
    const totalComplaints = await Complaint.countDocuments();
    const solvedComplaints = await Complaint.countDocuments({ status: 'Solved' });

    res.json({
      success: true,
      message: 'Dashboard stats retrieved successfully',
      data: {
        totalRoutes,
        totalBuses,
        activeBuses,
        totalComplaints,
        solvedComplaints
      }
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

module.exports = {
  getRoutes,
  createRoute,
  updateRoute,
  deleteRoute,
  updateFare,
  registerBus,
  getAuthorityBuses,
  getReports,
  getDashboardStats
};
