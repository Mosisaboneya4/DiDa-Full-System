const User = require('../models/User');
const NFCCard = require('../models/NFCCard');
const PhonePayToken = require('../models/PhonePayToken');
const Wallet = require('../models/Wallet');
const Ticket = require('../models/Ticket');
const Transaction = require('../models/Transaction');
const Notification = require('../models/Notification');
const Device = require('../models/Device');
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
// Login
exports.login = async (req, res) => {
  try {
    const email = String(req.body.email || '').trim().toLowerCase();
    const password = String(req.body.password || '');

    const user = await User.findOne({ email, role: 'passenger' });
    if (!user) {
      return res.status(401).json({ success: false, message: 'Invalid credentials' });
    }

    if (user.isActive === false) {
      return res.status(403).json({
        success: false,
        message: 'This account has been deactivated. Contact an administrator.'
      });
    }

    if (!user.passwordHash) {
      return res.status(401).json({
        success: false,
        message: 'This account has no password set. Use "Forgot password" to create one.'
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
          role: user.role,
          hasPassword: Boolean(user.passwordHash)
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
    const [notifications, unreadCount, pendingCount] = await Promise.all([
      Notification.find({ passengerId: req.user._id })
        .populate('routeId', 'routeName')
        .sort({ createdAt: -1 })
        .limit(50),
      Notification.countDocuments({
        passengerId: req.user._id,
        isRead: false
      }),
      Notification.countDocuments({
        passengerId: req.user._id,
        deliveredAt: null
      })
    ]);

    res.json({
      success: true,
      data: notifications,
      unreadCount,
      pendingCount,
      serverTime: new Date().toISOString()
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// The passenger app calls this after storing notifications on the device, so
// the server can distinguish queued notifications from delivered ones.
exports.ackNotifications = async (req, res) => {
  try {
    const ids = Array.isArray(req.body.ids)
      ? req.body.ids
          .map((id) => String(id))
          .filter((id) => /^[a-f\d]{24}$/i.test(id))
      : [];

    if (ids.length === 0) {
      return res.json({ success: true, updated: 0 });
    }

    const result = await Notification.updateMany(
      {
        _id: { $in: ids },
        passengerId: req.user._id,
        deliveredAt: null
      },
      { $set: { deliveredAt: new Date() } }
    );

    res.json({ success: true, updated: result.modifiedCount });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

exports.markNotificationsRead = async (req, res) => {
  try {
    const filter = { passengerId: req.user._id, isRead: false };

    // Without `ids` every unread notification is marked read. With `ids` only
    // the opened notifications are updated.
    if (Array.isArray(req.body?.ids)) {
      const ids = req.body.ids
        .map((id) => String(id))
        .filter((id) => /^[a-f\d]{24}$/i.test(id));

      if (ids.length === 0) {
        return res.json({
          success: true,
          message: 'Notifications marked as read',
          updated: 0
        });
      }
      filter._id = { $in: ids };
    }

    const result = await Notification.updateMany(
      filter,
      { $set: { isRead: true, readAt: new Date() } }
    );

    res.json({
      success: true,
      message: 'Notifications marked as read',
      updated: result.modifiedCount
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Register (or refresh) this device for push delivery. The install id is also
// used by the app's notification sync, so registration is idempotent.
exports.registerDevice = async (req, res) => {
  try {
    const token = String(req.body.token || '').trim();

    if (!token) {
      return res.status(400).json({
        success: false,
        message: 'Device token is required'
      });
    }

    const platform = ['android', 'ios', 'web'].includes(req.body.platform)
      ? req.body.platform
      : 'unknown';
    const notificationsEnabled = req.body.notificationsEnabled !== false;

    const device = await Device.findOneAndUpdate(
      { userId: req.user._id, token },
      {
        $set: {
          platform,
          notificationsEnabled,
          lastSeenAt: new Date()
        }
      },
      {
        new: true,
        upsert: true,
        setDefaultsOnInsert: true
      }
    );

    res.json({
      success: true,
      message: 'Device registered',
      data: {
        id: device._id,
        notificationsEnabled: device.notificationsEnabled
      }
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

exports.unregisterDevice = async (req, res) => {
  try {
    const token = String(req.params.token || '').trim();

    if (token) {
      await Device.deleteOne({ userId: req.user._id, token });
    }

    res.json({ success: true, message: 'Device removed' });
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

// List all available bus routes for passengers (UC-22)
exports.getRoutes = async (req, res) => {
  try {
    const routes = await Route.find()
      .select('routeName startStop endStop stops fareAmount')
      .sort({ routeName: 1 })
      .lean();

    res.json({ success: true, data: routes });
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

    // Accounts without a password yet (legacy sign-ins) allow setting one
    // without the current password. Existing password accounts must confirm it.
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
    await Device.deleteMany({ userId });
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
