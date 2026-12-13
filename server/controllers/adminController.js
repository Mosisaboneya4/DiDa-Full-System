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
    const normalizedCardUID = String(cardUID || '').trim().toUpperCase();

    if (!normalizedCardUID) {
      return res.status(400).json({
        success: false,
        message: 'Card UID is required'
      });
    }

    // The print number can be supplied; otherwise one is generated so the
    // physical card can still be given a printed number.
    const resolvedPrintNumber = printNumber
      ? String(printNumber).trim().toUpperCase()
      : generatePrintNumber();

    if (await NFCCard.findOne({ cardUID: normalizedCardUID })) {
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
      cardUID: normalizedCardUID,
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

const updateNfcCard = async (req, res) => {
  try {
    const card = await NFCCard.findById(req.params.id);
    if (!card) {
      return res.status(404).json({
        success: false,
        message: 'NFC card not found'
      });
    }

    const { printNumber, nickname, isActive } = req.body;

    if (printNumber !== undefined) {
      // An empty value asks the server to print a fresh random number.
      const resolvedPrintNumber = printNumber
        ? String(printNumber).trim().toUpperCase()
        : generatePrintNumber();

      const duplicate = await NFCCard.findOne({
        printNumber: resolvedPrintNumber,
        _id: { $ne: card._id }
      });
      if (duplicate) {
        return res.status(409).json({
          success: false,
          message: 'Print number already exists'
        });
      }
      card.printNumber = resolvedPrintNumber;
    }

    if (nickname !== undefined) {
      card.nickname = String(nickname).trim();
    }

    if (isActive !== undefined) {
      const nextActive = isActive === true || isActive === 'true';
      card.isActive = nextActive;
      // Remember that the admin turned this card off so a passenger cannot
      // simply re-register it by entering its print number or scanning it.
      card.disabledByAdmin = !nextActive;
    }

    await card.save();

    res.json({
      success: true,
      message: 'NFC card updated successfully',
      data: card
    });
  } catch (error) {
    if (error.name === 'CastError') {
      return res.status(400).json({
        success: false,
        message: 'Invalid NFC card id'
      });
    }
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const deleteNfcCard = async (req, res) => {
  try {
    const card = await NFCCard.findByIdAndDelete(req.params.id);
    if (!card) {
      return res.status(404).json({
        success: false,
        message: 'NFC card not found'
      });
    }

    res.json({
      success: true,
      message: 'NFC card deleted successfully',
      data: null
    });
  } catch (error) {
    if (error.name === 'CastError') {
      return res.status(400).json({
        success: false,
        message: 'Invalid NFC card id'
      });
    }
    res.status(500).json({
      success: false,
      message: error.message,
      data: null
    });
  }
};

const CREATABLE_ROLES = ['admin', 'bus_operator', 'transport_authority'];

const createUser = async (req, res) => {
  try {
    const { fullName, email, password, role, phone } = req.body;

    if (!fullName || !email || !password || !role) {
      return res.status(400).json({
        success: false,
        message: 'Full name, email, password, and role are required'
      });
    }
    if (!CREATABLE_ROLES.includes(role)) {
      return res.status(400).json({
        success: false,
        message: `Invalid role. Allowed roles: ${CREATABLE_ROLES.join(', ')}`
      });
    }
    if (await User.findOne({ email })) {
      return res.status(409).json({
        success: false,
        message: 'Email already registered'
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

    if (updates.role && !CREATABLE_ROLES.includes(updates.role)) {
      return res.status(400).json({
        success: false,
        message: `Invalid role. Allowed roles: ${CREATABLE_ROLES.join(', ')}`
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
  updateNfcCard,
  deleteNfcCard,
  getConfig,
  updateConfig,
  getDashboardStats
};
