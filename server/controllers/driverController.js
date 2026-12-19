const User = require('../models/User');
const NFCCard = require('../models/NFCCard');
const PhonePayToken = require('../models/PhonePayToken');
const Wallet = require('../models/Wallet');
const Ticket = require('../models/Ticket');
const Transaction = require('../models/Transaction');
const Driver = require('../models/Driver');
const Complaint = require('../models/Complaint');
const { getSystemConfig } = require('../services/systemConfig');
const notificationService = require('../services/notificationService');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const mongoose = require('mongoose');

const JWT_SECRET = process.env.JWT_SECRET;

// A driver app posts a GPS heartbeat every 10 seconds. If those stop arriving
// (app closed, phone lost signal, or a stale cached fix was rejected on the
// device), stop showing that bus instead of leaving it frozen on the map.
const DRIVER_LOCATION_MAX_AGE_MS = 60 * 1000;

// Login
exports.login = async (req, res) => {
  try {
    const { email, password } = req.body;

    const user = await User.findOne({ email, role: 'driver' });
    if (!user) {
      return res.status(401).json({ success: false, message: 'Invalid credentials' });
    }

    if (user.isActive === false) {
      return res.status(403).json({
        success: false,
        message: 'This account has been deactivated. Contact an administrator.'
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

const normalizeCardUID = (value) => String(value || '').trim().toUpperCase();
const normalizePhoneToken = (value) => String(value || '').trim().toLowerCase();

const getDriverAndRoute = async (userId) => {
  const driver = await Driver.findOne({ userId }).populate({
    path: 'assignedBusId',
    populate: { path: 'assignedRouteId' }
  });

  if (!driver || !driver.assignedBusId) {
    return { reason: 'Driver is not assigned to a bus' };
  }

  const route = driver.assignedBusId.assignedRouteId;
  if (!route) {
    return { reason: 'No route is assigned to this bus' };
  }

  return { driver, route };
};

const recordFailedTicket = async ({
  passengerId,
  driver,
  route,
  cardUID = null,
  phonePayToken = null,
  paymentMethod
}) => {
  await Ticket.create({
    passengerId,
    driverId: driver._id,
    busId: driver.assignedBusId._id,
    routeId: route._id,
    cardUID,
    phonePayToken,
    paymentMethod,
    fareAmount: Number(route.fareAmount),
    status: 'Failed'
  });
};

const chargeWallet = async ({
  session,
  walletId,
  passengerId,
  driver,
  route,
  cardUID = null,
  phonePayToken = null,
  paymentMethod,
  fareAmount
}) => {
  const wallet = await Wallet.findById(walletId).session(session);
  if (!wallet || wallet.balance < fareAmount) {
    return { ok: false, reason: 'Insufficient balance' };
  }

  const remainingBalance = wallet.balance - fareAmount;
  wallet.balance = remainingBalance;
  wallet.lastUpdated = new Date();
  await wallet.save({ session });

  const [ticket] = await Ticket.create([{
    passengerId,
    driverId: driver._id,
    busId: driver.assignedBusId._id,
    routeId: route._id,
    cardUID,
    phonePayToken,
    paymentMethod,
    fareAmount,
    status: 'Completed'
  }], { session });

  await Transaction.create([{
    walletId: wallet._id,
    passengerId,
    ticketId: ticket._id,
    busId: driver.assignedBusId._id,
    routeId: route._id,
    driverId: driver._id,
    type: 'debit',
    amount: fareAmount,
    description: `Bus fare - ${route.routeName}`
  }], { session });

  const notification = await notificationService.createNotification({
    passengerId,
    title: 'Fare charged',
    message: `Fare of ${fareAmount.toFixed(2)} ETB charged on ${route.routeName}`,
    type: 'fare',
    amount: fareAmount,
    routeId: route._id,
    ticketId: ticket._id
  }, { session });

  // Warn the passenger when the remaining balance cannot cover another ride
  // on this route (UC-08 low wallet balance event).
  let lowBalanceNotification = null;
  if (remainingBalance < fareAmount) {
    lowBalanceNotification = await notificationService.createNotification({
      passengerId,
      title: 'Low wallet balance',
      message: `Your wallet balance is ${remainingBalance.toFixed(2)} ETB, below the ${route.routeName} fare of ${fareAmount.toFixed(2)} ETB. Top up to continue riding.`,
      type: 'system',
      amount: remainingBalance,
      routeId: route._id,
      ticketId: ticket._id
    }, { session });
  }

  return { ok: true, remainingBalance, notification, lowBalanceNotification };
};

const deliverChargeNotifications = (charge) => {
  notificationService.deliver(charge.notification);
  if (charge.lowBalanceNotification) {
    notificationService.deliver(charge.lowBalanceNotification);
  }
};

// Verify a physical NFC card or a single-use phone-pay token.
// The route and fare are always derived from the driver's assigned bus.
exports.verifyCard = async (req, res) => {
  let session;

  try {
    let cardUID = normalizeCardUID(req.body.cardUID);
    const phonePayToken = normalizePhoneToken(req.body.token);
    const isPhonePayment = Boolean(phonePayToken);

    if (!cardUID && !phonePayToken) {
      return res.json({ valid: false, reason: 'Card not registered' });
    }

    const { driver, route, reason: assignmentReason } = await getDriverAndRoute(req.user._id);
    if (assignmentReason) {
      return res.json({ valid: false, reason: assignmentReason });
    }

    const fareAmount = Number(route.fareAmount);
    const config = await getSystemConfig();
    const cooldownMinutes = Number(config.duplicateTapCooldownMinutes ?? 2);

    if (!isPhonePayment) {
      // Physical card flow. The entry can be a scanned card UID or a card's
      // printed number when the driver phone is used as a manual entry.
      let card = await NFCCard.findOne({ cardUID, isActive: true });
      if (!card) {
        const rawInput = String(req.body.cardUID || '').trim();
        if (rawInput) {
          card = await NFCCard.findOne({ printNumber: rawInput, isActive: true });
          if (!card) {
            // The print number may be entered with a different casing.
            const escaped = rawInput.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
            card = await NFCCard.findOne({
              printNumber: new RegExp(`^${escaped}$`, 'i'),
              isActive: true
            });
          }
        }
      }
      if (!card) {
        return res.json({ valid: false, reason: 'Card not registered' });
      }
      if (!card.passengerId) {
        // A card that the admin registered but no passenger has claimed cannot
        // be charged to anyone.
        return res.json({ valid: false, reason: 'Card not registered' });
      }
      if (card.cardUID !== cardUID) {
        cardUID = card.cardUID;
      }

      if (cooldownMinutes > 0) {
        const duplicate = await Ticket.findOne({
          cardUID,
          busId: driver.assignedBusId._id,
          status: 'Completed',
          createdAt: {
            $gte: new Date(Date.now() - cooldownMinutes * 60 * 1000)
          }
        });

        if (duplicate) {
          return res.json({ valid: false, reason: 'Already paid' });
        }
      }

      const wallet = await Wallet.findOne({ passengerId: card.passengerId });
      if (!wallet || wallet.balance < fareAmount) {
        await recordFailedTicket({
          passengerId: card.passengerId,
          driver,
          route,
          cardUID,
          paymentMethod: 'card'
        });
        return res.json({ valid: false, reason: 'Insufficient balance' });
      }

      session = await mongoose.startSession();
      session.startTransaction();

      const charge = await chargeWallet({
        session,
        walletId: wallet._id,
        passengerId: card.passengerId,
        driver,
        route,
        cardUID,
        paymentMethod: 'card',
        fareAmount
      });

      if (!charge.ok) {
        await session.abortTransaction();
        await recordFailedTicket({
          passengerId: card.passengerId,
          driver,
          route,
          cardUID,
          paymentMethod: 'card'
        });
        return res.json({ valid: false, reason: charge.reason });
      }

      const passenger = await User.findById(card.passengerId).session(session);
      await session.commitTransaction();

      // Deliver only after the fare deduction is committed (UC-08).
      deliverChargeNotifications(charge);

      return res.json({
        valid: true,
        passengerName: passenger?.fullName || 'Passenger',
        fareAmount,
        remainingBalance: charge.remainingBalance
      });
    }

    // Phone-pay token flow. The token is consumed in the same transaction as
    // the fare deduction, so a replayed or concurrent request cannot charge
    // twice.
    session = await mongoose.startSession();
    session.startTransaction();

    const tokenDoc = await PhonePayToken.findOne({ token: phonePayToken }).session(session);
    if (!tokenDoc) {
      await session.abortTransaction();
      return res.json({ valid: false, reason: 'Payment token not found' });
    }

    if (tokenDoc.usedAt) {
      await session.abortTransaction();
      return res.json({ valid: false, reason: 'Payment token already used' });
    }

    if (tokenDoc.expiresAt.getTime() <= Date.now()) {
      await session.abortTransaction();
      return res.json({ valid: false, reason: 'Payment token expired' });
    }

    tokenDoc.usedAt = new Date();
    tokenDoc.usedByDriverId = driver._id;
    tokenDoc.usedBusId = driver.assignedBusId._id;
    await tokenDoc.save({ session });

    const passenger = await User.findById(tokenDoc.passengerId).session(session);
    if (!passenger) {
      await session.abortTransaction();
      return res.json({ valid: false, reason: 'Passenger not found' });
    }

    const wallet = await Wallet.findOne({ passengerId: tokenDoc.passengerId }).session(session);
    if (!wallet) {
      await session.abortTransaction();
      await recordFailedTicket({
        passengerId: tokenDoc.passengerId,
        driver,
        route,
        phonePayToken,
        paymentMethod: 'phone'
      });
      return res.json({ valid: false, reason: 'Insufficient balance' });
    }

    const charge = await chargeWallet({
      session,
      walletId: wallet._id,
      passengerId: tokenDoc.passengerId,
      driver,
      route,
      phonePayToken,
      paymentMethod: 'phone',
      fareAmount
    });

    if (!charge.ok) {
      await session.abortTransaction();
      await recordFailedTicket({
        passengerId: tokenDoc.passengerId,
        driver,
        route,
        phonePayToken,
        paymentMethod: 'phone'
      });
      return res.json({ valid: false, reason: charge.reason });
    }

    await session.commitTransaction();

    // Deliver only after the fare deduction is committed (UC-08).
    deliverChargeNotifications(charge);

    return res.json({
      valid: true,
      passengerName: passenger.fullName || 'Passenger',
      fareAmount,
      remainingBalance: charge.remainingBalance
    });
  } catch (error) {
    if (session?.inTransaction()) {
      await session.abortTransaction();
    }
    res.status(500).json({ success: false, message: error.message });
  } finally {
    if (session) {
      session.endSession();
    }
  }
};

// Go Online
exports.goOnline = async (req, res) => {
  try {
    const driver = await Driver.findOne({ userId: req.user._id });

    if (!driver) {
      return res.status(404).json({ success: false, message: 'Driver not found' });
    }

    if (!driver.isOnline || !driver.onlineSince) {
      driver.isOnline = true;
      driver.onlineSince = new Date();
      await driver.save();
    }

    res.json({ success: true, data: driver });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Go Offline
exports.goOffline = async (req, res) => {
  try {
    const driver = await Driver.findOne({ userId: req.user._id });

    if (!driver) {
      return res.status(404).json({ success: false, message: 'Driver not found' });
    }

    if (driver.isOnline) {
      if (driver.onlineSince) {
        const elapsedSeconds = Math.max(
          0,
          (Date.now() - new Date(driver.onlineSince).getTime()) / 1000
        );
        driver.totalOnlineSeconds =
          (driver.totalOnlineSeconds || 0) + elapsedSeconds;
      }
      driver.isOnline = false;
      driver.onlineSince = null;
      await driver.save();
    }

    res.json({ success: true, data: driver });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Update Location
exports.updateLocation = async (req, res) => {
  try {
    const latitude = Number(req.body.latitude);
    const longitude = Number(req.body.longitude);

    if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) {
      return res.status(400).json({
        success: false,
        message: 'Valid latitude and longitude are required'
      });
    }

    const driver = await Driver.findOne({ userId: req.user._id });

    if (!driver) {
      return res.status(404).json({ success: false, message: 'Driver not found' });
    }

    driver.location = { latitude, longitude };
    driver.lastLocationUpdate = new Date();
    // Older sessions may already be online without an onlineSince value.
    if (driver.isOnline && !driver.onlineSince) {
      driver.onlineSince = new Date();
    }
    await driver.save();

    res.json({ success: true, data: driver });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Get today's trip summary for the signed-in driver
exports.getTripSummary = async (req, res) => {
  try {
    const driver = await Driver.findOne({ userId: req.user._id });

    if (!driver) {
      return res.status(404).json({ success: false, message: 'Driver not found' });
    }

    const startOfToday = new Date();
    startOfToday.setHours(0, 0, 0, 0);

    const endOfToday = new Date(startOfToday);
    endOfToday.setDate(endOfToday.getDate() + 1);

    const tickets = await Ticket.find({
      driverId: driver._id,
      status: 'Completed',
      createdAt: { $gte: startOfToday, $lt: endOfToday }
    })
      .populate('routeId', 'routeName startStop endStop')
      .sort({ createdAt: -1 });

    const totalRevenue = tickets.reduce((sum, ticket) => sum + ticket.fareAmount, 0);

    res.json({
      success: true,
      data: {
        date: startOfToday,
        totalTrips: tickets.length,
        totalRevenue,
        recentTrips: tickets.slice(0, 10)
      }
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Get Assigned Route
exports.getAssignedRoute = async (req, res) => {
  try {
    const driverId = req.user._id;
    const driver = await Driver.findOne({ userId: driverId }).populate({
      path: 'assignedBusId',
      populate: { path: 'assignedRouteId' }
    });

    if (!driver) {
      return res.status(404).json({ success: false, message: 'Driver not found' });
    }

    res.json({ success: true, data: driver });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Submit a driver complaint (UC-25)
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
      reporterRole: 'driver',
      reporterId: req.user._id,
      description,
      status: 'Pending'
    });

    res.status(201).json({ success: true, data: complaint });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// Complaints submitted by the signed-in driver
exports.getMyComplaints = async (req, res) => {
  try {
    const complaints = await Complaint.find({
      reporterId: req.user._id,
      reporterRole: 'driver'
    }).sort({ createdAt: -1 });

    res.json({ success: true, data: complaints });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// List currently online drivers with their live location for the passenger
// live-tracking map. Only online drivers with a valid location are returned.
exports.getOnlineDrivers = async (req, res) => {
  try {
    const freshSince = new Date(Date.now() - DRIVER_LOCATION_MAX_AGE_MS);
    const drivers = await Driver.find({
      isOnline: true,
      lastLocationUpdate: { $gte: freshSince }
    })
      .populate({
        path: 'assignedBusId',
        populate: { path: 'assignedRouteId', select: 'routeName startStop endStop fareAmount' }
      })
      .lean();

    const onlineDrivers = drivers
      .map((driver) => {
        const bus = driver.assignedBusId;
        const route = bus?.assignedRouteId;
        const location = driver.location || {};
        const latitude = Number(location.latitude);
        const longitude = Number(location.longitude);

        return {
          id: driver._id ? driver._id.toString() : String(driver.userId || ''),
          name: driver.fullName || '',
          plate: bus?.plateNumber || '',
          routeName: route?.routeName || '',
          fareAmount: Number(route?.fareAmount || 0),
          latitude,
          longitude,
          lastLocationUpdate: driver.lastLocationUpdate || null,
          isOnline: true
        };
      })
      .filter(
        (driver) =>
          driver.isOnline &&
          Number.isFinite(driver.latitude) &&
          Number.isFinite(driver.longitude) &&
          driver.latitude !== 0 &&
          driver.longitude !== 0
      );

    res.json({ success: true, data: onlineDrivers });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};
