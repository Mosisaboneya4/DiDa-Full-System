const User = require('../models/User');
const Bus = require('../models/Bus');
const Route = require('../models/Route');
const Driver = require('../models/Driver');
const NFCCard = require('../models/NFCCard');
const crypto = require('crypto');
const { getSystemConfig, updateSystemConfig } = require('../services/systemConfig');

const getUsers = async (req, res) => {
  try {
    const users = await User.find().select('-passwordHash');

    // Driver accounts need their license number in the admin user list so
    // edit forms can pre-fill the linked Driver record.
    for (const user of users) {
      if (user.role === 'driver') {
        const driver = await Driver.findOne({ userId: user._id });
        if (driver) {
          user.licenseNumber = driver.licenseNumber;
        }
      }
    }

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

const getNfcCards = async (req, res) => {
  try {
    const cards = await NFCCard.find()
      .populate('passengerId', 'fullName email')
      .sort({ cardUID: 1 });
    res.json({
      success: true,
      message: 'NFC cards retrieved successfully',
      data: cards
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const generatePrintNumber = () => {
  return `NFC-${crypto.randomBytes(6).toString('hex').toUpperCase()}`;
};

const createNfcCard = async (req, res) => {
  try {
    const { cardUID, printNumber, nickname } = req.body;

    if (!cardUID) {
      return res.status(400).json({
        success: false,
        message: 'Card UID is required'
      });
    }

    // The print number can be supplied; otherwise one is generated so the
    // physical card can still be given a printed number.
    const resolvedPrintNumber = printNumber
      ? String(printNumber).trim()
      : generatePrintNumber();

    if (await NFCCard.findOne({ cardUID })) {
      return res.status(409).json({
        success: false,
        message: 'Card UID already exists'
      });
    }

    if (await NFCCard.findOne({ printNumber: resolvedPrintNumber })) {
      return res.status(409).json({
        success: false,
        message: 'Print number already exists'
      });
    }

    const card = await NFCCard.create({
      cardUID,
      printNumber: resolvedPrintNumber,
      nickname: nickname || ''
    });

    res.status(201).json({
      success: true,
      message: 'NFC card created successfully',
      data: card
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const VALID_ROLES = ['admin', 'bus_operator', 'transport_authority', 'passenger', 'driver'];

const createUser = async (req, res) => {
  try {
    const { fullName, email, password, role, phone, licenseNumber } = req.body;

    if (!fullName || !email || !password || !role) {
      return res.status(400).json({
        success: false,
        message: 'Full name, email, password, and role are required'
      });
    }
    if (!VALID_ROLES.includes(role)) {
      return res.status(400).json({
        success: false,
        message: `Invalid role. Allowed roles: ${VALID_ROLES.join(', ')}`
      });
    }
    if (role === 'driver' && !licenseNumber) {
      return res.status(400).json({
        success: false,
        message: 'License number is required for driver accounts'
      });
    }
    if (await User.findOne({ email })) {
      return res.status(409).json({
        success: false,
        message: 'Email already registered'
      });
    }
    if (role === 'driver' && (await Driver.findOne({ licenseNumber }))) {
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
      role,
      phone
    });

    // Driver accounts need a linked Driver document with the required
    // license number, so they appear in the driver roster.
    if (role === 'driver') {
      await Driver.create({
        userId: user._id,
        fullName,
        licenseNumber
      });
    }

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

    if (updates.role && !VALID_ROLES.includes(updates.role)) {
      return res.status(400).json({
        success: false,
        message: `Invalid role. Allowed roles: ${VALID_ROLES.join(', ')}`
      });
    }
    if (updates.role === 'driver' && !updates.licenseNumber) {
      return res.status(400).json({
        success: false,
        message: 'License number is required for driver accounts'
      });
    }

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

    // Keep the linked Driver record in sync with the user role.
    if (user.role === 'driver') {
      let driver = await Driver.findOne({ userId: user._id });
      if (!driver) {
        await Driver.create({
          userId: user._id,
          fullName: user.fullName,
          licenseNumber: updates.licenseNumber
        });
      } else if (updates.licenseNumber) {
        driver.licenseNumber = updates.licenseNumber;
        await driver.save();
      }
    } else {
      await Driver.findOneAndDelete({ userId: user._id });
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

    // Driver accounts have a linked Driver record; remove it too so the
    // driver roster does not keep an orphan.
    await Driver.findOneAndDelete({ userId: id });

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
  getNfcCards,
  createNfcCard,
  getConfig,
  updateConfig,
  getDashboardStats
};
