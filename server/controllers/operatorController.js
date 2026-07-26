const Bus = require('../models/Bus');
const Driver = require('../models/Driver');
const Complaint = require('../models/Complaint');
const Transaction = require('../models/Transaction');

const getBuses = async (req, res) => {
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

    const driver = await Driver.findByIdAndUpdate(
      driverId,
      { assignedBusId: busId },
      { new: true }
    ).populate('assignedBusId', 'plateNumber capacity status');

    const bus = await Bus.findByIdAndUpdate(
      busId,
      { assignedDriverId: driverId },
      { new: true }
    );

    if (!driver || !bus) {
      return res.status(404).json({
        success: false,
        message: 'Driver or bus not found',
        data: null
      });
    }

    res.json({
      success: true,
      message: 'Driver assigned to bus successfully',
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

const getRevenue = async (req, res) => {
  try {
    const transactions = await Transaction.find()
      .sort({ createdAt: -1 })
      .limit(100);

    const totalRevenue = transactions
      .filter(t => t.type === 'credit')
      .reduce((sum, t) => sum + t.amount, 0);

    res.json({
      success: true,
      message: 'Revenue data retrieved successfully',
      data: {
        totalRevenue,
        recentTransactions: transactions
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
    const totalRevenue = await Transaction.aggregate([
      { $match: { type: 'credit' } },
      { $group: { _id: null, total: { $sum: '$amount' } } }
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

module.exports = {
  getBuses,
  updateBus,
  getDrivers,
  assignDriverToBus,
  getRevenue,
  getComplaints,
  updateComplaint,
  getDashboardStats
};
