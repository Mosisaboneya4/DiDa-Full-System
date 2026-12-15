const Route = require('../models/Route');
const Bus = require('../models/Bus');
const Complaint = require('../models/Complaint');
const Ticket = require('../models/Ticket');

const parseStops = (value) => {
  if (Array.isArray(value)) return value.map((v) => String(v).trim()).filter(Boolean);
  if (typeof value === 'string') return value.split(',').map((v) => v.trim()).filter(Boolean);
  return [];
};

const missingRouteFields = (body) => {
  const missing = [];
  if (!body.routeName || !String(body.routeName).trim()) missing.push('routeName');
  if (!body.startStop || !String(body.startStop).trim()) missing.push('startStop');
  if (!body.endStop || !String(body.endStop).trim()) missing.push('endStop');
  const fareAmount = Number(body.fareAmount);
  if (body.fareAmount === undefined || body.fareAmount === null || !Number.isFinite(fareAmount) || fareAmount < 0) missing.push('fareAmount');
  return missing;
};

const missingBusFields = (body) => {
  const missing = [];
  if (!body.plateNumber || !String(body.plateNumber).trim()) missing.push('plateNumber');
  if (typeof body.capacity !== 'number' || !Number.isInteger(body.capacity) || body.capacity < 1) missing.push('capacity');
  if (!['Active', 'Inactive'].includes(body.status)) missing.push('status');
  return missing;
};

// A saved route is assigned to every bus that does not have a route yet.
const assignRouteToUnassignedBuses = async (routeId) => {
  await Bus.updateMany({ assignedRouteId: null }, { $set: { assignedRouteId: routeId } });
};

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
    const missing = missingRouteFields(req.body);
    if (missing.length > 0) {
      return res.status(400).json({
        success: false,
        message: 'Please provide all route fields: route name, start stop, end stop, intermediate stops, and fare amount.',
        missing,
        data: null
      });
    }

    if (await Route.findOne({ routeName: req.body.routeName })) {
      return res.status(409).json({
        success: false,
        message: 'Route name already exists',
        data: null
      });
    }

    const route = await Route.create({
      ...req.body,
      stops: parseStops(req.body.stops)
    });
    await assignRouteToUnassignedBuses(route._id);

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
    const updates = req.body;

    const missing = missingRouteFields({ routeName: updates.routeName, startStop: updates.startStop, endStop: updates.endStop, fareAmount: updates.fareAmount });
    if (missing.length > 0) {
      return res.status(400).json({
        success: false,
        message: 'Please provide all route fields: route name, start stop, end stop, intermediate stops, and fare amount.',
        missing,
        data: null
      });
    }

    if (updates.routeName && (await Route.findOne({ routeName: updates.routeName, _id: { $ne: id } }))) {
      return res.status(409).json({
        success: false,
        message: 'Route name already exists',
        data: null
      });
    }

    const route = await Route.findByIdAndUpdate(id, {
      ...updates,
      ...(updates.stops !== undefined ? { stops: parseStops(updates.stops) } : {})
    }, { new: true });

    if (!route) {
      return res.status(404).json({
        success: false,
        message: 'Route not found',
        data: null
      });
    }

    await assignRouteToUnassignedBuses(route._id);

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
    const missing = missingBusFields(req.body);
    if (missing.length > 0) {
      return res.status(400).json({
        success: false,
        message: 'Please provide all bus fields: plate number, capacity, and status.',
        missing,
        data: null
      });
    }

    const plateNumber = String(req.body.plateNumber).trim();
    if (await Bus.findOne({ plateNumber })) {
      return res.status(409).json({
        success: false,
        message: 'Plate number already registered',
        data: null
      });
    }

    const bus = await Bus.create({
      plateNumber,
      capacity: req.body.capacity,
      status: req.body.status
    });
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

const updateBus = async (req, res) => {
  try {
    const { id } = req.params;
    const bus = await Bus.findById(id);

    if (!bus) {
      return res.status(404).json({
        success: false,
        message: 'Bus not found',
        data: null
      });
    }

    if (req.body.plateNumber !== undefined) {
      const plateNumber = String(req.body.plateNumber).trim();
      if (!plateNumber) {
        return res.status(400).json({
          success: false,
          message: 'Plate number is required',
          data: null
        });
      }
      if (await Bus.findOne({ plateNumber, _id: { $ne: id } })) {
        return res.status(409).json({
          success: false,
          message: 'Plate number already registered',
          data: null
        });
      }
      bus.plateNumber = plateNumber;
    }

    if (req.body.capacity !== undefined) {
      if (!Number.isInteger(req.body.capacity) || req.body.capacity < 1) {
        return res.status(400).json({
          success: false,
          message: 'Capacity must be a whole number greater than zero',
          data: null
        });
      }
      bus.capacity = req.body.capacity;
    }

    if (req.body.status !== undefined) {
      if (!['Active', 'Inactive'].includes(req.body.status)) {
        return res.status(400).json({
          success: false,
          message: 'Status must be Active or Inactive',
          data: null
        });
      }
      bus.status = req.body.status;
    }

    if (req.body.assignedRouteId !== undefined) {
      if (req.body.assignedRouteId === null || req.body.assignedRouteId === '') {
        bus.assignedRouteId = null;
      } else {
        const route = await Route.findById(req.body.assignedRouteId);
        if (!route) {
          return res.status(404).json({
            success: false,
            message: 'Route not found',
            data: null
          });
        }
        bus.assignedRouteId = route._id;
      }
    }

    await bus.save();

    const populatedBus = await Bus.findById(bus._id)
      .populate('assignedDriverId', 'fullName licenseNumber isOnline')
      .populate('assignedRouteId', 'routeName startStop endStop fareAmount');

    res.json({
      success: true,
      message: 'Bus updated successfully',
      data: populatedBus
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const assignRouteToBus = async (req, res) => {
  try {
    const { busId, routeId } = req.body;
    if (!busId || !routeId) {
      return res.status(400).json({
        success: false,
        message: 'Bus id and route id are required',
        data: null
      });
    }

    const bus = await Bus.findById(busId);
    if (!bus) {
      return res.status(404).json({
        success: false,
        message: 'Bus not found',
        data: null
      });
    }

    const route = await Route.findById(routeId);
    if (!route) {
      return res.status(404).json({
        success: false,
        message: 'Route not found',
        data: null
      });
    }

    bus.assignedRouteId = route._id;
    await bus.save();

    res.json({
      success: true,
      message: 'Route assigned to bus successfully',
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
  updateBus,
  assignRouteToBus,
  getAuthorityBuses,
  getReports,
  getDashboardStats
};
