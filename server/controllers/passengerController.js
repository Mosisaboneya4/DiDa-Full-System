const User = require('../models/User');
const NFCCard = require('../models/NFCCard');
const PhonePayToken = require('../models/PhonePayToken');
const Wallet = require('../models/Wallet');
const Ticket = require('../models/Ticket');
const Transaction = require('../models/Transaction');
const Notification = require('../models/Notification');
const Complaint = require('../models/Complaint');
const Driver = require('../models/Driver');
const Route = require('../models/Route');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const crypto = require('crypto');

const JWT_SECRET = process.env.JWT_SECRET;

const PHONE_PAY_TOKEN_TTL_MS = 2 * 60 * 1000;
const PHONE_PAY_TOKEN_RETENTION_MS = 15 * 60 * 1000;

// Register
exports.register = async (req, res) => {
  try {
    const fullName = String(req.body.fullName || '').trim();
    const email = String(req.body.email || '').trim().toLowerCase();
    const password = String(req.body.password || '');

    if (!fullName || !email || password.length < 6) {
      return res.status(400).json({
        success: false,
        message: 'Full name, email, and a password of at least 6 characters are required'
      });
    }

    // Check if user already exists
    const existingUser = await User.findOne({ email });
    if (existingUser) {
      return res.status(400).json({ success: false, message: 'Email already registered' });
    }

    // Hash password
    const passwordHash = await bcrypt.hash(password, 10);

    // Create user
    const user = await User.create({
      fullName,
      email,
      passwordHash,
      role: 'passenger'
    });

    // Create wallet for new passenger
    await Wallet.create({
      passengerId: user._id,
      balance: 0
    });

    // Generate token
    const token = jwt.sign({ userId: user._id, role: user.role }, JWT_SECRET, { expiresIn: '24h' });

    res.status(201).json({
      success: true,
      data: {
        token,
        user: {
          id: user._id,
          fullName: user.fullName,
          email: user.email,
          role: user.role
        }
      }
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Login
exports.login = async (req, res) => {
  try {
    const email = String(req.body.email || '').trim().toLowerCase();
    const password = String(req.body.password || '');

    const user = await User.findOne({ email, role: 'passenger' });
    if (!user) {
      return res.status(401).json({ success: false, message: 'Invalid credentials' });
    }

    const isMatch = await bcrypt.compare(password, user.passwordHash);
    if (!isMatch) {
      return res.status(401).json({ success: false, message: 'Invalid credentials' });
    }

    const token = jwt.sign({ userId: user._id, role: user.role }, JWT_SECRET, { expiresIn: '24h' });

    res.json({
      success: true,
      data: {
        token,
        user: {
          id: user._id,
          fullName: user.fullName,
          email: user.email,
          role: user.role
        }
      }
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Register NFC Card
exports.registerCard = async (req, res) => {
  try {
    const cardUID = String(req.body.cardUID || '').trim().toUpperCase();
    const nickname = String(req.body.nickname || '').trim();
    const passengerId = req.user._id;

    if (!cardUID) {
      return res.status(400).json({ success: false, message: 'Card UID is required' });
    }

    // A physical UID may only be linked to one passenger, whether active or not.
    const existingCard = await NFCCard.findOne({ cardUID });
    if (existingCard) {
      if (String(existingCard.passengerId) === String(passengerId)) {
        return res.status(400).json({
          success: false,
          message: 'This card is already registered to your account'
        });
      }

      return res.status(409).json({
        success: false,
        message: 'This card is already registered to another passenger'
      });
    }

    const card = await NFCCard.create({
      cardUID,
      passengerId,
      nickname
    });

    res.status(201).json({ success: true, data: card });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Create a short-lived, single-use token for phone-to-phone NFC payment.
exports.createPhonePayToken = async (req, res) => {
  try {
    const token = crypto.randomBytes(16).toString('hex');
    const expiresAt = new Date(Date.now() + PHONE_PAY_TOKEN_TTL_MS);
    const deleteAt = new Date(expiresAt.getTime() + PHONE_PAY_TOKEN_RETENTION_MS);

    const phonePayToken = await PhonePayToken.create({
      token,
      passengerId: req.user._id,
      expiresAt,
      deleteAt
    });

    res.json({
      success: true,
      data: {
        token: phonePayToken.token,
        expiresAt: phonePayToken.expiresAt,
        expiresIn: Math.floor(PHONE_PAY_TOKEN_TTL_MS / 1000)
      }
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Get Passenger's Cards
exports.getCards = async (req, res) => {
  try {
    const passengerId = req.user._id;
    const cards = await NFCCard.find({ passengerId, isActive: true });

    res.json({ success: true, data: cards });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Delete/Deactivate Card
exports.deleteCard = async (req, res) => {
  try {
    const { id } = req.params;
    const passengerId = req.user._id;

    const card = await NFCCard.findOne({ _id: id, passengerId });
    if (!card) {
      return res.status(404).json({ success: false, message: 'Card not found' });
    }

    card.isActive = false;
    await card.save();

    res.json({ success: true, message: 'Card deactivated' });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Get Wallet Balance
exports.getBalance = async (req, res) => {
  try {
    const passengerId = req.user._id;
    const wallet = await Wallet.findOne({ passengerId });

    if (!wallet) {
      return res.json({ success: true, data: { balance: 0 } });
    }

    res.json({ success: true, data: { balance: wallet.balance } });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Top Up Wallet
exports.topUp = async (req, res) => {
  try {
    // TODO: Replace this simulated credit with a real Chapa payment
    // initialization + webhook verification before crediting the wallet.
    const amount = Number(req.body.amount);
    const passengerId = req.user._id;

    if (!Number.isFinite(amount) || amount <= 0) {
      return res.status(400).json({ success: false, message: 'Invalid amount' });
    }

    const wallet = await Wallet.findOneAndUpdate(
      { passengerId },
      { $inc: { balance: amount }, $set: { lastUpdated: new Date() } },
      { new: true, upsert: true, setDefaultsOnInsert: true }
    );

    // Create transaction record
    await Transaction.create({
      walletId: wallet._id,
      passengerId,
      type: 'credit',
      amount,
      description: 'Wallet top-up'
    });

    res.json({ success: true, data: { balance: wallet.balance } });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Get Transaction History
exports.getTransactions = async (req, res) => {
  try {
    const passengerId = req.user._id;
    const wallet = await Wallet.findOne({ passengerId });

    if (!wallet) {
      return res.json({ success: true, data: [] });
    }

    const transactions = await Transaction.find({ walletId: wallet._id })
      .sort({ createdAt: -1 })
      .limit(50);

    res.json({ success: true, data: transactions });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Get Trip History
exports.getTripHistory = async (req, res) => {
  try {
    const passengerId = req.user._id;

    const tickets = await Ticket.find({ passengerId })
      .populate('routeId', 'routeName startStop endStop')
      .populate('busId', 'plateNumber')
      .populate('driverId', 'fullName')
      .sort({ createdAt: -1 })
      .limit(50);

    res.json({ success: true, data: tickets });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Get Fare/System Notifications
exports.getNotifications = async (req, res) => {
  try {
    const notifications = await Notification.find({ passengerId: req.user._id })
      .populate('routeId', 'routeName')
      .sort({ createdAt: -1 })
      .limit(50);

    const unreadCount = await Notification.countDocuments({
      passengerId: req.user._id,
      isRead: false
    });

    res.json({ success: true, data: notifications, unreadCount });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

exports.markNotificationsRead = async (req, res) => {
  try {
    await Notification.updateMany(
      { passengerId: req.user._id, isRead: false },
      { $set: { isRead: true } }
    );
    res.json({ success: true, message: 'Notifications marked as read' });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Track buses whose drivers are online and reporting a location
exports.getBusTracking = async (req, res) => {
  try {
    const drivers = await Driver.find({
      isOnline: true,
      'location.latitude': { $type: 'number' },
      'location.longitude': { $type: 'number' }
    })
      .select('fullName location lastLocationUpdate assignedBusId')
      .populate({
        path: 'assignedBusId',
        select: 'plateNumber capacity assignedRouteId',
        populate: {
          path: 'assignedRouteId',
          select: 'routeName startStop endStop fareAmount'
        }
      })
      .lean();

    const buses = drivers
      .filter((driver) => driver.assignedBusId)
      .map((driver) => ({
        busId: driver.assignedBusId._id,
        plateNumber: driver.assignedBusId.plateNumber,
        capacity: driver.assignedBusId.capacity,
        route: driver.assignedBusId.assignedRouteId || null,
        driverName: driver.fullName,
        location: driver.location,
        lastLocationUpdate: driver.lastLocationUpdate
      }));

    res.json({ success: true, data: buses });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Submit a passenger complaint
exports.createComplaint = async (req, res) => {
  try {
    const description = String(req.body.description || '').trim();

    if (description.length < 5) {
      return res.status(400).json({
        success: false,
        message: 'Please describe the complaint in at least 5 characters'
      });
    }

    const complaint = await Complaint.create({
      reporterRole: 'passenger',
      reporterId: req.user._id,
      description,
      status: 'Pending'
    });

    res.status(201).json({ success: true, data: complaint });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

exports.getMyComplaints = async (req, res) => {
  try {
    const complaints = await Complaint.find({
      reporterId: req.user._id,
      reporterRole: 'passenger'
    }).sort({ createdAt: -1 });

    res.json({ success: true, data: complaints });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};
