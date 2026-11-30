const User = require('../models/User');
const Bus = require('../models/Bus');
const Route = require('../models/Route');
const Driver = require('../models/Driver');
const { getSystemConfig, updateSystemConfig } = require('../services/systemConfig');

const getUsers = async (req, res) => {
  try {
    const users = await User.find().select('-passwordHash');
    res.json({
      success: true,
      message: 'Users retrieved successfully',
      data: users
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const createUser = async (req, res) => {
  try {
    const { fullName, email, password, role } = req.body;
    const bcrypt = require('bcryptjs');
    const passwordHash = await bcrypt.hash(password, 10);

    const user = await User.create({
      fullName,
      email,
      passwordHash,
      role
    });

    res.status(201).json({
      success: true,
      message: 'User created successfully',
      data: user
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const updateUser = async (req, res) => {
  try {
    const { id } = req.params;
    const updates = req.body;

    if (updates.password) {
      const bcrypt = require('bcryptjs');
      updates.passwordHash = await bcrypt.hash(updates.password, 10);
      delete updates.password;
    }

    const user = await User.findByIdAndUpdate(id, updates, { new: true }).select('-passwordHash');
    
    if (!user) {
      return res.status(404).json({
        success: false,
        message: 'User not found',
        data: null
      });
    }

    res.json({
      success: true,
      message: 'User updated successfully',
      data: user
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const deleteUser = async (req, res) => {
  try {
    const { id } = req.params;
    const user = await User.findByIdAndDelete(id);

    if (!user) {
      return res.status(404).json({
        success: false,
        message: 'User not found',
        data: null
      });
    }

    res.json({
      success: true,
      message: 'User deleted successfully',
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

const getConfig = async (req, res) => {
  try {
    const config = await getSystemConfig();

    res.json({
      success: true,
      message: 'Configuration retrieved successfully',
      data: config
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const updateConfig = async (req, res) => {
  try {
    const config = await updateSystemConfig(req.body);

    res.json({
      success: true,
      message: 'Configuration updated successfully',
      data: config
    });
  } catch (error) {
    res.status(400).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const getDashboardStats = async (req, res) => {
  try {
    const userCount = await User.countDocuments();
    const busCount = await Bus.countDocuments();
    const routeCount = await Route.countDocuments();
    const driverCount = await Driver.countDocuments();

    res.json({
      success: true,
      message: 'Dashboard stats retrieved successfully',
      data: {
        totalUsers: userCount,
        totalBuses: busCount,
        totalRoutes: routeCount,
        totalDrivers: driverCount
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
  getUsers,
  createUser,
  updateUser,
  deleteUser,
  getConfig,
  updateConfig,
  getDashboardStats
};
