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

const escapeRegExp = (value) => String(value).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

const findCardByPrintNumber = (printNumber) => {
  const value = String(printNumber || '').trim();
  if (!value) return null;
  return NFCCard.findOne({
    printNumber: new RegExp(`^${escapeRegExp(value)}$`, 'i')
  });
};

const findCardByUID = (cardUID) => {
  const value = String(cardUID || '').trim().toUpperCase();
  if (!value) return null;
  return NFCCard.findOne({ cardUID: value });
};

// Register
exports.register = async (req, res) => {
  try {
    const fullName = String(req.body.fullName || '').trim();
    const email = String(req.body.email || '').trim().toLowerCase();
    const password = String(req.body.password || '');
    const phone = String(req.body.phone || '').trim();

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
      phone: phone || undefined,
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
          phone: user.phone || '',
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

    if (!user.passwordHash) {
      return res.status(401).json({
        success: false,
        message: 'This account uses Google Sign-In. Continue with Google instead.'
      });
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
          phone: user.phone || '',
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
    const cardUIDInput = String(req.body.cardUID || '').trim();
    const printNumberInput = String(req.body.printNumber || '').trim();
    const nickname = String(req.body.nickname || '').trim();
    const passengerId = req.user._id;

    if (!cardUIDInput && !printNumberInput) {
      return res.status(400).json({
        success: false,
        message: 'Card print number is required'
      });
    }

    // Only cards that an admin has registered in the system may be linked to
    // a passenger. Passengers can claim a card by scanning its UID or, when
    // their phone has no NFC reader, by entering the print number that the
    // admin assigned to the card.
    let existingCard = null;
    if (printNumberInput) {
      existingCard = await findCardByPrintNumber(printNumberInput);
      if (!existingCard) {
        // Be forgiving when a passenger types the UID into the print-number
        // field.
        existingCard = await findCardByUID(printNumberInput);
      }
    }
    if (!existingCard && cardUIDInput) {
      existingCard = await findCardByUID(cardUIDInput);
    }
    if (!existingCard && cardUIDInput) {
      // Older clients send the printed number in the cardUID field.
      existingCard = await findCardByPrintNumber(cardUIDInput);
    }

    if (!existingCard) {
      return res.status(403).json({
        success: false,
        message: 'This card is not registered by an admin. Ask an admin to register it first.'
      });
    }

    if (existingCard.disabledByAdmin) {
      return res.status(403).json({
        success: false,
        message: 'This card was disabled by an admin.'
      });
    }

    // An active card can only belong to one passenger. A card that the
    // passenger removed (soft-deactivated) can be claimed again by whoever is
    // physically holding it; reactivate the same record so the unique card
    // UID constraint stays intact.
    if (existingCard.isActive !== false && existingCard.passengerId) {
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

    existingCard.passengerId = passengerId;
    existingCard.isActive = true;
    existingCard.registeredAt = new Date();
    if (nickname) existingCard.nickname = nickname;
    await existingCard.save();

    return res.status(200).json({ success: true, data: existingCard });
  } catch (error) {
    if (error.code === 11000) {
      return res.status(409).json({
        success: false,
        message: 'This card is already registered'
      });
    }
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

// Google Sign-In (native app flow)
//
// The Flutter app obtains an ID token from Google Sign-In and posts it here.
// We verify it with Google and then issue our own JWT.
exports.googleSignIn = async (req, res) => {
  try {
    const idToken = String(req.body.idToken || '').trim();
    const clientId = process.env.GOOGLE_CLIENT_ID;

    if (!clientId) {
      return res.status(503).json({
        success: false,
        message: 'Google Sign-In is not configured on the server'
      });
    }

    if (!idToken) {
      return res.status(400).json({ success: false, message: 'Google ID token is required' });
    }

    const tokenResponse = await fetch(
      `https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(idToken)}`
    );
    const payload = await tokenResponse.json();

    if (!tokenResponse.ok || payload.aud !== clientId) {
      return res.status(401).json({ success: false, message: 'Invalid Google token' });
    }

    const emailVerified = payload.email_verified === true || payload.email_verified === 'true';
    if (!emailVerified) {
      return res.status(401).json({ success: false, message: 'Google email is not verified' });
    }

    const email = String(payload.email || '').trim().toLowerCase();
    const googleId = String(payload.sub || '');
    const fullName = String(payload.name || payload.given_name || 'Google User').trim();

    if (!email || !googleId) {
      return res.status(400).json({
        success: false,
        message: 'Google account is missing an email address'
      });
    }

    let user = await User.findOne({ googleId });
    if (!user) {
      user = await User.findOne({ email });
    }

    if (user) {
      if (user.role !== 'passenger') {
        return res.status(403).json({
          success: false,
          message: 'This account is not a passenger account'
        });
      }
      if (!user.googleId) {
        user.googleId = googleId;
        await user.save();
      }
    } else {
      user = await User.create({
        fullName,
        email,
        googleId,
        role: 'passenger'
      });
      await Wallet.create({ passengerId: user._id, balance: 0 });
    }

    const token = jwt.sign(
      { userId: user._id, role: user.role },
      JWT_SECRET,
      { expiresIn: '24h' }
    );

    res.json({
      success: true,
      data: {
        token,
        user: {
          id: user._id,
          fullName: user.fullName,
          email: user.email,
          phone: user.phone || '',
          role: user.role
        }
      }
    });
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
    const complaints = await Complaint.find({ reporterId: req.user._id, reporterRole: 'passenger' }).sort({ createdAt: -1 });

    res.json({ success: true, data: complaints });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// --- New profile & account management methods ---

// Get current passenger profile
exports.getProfile = async (req, res) => {
  try {
    const user = await User.findById(req.user._id);

    if (!user) {
      return res.status(404).json({ success: false, message: 'User not found' });
    }

    const profile = user.toObject();
    const hasPassword = Boolean(profile.passwordHash);
    delete profile.passwordHash;
    profile.hasPassword = hasPassword;

    res.json({ success: true, data: profile });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Update passenger profile (name, email, phone)
exports.updateProfile = async (req, res) => {
  try {
    const { fullName, email, phone } = req.body;
    const updateData = {};

    if (fullName !== undefined) {
      const value = String(fullName).trim();
      if (!value) {
        return res.status(400).json({ success: false, message: 'Full name cannot be empty' });
      }
      updateData.fullName = value;
    }

    if (email !== undefined) {
      const value = String(email).trim().toLowerCase();
      if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value)) {
        return res.status(400).json({ success: false, message: 'Enter a valid email address' });
      }
      const existing = await User.findOne({ email: value, _id: { $ne: req.user._id } });
      if (existing) {
        return res.status(400).json({ success: false, message: 'Email already registered' });
      }
      updateData.email = value;
    }

    if (phone !== undefined) {
      updateData.phone = String(phone).trim();
    }

    const user = await User.findByIdAndUpdate(req.user._id, updateData, {
      new: true,
      runValidators: true
    }).select('-passwordHash');

    res.json({ success: true, data: user });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Change (or set) the passenger password
exports.changePassword = async (req, res) => {
  try {
    const { currentPassword, newPassword } = req.body;

    if (!newPassword) {
      return res.status(400).json({ success: false, message: 'New password is required' });
    }

    if (String(newPassword).length < 6) {
      return res.status(400).json({
        success: false,
        message: 'New password must be at least 6 characters'
      });
    }

    const user = await User.findById(req.user._id);
    if (!user) {
      return res.status(404).json({ success: false, message: 'User not found' });
    }

    // Google-only accounts have no password yet: allow setting one without
    // the current password. Existing password accounts must confirm it.
    if (user.passwordHash) {
      if (!currentPassword) {
        return res.status(400).json({
          success: false,
          message: 'Current password is required'
        });
      }
      const isMatch = await bcrypt.compare(currentPassword, user.passwordHash);
      if (!isMatch) {
        return res.status(400).json({ success: false, message: 'Current password is incorrect' });
      }
    }

    user.passwordHash = await bcrypt.hash(String(newPassword), 10);
    await user.save();

    res.json({
      success: true,
      message: 'Password changed successfully',
      data: { hasPassword: true }
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Delete/deactivate passenger account
exports.deleteAccount = async (req, res) => {
  try {
    // Hard delete all linked data, then the user
    const userId = req.user._id;

    // Delete in dependency order (children first)
    await Transaction.deleteMany({ passengerId: userId });
    await Ticket.deleteMany({ passengerId: userId });
    await Complaint.deleteMany({ reporterId: userId, reporterRole: 'passenger' });
    await Notification.deleteMany({ passengerId: userId });
    await PhonePayToken.deleteMany({ passengerId: userId });

    // Deactivate cards (soft delete)
    await NFCCard.updateMany({ passengerId: userId }, { isActive: false });

    // Delete wallet
    await Wallet.findOneAndDelete({ passengerId: userId });

    // Delete the user account
    await User.findByIdAndDelete(userId);

    res.json({ success: true, message: 'Account permanently deleted' });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};
