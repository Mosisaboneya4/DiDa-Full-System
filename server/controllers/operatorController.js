const Bus = require('../models/Bus');
const Driver = require('../models/Driver');
const User = require('../models/User');
const Complaint = require('../models/Complaint');
const Ticket = require('../models/Ticket');
const Transaction = require('../models/Transaction');

const roundMoney = (value) => Math.round((Number(value) + Number.EPSILON) * 100) / 100;

const getBuses = async (req, res) => {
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

const updateBus = async (req, res) => {
  try {
    const { id } = req.params;
    const bus = await Bus.findByIdAndUpdate(id, req.body, { new: true })
      .populate('assignedDriverId', 'fullName licenseNumber isOnline')
      .populate('assignedRouteId', 'routeName startStop endStop');

    if (!bus) {
      return res.status(404).json({
        success: false,
        message: 'Bus not found',
        data: null
      });
    }

    res.json({
      success: true,
      message: 'Bus updated successfully',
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

const getDrivers = async (req, res) => {
  try {
    const drivers = await Driver.find()
      .populate('userId', 'fullName email')
      .populate('assignedBusId', 'plateNumber capacity status');
    
    res.json({
      success: true,
      message: 'Drivers retrieved successfully',
      data: drivers
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const assignDriverToBus = async (req, res) => {
  try {
    const { driverId, busId } = req.body;

    const [driver, bus] = await Promise.all([
      Driver.findById(driverId),
      Bus.findById(busId).populate('assignedRouteId', 'routeName fareAmount')
    ]);

    if (!driver || !bus) {
      return res.status(404).json({
        success: false,
        message: 'Driver or bus not found',
        data: null
      });
    }

    // Keep assignments consistent: a driver can only belong to one bus.
    if (driver.assignedBusId && String(driver.assignedBusId) !== String(bus._id)) {
      await Bus.findByIdAndUpdate(driver.assignedBusId, { $set: { assignedDriverId: null } });
    }

    driver.assignedBusId = bus._id;
    await driver.save();

    bus.assignedDriverId = driver._id;
    await bus.save();

    const populatedDriver = await Driver.findById(driver._id)
      .populate({
        path: 'assignedBusId',
        select: 'plateNumber capacity status assignedRouteId',
        populate: { path: 'assignedRouteId', select: 'routeName startStop endStop fareAmount' }
      });

    res.json({
      success: true,
      message: bus.assignedRouteId
        ? `Driver assigned to bus successfully on ${bus.assignedRouteId.routeName}`
        : 'Driver assigned to bus successfully. This bus has no route yet.',
      data: populatedDriver
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const getRevenue = async (req, res) => {
  try {
    const [tickets, fareTransactions] = await Promise.all([
      Ticket.find({ status: 'Completed' })
        .populate('routeId', 'routeName')
        .populate('busId', 'plateNumber')
        .populate('driverId', 'fullName')
        .sort({ createdAt: -1 })
        .lean(),
      Transaction.find({ type: 'debit', ticketId: { $ne: null } })
        .select('amount busId routeId driverId')
        .lean()
    ]);

    const entityId = (value) => {
      if (!value) return null;
      return String(value._id || value);
    };

    const makeGroup = (key, label) => ({
      id: key,
      label,
      trips: 0,
      ticketRevenue: 0,
      debitTransactions: 0,
      debitRevenue: 0
    });

    const byBus = new Map();
    const byRoute = new Map();
    const byDriver = new Map();

    for (const ticket of tickets) {
      const busId = entityId(ticket.busId);
      const routeId = entityId(ticket.routeId);
      const driverId = entityId(ticket.driverId);

      if (busId) {
        if (!byBus.has(busId)) {
          byBus.set(busId, makeGroup(busId, ticket.busId?.plateNumber || 'Unknown bus'));
        }
        const group = byBus.get(busId);
        group.trips += 1;
        group.ticketRevenue += ticket.fareAmount;
      }

      if (routeId) {
        if (!byRoute.has(routeId)) {
          byRoute.set(routeId, makeGroup(routeId, ticket.routeId?.routeName || 'Unknown route'));
        }
        const group = byRoute.get(routeId);
        group.trips += 1;
        group.ticketRevenue += ticket.fareAmount;
      }

      if (driverId) {
        if (!byDriver.has(driverId)) {
          byDriver.set(driverId, makeGroup(driverId, ticket.driverId?.fullName || 'Unknown driver'));
        }
        const group = byDriver.get(driverId);
        group.trips += 1;
        group.ticketRevenue += ticket.fareAmount;
      }
    }

    const transactionGroup = (map, id) => {
      if (!id) return null;
      if (!map.has(id)) map.set(id, { count: 0, amount: 0 });
      return map.get(id);
    };

    const busTransactions = new Map();
    const routeTransactions = new Map();
    const driverTransactions = new Map();

    for (const transaction of fareTransactions) {
      const busId = entityId(transaction.busId);
      const routeId = entityId(transaction.routeId);
      const driverId = entityId(transaction.driverId);

      const busGroup = transactionGroup(busTransactions, busId);
      if (busGroup) {
        busGroup.count += 1;
        busGroup.amount += transaction.amount;
      }

      const routeGroup = transactionGroup(routeTransactions, routeId);
      if (routeGroup) {
        routeGroup.count += 1;
        routeGroup.amount += transaction.amount;
      }

      const driverGroup = transactionGroup(driverTransactions, driverId);
      if (driverGroup) {
        driverGroup.count += 1;
        driverGroup.amount += transaction.amount;
      }
    }

    const applyTransactions = (groups, transactions) => {
      const rows = Array.from(groups.values()).map((group) => {
        const tx = transactions.get(group.id) || { count: 0, amount: 0 };
        return {
          ...group,
          ticketRevenue: roundMoney(group.ticketRevenue),
          debitTransactions: tx.count,
          debitRevenue: roundMoney(tx.amount)
        };
      });

      return rows.sort((a, b) => b.ticketRevenue - a.ticketRevenue);
    };

    const totalRevenue = roundMoney(
      tickets.reduce((sum, ticket) => sum + ticket.fareAmount, 0)
    );
    const totalDebitAmount = roundMoney(
      fareTransactions.reduce((sum, transaction) => sum + transaction.amount, 0)
    );

    res.json({
      success: true,
      message: 'Revenue data retrieved successfully',
      data: {
        totalRevenue,
        totalTickets: tickets.length,
        totalDebitTransactions: fareTransactions.length,
        totalDebitAmount,
        byBus: applyTransactions(byBus, busTransactions),
        byRoute: applyTransactions(byRoute, routeTransactions),
        byDriver: applyTransactions(byDriver, driverTransactions),
        recentTrips: tickets.slice(0, 20)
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

const getComplaints = async (req, res) => {
  try {
    const complaints = await Complaint.find()
      .populate('reporterId', 'fullName email')
      .sort({ createdAt: -1 });
    
    res.json({
      success: true,
      message: 'Complaints retrieved successfully',
      data: complaints
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const updateComplaint = async (req, res) => {
  try {
    const { id } = req.params;
    const complaint = await Complaint.findByIdAndUpdate(id, req.body, { new: true })
      .populate('reporterId', 'fullName email');

    if (!complaint) {
      return res.status(404).json({
        success: false,
        message: 'Complaint not found',
        data: null
      });
    }

    res.json({
      success: true,
      message: 'Complaint updated successfully',
      data: complaint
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
    const activeBuses = await Bus.countDocuments({ status: 'Active' });
    const onlineDrivers = await Driver.countDocuments({ isOnline: true });
    const pendingComplaints = await Complaint.countDocuments({ status: 'Pending' });
    const totalRevenue = await Ticket.aggregate([
      { $match: { status: 'Completed' } },
      { $group: { _id: null, total: { $sum: '$fareAmount' } } }
    ]);

    res.json({
      success: true,
      message: 'Dashboard stats retrieved successfully',
      data: {
        activeBuses,
        onlineDrivers,
        pendingComplaints,
        totalRevenue: totalRevenue[0]?.total || 0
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

const createDriver = async (req, res) => {
  try {
    const { fullName, email, password, licenseNumber } = req.body;

    if (!fullName || !email || !password || !licenseNumber) {
      return res.status(400).json({
        success: false,
        message: 'Full name, email, password, and license number are required'
      });
    }
    if (await User.findOne({ email })) {
      return res.status(409).json({
        success: false,
        message: 'Email already registered'
      });
    }
    if (await Driver.findOne({ licenseNumber })) {
      return res.status(409).json({
        success: false,
        message: 'License number already registered'
      });
    }

    const bcrypt = require('bcryptjs');
    const passwordHash = await bcrypt.hash(password, 10);

    const user = await User.create({
      fullName,
      email,
      passwordHash,
      role: 'driver'
    });
    const driver = await Driver.create({
      userId: user._id,
      fullName,
      licenseNumber
    });

    res.status(201).json({
      success: true,
      message: 'Driver created successfully',
      data: driver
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
  getBuses,
  updateBus,
  getDrivers,
  createDriver,
  assignDriverToBus,
  getRevenue,
  getComplaints,
  updateComplaint,
  getDashboardStats
};
