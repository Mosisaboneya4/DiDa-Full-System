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
    if (await Route.findOne({ routeName: req.body.routeName })) {
      return res.status(409).json({
        success: false,
        message: 'Route name already exists',
        data: null
      });
    }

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

    if (req.body.routeName) {
      const existing = await Route.findOne({
        routeName: req.body.routeName,
        _id: { $ne: id }
      });
      if (existing) {
        return res.status(409).json({
          success: false,
          message: 'Route name already exists',
          data: null
        });
      }
    }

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
    const { routeId } = req.body;
    const fareAmount = Number(req.body.fareAmount);

    if (!Number.isFinite(fareAmount) || fareAmount < 0) {
      return res.status(400).json({
        success: false,
        message: 'Fare amount must be a valid non-negative number',
        data: null
      });
    }

    const route = await Route.findByIdAndUpdate(
      routeId,
      { fareAmount },
      { new: true, runValidators: true }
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
      .populate('assignedRouteId', 'routeName startStop endStop fareAmount');
    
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
      if (endDate) {
        const end = new Date(endDate);
        // A date-only filter should include the whole end day.
        if (/^\d{4}-\d{2}-\d{2}$/.test(endDate)) {
          end.setUTCDate(end.getUTCDate() + 1);
          filter.createdAt.$lt = end;
        } else {
          filter.createdAt.$lte = end;
        }
      }
    }

    const [tickets, complaints] = await Promise.all([
      Ticket.find(filter)
        .populate('routeId', 'routeName')
        .populate('busId', 'plateNumber')
        .populate('driverId', 'fullName')
        .sort({ createdAt: -1 }),
      Complaint.find(filter)
        .populate('reporterId', 'fullName email')
        .sort({ createdAt: -1 })
    ]);

    const completedTickets = tickets.filter((ticket) => ticket.status === 'Completed');
    const failedTickets = tickets.filter((ticket) => ticket.status === 'Failed');
    const totalRevenue = completedTickets.reduce((sum, ticket) => sum + ticket.fareAmount, 0);

    res.json({
      success: true,
      message: 'Reports retrieved successfully',
      data: {
        summary: {
          totalTrips: tickets.length,
          completedTickets: completedTickets.length,
          failedTickets: failedTickets.length,
          totalRevenue,
          failedTaps: failedTickets.length
        },
        tickets,
        completedTickets,
        failedTickets,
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
